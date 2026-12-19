import type { Evenement } from '@resto/contracts';

/** Flux JetStream suivis par la passerelle. */
export type FluxSuivi = 'COMMANDES' | 'LIVRAISONS';

/** Ce dont les flux SSE ont besoin, isolé de NATS pour pouvoir le tester. */
export interface SourceCommandes {
  /**
   * Suit les événements d'un flux JetStream (`commandes.commande.*` ou `livraisons.*`).
   * `depuisSequence` reprend après une coupure (en-tête `Last-Event-ID`) ; sinon seuls les
   * nouveaux événements arrivent. Renvoie une fonction d'arrêt.
   */
  suivre(
    flux: FluxSuivi,
    depuisSequence: number | undefined,
    surEvenement: (sequence: number, evenement: Evenement) => void,
  ): Promise<() => Promise<void>>;
  /** Commande complète (objet `Commande` de l'OpenAPI), ou `null` si elle n'existe pas. */
  lire(commandeId: string): Promise<Record<string, unknown> | null>;
  /** Course complète (objet `Course` de l'OpenAPI, sans `codeRemise`), ou `null` si elle n'existe pas. */
  lireCourse(courseId: string): Promise<Record<string, unknown> | null>;
  estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean>;
}

export const SOURCE_COMMANDES = Symbol('SOURCE_COMMANDES');
