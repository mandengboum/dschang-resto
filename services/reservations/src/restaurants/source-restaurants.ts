import type { RequetesInternes } from '@resto/contracts';

export type ConfigReservation = RequetesInternes['restaurants.reservation.config']['reponse'];

/** Lectures auprès du service Restaurants (requêtes NATS request/reply). */
export interface SourceRestaurants {
  /** `null` si le restaurant est inconnu. */
  configReservation(restaurantId: string): Promise<ConfigReservation | null>;
  estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean>;
}

export const SOURCE_RESTAURANTS = Symbol('SOURCE_RESTAURANTS');
