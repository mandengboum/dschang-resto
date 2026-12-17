import type { RequetesInternes } from '@resto/contracts';

export type InfosLivraison = RequetesInternes['commandes.commande.livraison']['reponse'];

/** Résultat d'une lecture facultative : la donnée, « inconnu », ou « indisponible » (délai ou service absent). */
export type Lecture<T> =
  { ok: true; valeur: T } | { ok: false; raison: 'introuvable' | 'indisponible' };

/** Lectures et demandes auprès des autres services (requêtes NATS request/reply, 2 s au plus). */
export interface Sources {
  /** `restaurants.restaurant.proprietaire` ; 503 `SERVICE_INDISPONIBLE` si Restaurants ne répond pas. */
  estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean>;
  /** `restaurants.restaurant.resume` : nom du restaurant, pour l'affichage. Ne lève jamais. */
  nomRestaurant(restaurantId: string): Promise<Lecture<string>>;
  /** `comptes.utilisateur.ajouter_role` ; 503 si Comptes ne répond pas. */
  ajouterRoleLivreur(
    demande: { utilisateurId: string } | { telephone: string; nom: string },
  ): Promise<{ utilisateurId: string; cree: boolean }>;
  /** `commandes.commande.livraison` : adresse, téléphone, statut et montant à encaisser. Ne lève jamais. */
  livraisonCommande(commandeId: string): Promise<Lecture<InfosLivraison>>;
}

export const SOURCES = Symbol('SOURCES');
