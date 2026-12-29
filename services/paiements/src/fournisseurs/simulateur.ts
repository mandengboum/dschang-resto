import { Logger } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { signatureValide, signer } from '../domaine/signature.js';
import type {
  DemandePaiement,
  DemandeRemboursement,
  DemandeVersement,
  EnTetes,
  FournisseurPaiement,
  NotificationPaiement,
  StatutFournisseur,
} from './fournisseur-paiement.js';

export interface OptionsSimulateur {
  secret: string;
  /** URL complète de `/paiements/notifications/simulateur` (le service lui-même). */
  urlNotification: string;
  /** Délai avant la notification ; 5 s par défaut. */
  delaiMs?: number;
  /** Envoi HTTP, remplaçable dans les tests. */
  envoyer?: (url: string, corps: string, enTetes: Record<string, string>) => Promise<number>;
}

interface Operation {
  echeance: number;
  resultat: NotificationPaiement;
}

/** Raison d'échec simulée (numéro finissant par 0). */
export const RAISON_REFUS_SIMULE = 'REFUS_OPERATEUR';

/**
 * Agrégateur de test : un numéro finissant par 0 échoue, sinon réussite après 5 s.
 * Le résultat arrive par une vraie notification HTTP signée, pour exercer le même chemin qu'en production.
 */
export class Simulateur implements FournisseurPaiement {
  readonly nom = 'simulateur';
  private readonly logger = new Logger('Simulateur');
  private readonly operations = new Map<string, Operation>();
  private readonly minuteurs = new Set<NodeJS.Timeout>();
  private readonly delaiMs: number;
  private readonly envoyer: NonNullable<OptionsSimulateur['envoyer']>;

  constructor(private readonly options: OptionsSimulateur) {
    if (!options.secret) throw new Error('PAIEMENTS_SIMULATEUR_SECRET est requis');
    this.delaiMs = options.delaiMs ?? 5000;
    this.envoyer = options.envoyer ?? envoyerHttp;
  }

  async initier(d: DemandePaiement) {
    const referenceAgregateur = `SIM-${randomUUID()}`;
    const echoue = d.telephone.endsWith('0');
    const resultat: NotificationPaiement = {
      paiementId: d.paiementId,
      referenceAgregateur,
      statut: echoue ? 'echoue' : 'reussi',
      ...(echoue ? { raison: RAISON_REFUS_SIMULE } : {}),
      montant: d.montant,
    };
    this.operations.set(referenceAgregateur, { echeance: Date.now() + this.delaiMs, resultat });
    const minuteur = setTimeout(() => {
      this.minuteurs.delete(minuteur);
      void this.notifier(resultat);
    }, this.delaiMs);
    this.minuteurs.add(minuteur);
    return { referenceAgregateur };
  }

  verifierNotification(corpsBrut: Buffer, enTetes: EnTetes): NotificationPaiement | null {
    if (!signatureValide(corpsBrut, enTetes['x-signature'], this.options.secret)) return null;
    let corps: unknown;
    try {
      corps = JSON.parse(corpsBrut.toString('utf8'));
    } catch {
      return null;
    }
    return lireNotification(corps);
  }

  async lireStatut(referenceAgregateur: string): Promise<StatutFournisseur> {
    const op = this.operations.get(referenceAgregateur);
    if (!op) return { statut: 'echoue', raison: 'REFERENCE_INCONNUE' };
    if (Date.now() < op.echeance) return { statut: 'en_attente' };
    const { statut, raison } = op.resultat;
    return raison ? { statut, raison } : { statut };
  }

  /** Remboursement simulé : toujours accepté. */
  async rembourser(d: DemandeRemboursement) {
    return { referenceAgregateur: `SIMR-${d.remboursementId}` };
  }

  async lireStatutRemboursement(): Promise<StatutFournisseur> {
    return { statut: 'reussi' };
  }

  /** Versement simulé, aucun argent envoyé : même règle que les paiements, un numéro finissant par 0 échoue. */
  async verser(d: DemandeVersement) {
    return {
      referenceAgregateur: `${d.telephone.endsWith('0') ? 'SIMV-KO' : 'SIMV'}-${d.referenceId}`,
    };
  }

  async lireStatutVersement(referenceAgregateur: string): Promise<StatutFournisseur> {
    return referenceAgregateur.startsWith('SIMV-KO')
      ? { statut: 'echoue', raison: RAISON_REFUS_SIMULE }
      : { statut: 'reussi' };
  }

  /** Corps envoyé : `{ reference, referenceMarchand, statut, raison?, montant }`. */
  private async notifier(r: NotificationPaiement) {
    const corps = JSON.stringify({
      reference: r.referenceAgregateur,
      referenceMarchand: r.paiementId,
      statut: r.statut,
      ...(r.raison ? { raison: r.raison } : {}),
      montant: r.montant,
    });
    const enTetes = {
      'content-type': 'application/json',
      'x-signature': signer(corps, this.options.secret),
    };
    for (let essai = 1; essai <= 3; essai++) {
      try {
        const statut = await this.envoyer(this.options.urlNotification, corps, enTetes);
        if (statut < 500) return;
      } catch (e) {
        this.logger.warn(
          `Notification ${r.referenceAgregateur}, essai ${essai} : ${(e as Error).message}`,
        );
      }
      await new Promise((ok) => setTimeout(ok, 500 * essai));
    }
    this.logger.error(
      `Notification ${r.referenceAgregateur} non délivrée ; le rattrapage la reprendra.`,
    );
  }

  arreter() {
    for (const m of this.minuteurs) clearTimeout(m);
    this.minuteurs.clear();
  }
}

function lireNotification(c: unknown): NotificationPaiement | null {
  if (typeof c !== 'object' || c === null) return null;
  const o = c as Record<string, unknown>;
  if (typeof o.reference !== 'string' || typeof o.referenceMarchand !== 'string') return null;
  if (o.statut !== 'reussi' && o.statut !== 'echoue') return null;
  return {
    paiementId: o.referenceMarchand,
    referenceAgregateur: o.reference,
    statut: o.statut,
    ...(typeof o.raison === 'string' ? { raison: o.raison } : {}),
    ...(typeof o.montant === 'number' ? { montant: o.montant } : {}),
  };
}

async function envoyerHttp(url: string, corps: string, enTetes: Record<string, string>) {
  const r = await fetch(url, {
    method: 'POST',
    body: corps,
    headers: enTetes,
    signal: AbortSignal.timeout(5000),
  });
  return r.status;
}
