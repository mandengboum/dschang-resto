import { Injectable, Logger } from '@nestjs/common';
import { marquerTraite } from '@resto/base-mongo';
import type { Evenement } from '@resto/contracts';
import { DepotCommandes } from '../commandes/depot.js';
import { appliquerStatutPaiement } from '../commandes/transitions.js';

export type EvenementPaiement = Evenement<
  'paiements.paiement.reussi' | 'paiements.paiement.echoue' | 'paiements.paiement.rembourse'
>;

export const SUJETS_PAIEMENT = [
  'paiements.paiement.reussi',
  'paiements.paiement.echoue',
  'paiements.paiement.rembourse',
] as const;

const STATUTS = {
  'paiements.paiement.reussi': 'reussi',
  'paiements.paiement.echoue': 'echoue',
  'paiements.paiement.rembourse': 'rembourse',
} as const;

/**
 * Met à jour `statutPaiement` d'après les événements du service Paiements.
 * Un `id` d'enveloppe déjà traité est ignoré (règle 6). Un paiement réussi n'est jamais
 * écrasé par un échec arrivé ensuite (nouvel essai raté après coup, ou messages dans le désordre) ;
 * seul un remboursement le remplace, et rien ne remplace un remboursement.
 * Chaque changement publie `commandes.commande.paiement_change` (outbox, même transaction), que la
 * passerelle relaie dans les flux SSE : l'écran du restaurateur voit qu'il peut accepter.
 */
@Injectable()
export class TraitementPaiements {
  private readonly logger = new Logger('Paiements');

  constructor(private readonly depot: DepotCommandes) {}

  /** Renvoie ce qui a été fait, pour les journaux et les tests. */
  async traiter(e: EvenementPaiement): Promise<'applique' | 'doublon' | 'ignore'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      const commande = await this.depot.lire(e.donnees.commandeId, c, true);
      if (!commande || commande.modePaiement !== 'mobile_money') {
        this.logger.warn(
          `${e.sujet} ignoré : commande ${e.donnees.commandeId} inconnue ou en espèces`,
        );
        return 'ignore';
      }
      const nouveau = STATUTS[e.sujet];
      const actuel = commande.statutPaiement;
      if (actuel === nouveau || actuel === 'rembourse') return 'ignore';
      if (actuel === 'reussi' && nouveau !== 'rembourse') return 'ignore';
      await appliquerStatutPaiement(this.depot, c, commande, nouveau, e.correlationId);
      return 'applique';
    });
  }
}
