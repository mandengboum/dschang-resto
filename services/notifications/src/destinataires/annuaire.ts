import type { Langue } from '@resto/contracts';

/** Lectures auprès des autres services (Comptes, Restaurants), indépendantes du transport. */
export interface Annuaire {
  /** Langue de l'utilisateur ; `null` s'il est inconnu. Lève une erreur si Comptes ne répond pas. */
  langue(utilisateurId: string): Promise<Langue | null>;
  /** Nom et propriétaire ; `null` si le restaurant est inconnu. Lève une erreur si Restaurants ne répond pas. */
  restaurant(restaurantId: string): Promise<{ nom: string; proprietaireId: string } | null>;
}

export const ANNUAIRE = Symbol('ANNUAIRE');
