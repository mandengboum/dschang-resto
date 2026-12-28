import { Logger } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import type { Operateur, PaiementReservation, Uuid } from '@resto/contracts';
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
  type SourceReservations,
} from './ports.js';

export interface SaisiePaiement {
  objet?: 'reservation';
  /** Id de la commande, ou de la réservation si `objet` vaut `reservation`. */
  commandeId: Uuid;
  operateur: Operateur;
  telephone: string;
}

/** Au-delà, un paiement resté `en_attente` est déclaré échoué. */
export const DELAI_EXPIRATION_MS = 15 * 60 * 1000;

/** Temps laissé à une instance pour traiter un remboursement avant qu'une autre le reprenne. */
const RESERVATION_MS = 2 * 60_000;
const REPORT_MIN_MS = 30_000;
const REPORT_MAX_MS = 6 * 60 * 60_000;

export class PaiementsService {
  private readonly logger = new Logger('Paiements');

  constructor(
    private readonly depot: DepotPaiements,
    private readonly commandes: SourceCommandes,
    /** Fournisseurs par nom ; `actif` reçoit les nouveaux paiements. */
    private readonly fournisseurs: Map<string, FournisseurPaiement>,
    private readonly actif: string,
    private readonly reservations?: SourceReservations,
  ) {
    if (!fournisseurs.has(actif)) throw new Error(`Fournisseur inconnu : ${actif}`);
  }

  async initier(clientId: Uuid, saisie: SaisiePaiement, correlationId?: string) {
    let total;
    try {
      total =
        saisie.objet === 'reservation'
          ? await this.totalReservation(saisie.commandeId, clientId)
          : await this.totalCommande(saisie.commandeId, clientId);
    } catch (e) {
      if (e instanceof CommandesIndisponible) throw new ErreurMetier('SERVICE_INDISPONIBLE');
      throw e;
    }

    const existant = await this.depot.actifPourCommande(saisie.commandeId);
    if (existant) throw this.conflit(existant);

    const fournisseur = this.fournisseurs.get(this.actif)!;
    // Le montant vient de Commandes ou de Réservations, jamais du client.
    const paiement: PaiementEnregistre = {
      id: randomUUID(),
      ...(saisie.objet ? { objet: saisie.objet } : {}),
      commandeId: saisie.commandeId,
      clientId,
      montant: total,
      operateur: saisie.operateur,
      fournisseur: fournisseur.nom,
      statut: 'en_attente',
      telephoneMasque: masquerTelephone(saisie.telephone),
      creeLe: new Date(),
    };
    try {
      await this.depot.creer(
        paiement,
        paiement.objet === 'reservation'
          ? evenement('paiements.reservation.initie', surReservation(paiement), correlationId)
          : evenement(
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

  private async totalCommande(commandeId: Uuid, clientId: Uuid) {
    const commande = await this.commandes.montant(commandeId, clientId);
    if (commande === 'introuvable') throw new ErreurMetier('COMMANDE_INTROUVABLE');
    if (commande.modePaiement === 'especes') throw new ErreurMetier('MODE_PAIEMENT_ESPECES');
    if (STATUTS_COMMANDE_NON_PAYABLES.includes(commande.statut))
      throw new ErreurMetier('COMMANDE_NON_PAYABLE');
    return commande.total;
  }

  private async totalReservation(reservationId: Uuid, clientId: Uuid) {
    if (!this.reservations) throw new CommandesIndisponible();
    const r = await this.reservations.montant(reservationId, clientId);
    if (r === 'introuvable') throw new ErreurMetier('RESERVATION_INTROUVABLE');
    if (r.payable) return r.total;
    // Déjà payée : on le dit, plutôt que « ne peut plus être payée ».
    const existant = await this.depot.actifPourCommande(reservationId);
    throw existant ? this.conflit(existant) : new ErreurMetier('RESERVATION_NON_PAYABLE');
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

  /**
   * Commande refusée ou annulée, réservation à rembourser, ou réclamation acceptée avec
   * remboursement : tout est rendu si le client a payé.
   */
  async commandeClose(commandeId: Uuid) {
    await this.depot.clore(commandeId);
    await this.traiterRemboursements();
  }

  /**
   * Envoie les remboursements dus et relit ceux qui sont partis. Un remboursement n'est jamais
   * abandonné : après un refus ou une panne il est retenté, de plus en plus tard (6 h au plus).
   * Le montant est toujours le total payé ; la commission de la plateforme n'intervient pas ici,
   * elle reste due par le restaurant (voir Avis et rapports).
   */
  async traiterRemboursements(maintenant = new Date()) {
    const pris = await this.depot.prendreRemboursements(
      new Date(maintenant.getTime() + RESERVATION_MS),
      20,
    );
    for (const r of pris) {
      const p = r.paiement;
      const report = () =>
        new Date(
          maintenant.getTime() + Math.min(REPORT_MIN_MS * 2 ** (r.essais - 1), REPORT_MAX_MS),
        );
      try {
        const f = this.fournisseurs.get(p.fournisseur);
        if (!f || !p.referenceAgregateur) throw new Error('fournisseur ou référence manquants');
        let reference = r.referenceAgregateur;
        if (!reference) {
          reference = (
            await f.rembourser({
              remboursementId: r.referenceId,
              referencePaiement: p.referenceAgregateur,
              montant: p.montant,
            })
          ).referenceAgregateur;
          await this.depot.remboursementEnvoye(p.id, reference);
        }
        const s = await f.lireStatutRemboursement(reference);
        if (s.statut === 'reussi') {
          await this.depot.terminerRemboursement(p.id, (x) =>
            x.objet === 'reservation'
              ? evenement('paiements.reservation.rembourse', surReservation(x))
              : evenement('paiements.paiement.rembourse', {
                  paiementId: x.id,
                  commandeId: x.commandeId,
                  montant: x.montant,
                  operateur: x.operateur,
                }),
          );
        } else if (s.statut === 'echoue') {
          this.logger.error(`Remboursement ${p.id} refusé : ${s.raison ?? 'ECHEC'}, à retenter`);
          await this.depot.reporterRemboursement(p.id, {
            prochainEssai: report(),
            raison: s.raison ?? 'ECHEC',
            nouvelleReference: randomUUID(),
          });
        } else {
          await this.depot.reporterRemboursement(p.id, { prochainEssai: report() });
        }
      } catch (e) {
        this.logger.error(`Remboursement ${p.id} : ${(e as Error).message}, à retenter`);
        await this.depot.reporterRemboursement(p.id, {
          prochainEssai: report(),
          raison: (e as Error).message.slice(0, 300),
        });
      }
    }
  }

  private finaliser(
    id: Uuid,
    c: { statut: 'reussi' | 'echoue'; raison?: string; referenceAgregateur?: string },
    correlationId?: string,
  ) {
    return this.depot.finaliser(id, c, (p) => {
      if (p.objet === 'reservation')
        return c.statut === 'reussi'
          ? evenement(
              'paiements.reservation.reussi',
              { ...surReservation(p), referenceAgregateur: p.referenceAgregateur ?? '' },
              correlationId,
            )
          : evenement(
              'paiements.reservation.echoue',
              { ...surReservation(p), raison: p.raison ?? 'ECHEC' },
              correlationId,
            );
      return c.statut === 'reussi'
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
          );
    });
  }

  private conflit(p: PaiementEnregistre) {
    return new ErreurMetier(p.statut === 'reussi' ? 'PAIEMENT_DEJA_REUSSI' : 'PAIEMENT_EN_COURS', {
      paiementId: p.id,
    });
  }
}

/** Charge utile commune aux événements `paiements.reservation.*`. */
function surReservation(p: PaiementEnregistre): PaiementReservation {
  return {
    paiementId: p.id,
    reservationId: p.commandeId,
    montant: p.montant,
    operateur: p.operateur,
  };
}
