import type { Carte } from '../domaine/prix.js';

/** Lectures auprès du service Restaurants (requêtes NATS request/reply). */
export interface SourceRestaurants {
  /** Carte, services et état du restaurant ; `null` si le restaurant est inconnu. */
  verifierCarte(restaurantId: string, platIds: string[]): Promise<Carte | null>;
  estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean>;
}

export const SOURCE_RESTAURANTS = Symbol('SOURCE_RESTAURANTS');
