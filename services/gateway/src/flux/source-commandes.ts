import type { Evenement } from '@resto/contracts';

/** Ce dont les flux SSE ont besoin, isolé de NATS pour pouvoir le tester. */
export interface SourceCommandes {
  /**
   * Suit les événements `commandes.commande.*`. `depuisSequence` reprend après une coupure
   * (en-tête `Last-Event-ID`) ; sinon seuls les nouveaux événements arrivent.
   * Renvoie une fonction d'arrêt.
   */
  suivre(
    depuisSequence: number | undefined,
    surEvenement: (sequence: number, evenement: Evenement) => void,
  ): Promise<() => Promise<void>>;
  /** Commande complète (objet `Commande` de l'OpenAPI), ou `null` si elle n'existe pas. */
  lire(commandeId: string): Promise<Record<string, unknown> | null>;
  estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean>;
}

export const SOURCE_COMMANDES = Symbol('SOURCE_COMMANDES');
