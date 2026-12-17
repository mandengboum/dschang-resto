import { Logger } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import type { Operateur, Uuid } from '@resto/contracts';
import { evenement } from './domaine/evenements.js';
import { STATUTS_COMMANDE_NON_PAYABLES, type PaiementEnregistre } from './domaine/modele.js';
import { masquerTelephone } from './domaine/telephone.js';
import { ErreurMetier } from './erreurs.js';
import type { EnTetes, FournisseurPaiement } from './fournisseurs/fournisseur-paiement.js';
import {
  CommandesIndisponible,
  ConflitPaiementActif,
  type DepotPaiements,
  type SourceCommandes,
} from './ports.js';

export interface SaisiePaiement {
  commandeId: Uuid;
  operateur: Operateur;
  telephone: string;
}

/** Au-delà, un paiement resté `en_attente` est déclaré échoué. */
export const DELAI_EXPIRATION_MS = 15 * 60 * 1000;

export class PaiementsService {
  private readonly logger = new Logger('Paiements');

  constructor(
    private readonly depot: DepotPaiements,
    private readonly commandes: SourceCommandes,
    /** Fournisseurs par nom ; `actif` reçoit les nouveaux paiements. */
    private readonly fournisseurs: Map<string, FournisseurPaiement>,
    private readonly actif: string,
  ) {
    if (!fournisseurs.has(actif)) throw new Error(`Fournisseur inconnu : ${actif}`);
  }

  async initier(clientId: Uuid, saisie: SaisiePaiement, correlationId?: string) {
    let commande;
    try {
      commande = await this.commandes.montant(saisie.commandeId, clientId);
    } catch (e) {
      if (e instanceof CommandesIndisponible) throw new ErreurMetier('SERVICE_INDISPONIBLE');
      throw e;
    }
    if (commande === 'introuvable') throw new ErreurMetier('COMMANDE_INTROUVABLE');
    if (commande.modePaiement === 'especes') throw new ErreurMetier('MODE_PAIEMENT_ESPECES');
    if (STATUTS_COMMANDE_NON_PAYABLES.includes(commande.statut))
      throw new ErreurMetier('COMMANDE_NON_PAYABLE');

    const existant = await this.depot.actifPourCommande(saisie.commandeId);
    if (existant) throw this.conflit(existant);

    const fournisseur = this.fournisseurs.get(this.actif)!;
    // Le montant vient de Commandes, jamais du client.
    const paiement: PaiementEnregistre = {
      id: randomUUID(),
      commandeId: saisie.commandeId,
      clientId,
      montant: commande.total,
      operateur: saisie.operateur,
      fournisseur: fournisseur.nom,
      statut: 'en_attente',
      telephoneMasque: masquerTelephone(saisie.telephone),
      creeLe: new Date(),
    };
    try {
      await this.depot.creer(
        paiement,
        evenement(
          'paiements.paiement.initie',
          {
            paiementId: paiement.id,
            commandeId: paiement.commandeId,
            montant: paiement.montant,
            operateur: paiement.operateur,
          },
          correlationId,
        ),
      );
    } catch (e) {
      if (e instanceof ConflitPaiementActif) {
        const actif = await this.depot.actifPourCommande(saisie.commandeId);
        throw actif ? this.conflit(actif) : new ErreurMetier('PAIEMENT_EN_COURS');
      }
      throw e;
    }

    try {
      const { referenceAgregateur } = await fournisseur.initier({
        paiementId: paiement.id,
        montant: paiement.montant,
        operateur: paiement.operateur,
        telephone: saisie.telephone,
      });
      await this.depot.definirReference(paiement.id, referenceAgregateur);
      paiement.referenceAgregateur = referenceAgregateur;
    } catch (e) {
      this.logger.error(`Initiation ${paiement.id} refusée : ${(e as Error).message}`);
      await this.finaliser(
        paiement.id,
        { statut: 'echoue', raison: 'AGREGATEUR_INDISPONIBLE' },
        correlationId,
      );
      throw new ErreurMetier('SERVICE_INDISPONIBLE');
    }
    return paiement;
  }

  /** Lecture réservée au client propriétaire et à l'admin ; 404 pour les autres. */
  async lire(id: Uuid, utilisateurId: Uuid, roles: string[]) {
    const p = await this.depot.lire(id);
    if (!p || (p.clientId !== utilisateurId && !roles.includes('admin')))
      throw new ErreurMetier('PAIEMENT_INTROUVABLE');
    return p;
  }

  /**
   * Notification d'un agrégateur : signature vérifiée, puis traitement idempotent
   * (un paiement déjà final n'est plus modifié et aucun événement n'est republié).
   * @returns `true` si la notification a changé le paiement.
   */
  async notifier(agregateur: string, corpsBrut: Buffer, enTetes: EnTetes): Promise<boolean> {
    const fournisseur = this.fournisseurs.get(agregateur);
    const n = fournisseur?.verifierNotification(corpsBrut, enTetes);
    if (!fournisseur || !n) throw new ErreurMetier('SIGNATURE_INVALIDE');

    const p = await this.depot.lire(n.paiementId);
    if (!p || p.fournisseur !== fournisseur.nom) {
      this.logger.warn(
        `Notification ${agregateur} pour un paiement inconnu (${n.paiementId}), ignorée.`,
      );
      return false;
    }
    if (n.statut === 'reussi' && n.montant !== undefined && n.montant !== p.montant) {
      this.logger.error(
        `Montant incohérent pour ${p.id} : ${n.montant} reçu, ${p.montant} attendu.`,
      );
      return this.finaliser(p.id, {
        statut: 'echoue',
        raison: 'MONTANT_INCOHERENT',
        referenceAgregateur: n.referenceAgregateur,
      });
    }
    return this.finaliser(p.id, {
      statut: n.statut,
      referenceAgregateur: n.referenceAgregateur,
      ...(n.raison ? { raison: n.raison } : {}),
    });
  }

  /**
   * Rattrapage des notifications perdues : interroge l'agrégateur pour les paiements
   * en attente depuis plus de `ageMinMs`, et fait échouer ceux qui ont expiré.
   */
  async rattraper(ageMinMs = 60_000, maintenant = new Date()) {
    const anciens = await this.depot.enAttenteDepuis(new Date(maintenant.getTime() - ageMinMs), 50);
    for (const p of anciens) {
      const f = this.fournisseurs.get(p.fournisseur);
      try {
        const s =
          f && p.referenceAgregateur ? await f.lireStatut(p.referenceAgregateur) : undefined;
        if (s && s.statut !== 'en_attente') {
          await this.finaliser(p.id, {
            statut: s.statut,
            ...(s.raison ? { raison: s.raison } : {}),
          });
        } else if (maintenant.getTime() - p.creeLe.getTime() > DELAI_EXPIRATION_MS) {
          await this.finaliser(p.id, { statut: 'echoue', raison: 'DELAI_DEPASSE' });
        }
      } catch (e) {
        this.logger.warn(`Rattrapage ${p.id} : ${(e as Error).message}`);
      }
    }
  }

  private finaliser(
    id: Uuid,
    c: { statut: 'reussi' | 'echoue'; raison?: string; referenceAgregateur?: string },
    correlationId?: string,
  ) {
    return this.depot.finaliser(id, c, (p) =>
      c.statut === 'reussi'
        ? evenement(
            'paiements.paiement.reussi',
            {
              paiementId: p.id,
              commandeId: p.commandeId,
              montant: p.montant,
              operateur: p.operateur,
              referenceAgregateur: p.referenceAgregateur ?? '',
            },
            correlationId,
          )
        : evenement(
            'paiements.paiement.echoue',
            {
              paiementId: p.id,
              commandeId: p.commandeId,
              operateur: p.operateur,
              raison: p.raison ?? 'ECHEC',
            },
            correlationId,
          ),
    );
  }

  private conflit(p: PaiementEnregistre) {
    return new ErreurMetier(p.statut === 'reussi' ? 'PAIEMENT_DEJA_REUSSI' : 'PAIEMENT_EN_COURS', {
      paiementId: p.id,
    });
  }
}
