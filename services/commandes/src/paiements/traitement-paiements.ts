import { Injectable, Logger } from '@nestjs/common';
import type { Evenement } from '@resto/contracts';
import { DepotCommandes } from '../commandes/depot.js';
import { ajouterEvenement } from '../evenements/outbox.js';

export type EvenementPaiement = Evenement<
  'paiements.paiement.reussi' | 'paiements.paiement.echoue'
>;

export const SUJETS_PAIEMENT = ['paiements.paiement.reussi', 'paiements.paiement.echoue'] as const;

/**
 * Met à jour `statutPaiement` d'après les événements du service Paiements.
 * Un `id` d'enveloppe déjà traité est ignoré (règle 6). Un paiement réussi n'est jamais
 * écrasé par un échec arrivé ensuite (nouvel essai raté après coup, ou messages dans le désordre).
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
      if (!(await this.depot.marquerTraite(c, e.id, e.sujet))) return 'doublon';
      const commande = await this.depot.lire(e.donnees.commandeId, c, true);
      if (!commande || commande.modePaiement !== 'mobile_money') {
        this.logger.warn(
          `${e.sujet} ignoré : commande ${e.donnees.commandeId} inconnue ou en espèces`,
        );
        return 'ignore';
      }
      const nouveau = e.sujet === 'paiements.paiement.reussi' ? 'reussi' : 'echoue';
      if (commande.statutPaiement === 'reussi' || commande.statutPaiement === nouveau)
        return 'ignore';
      await this.depot.changerStatutPaiement(c, commande.id, nouveau);
      await ajouterEvenement(
        c,
        'commandes.commande.paiement_change',
        {
          commandeId: commande.id,
          restaurantId: commande.restaurantId,
          clientId: commande.clientId,
          ancien: commande.statutPaiement,
          nouveau,
        },
        e.correlationId,
      );
      return 'applique';
    });
  }
}
