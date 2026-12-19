/** Ligne figée d'une commande, telle que relue par `commandes.commande.lire`. */
export interface LigneLue {
  platId: string;
  nom: string;
  prixUnitaire: number;
  quantite: number;
}

/** Partie de l'objet `Commande` de l'OpenAPI utile à la vue de lecture des ventes. */
export interface CommandeLue {
  id: string;
  restaurantId: string;
  clientId: string;
  mode: string;
  modePaiement: string;
  statut: string;
  statutPaiement?: string;
  sousTotal: number;
  fraisLivraison: number;
  total: number;
  lignes: LigneLue[];
  creeLe: string;
}

export interface ResumeRestaurant {
  nom: string;
  quartier: string;
  proprietaireId: string;
}

/**
 * Lectures auprès des autres services (requêtes NATS request/reply, 2 s au plus).
 * Un service injoignable lève 503 `SERVICE_INDISPONIBLE`, sauf mention contraire.
 */
export interface SourcesExternes {
  /** Commandes : le client a-t-il une commande `livree` ou `servie` dans ce restaurant ? */
  aCommandeTerminee(clientId: string, restaurantId: string): Promise<boolean>;
  /** Comptes : nom complet de l'utilisateur ; `undefined` si inconnu ou injoignable (jamais d'erreur). */
  nomUtilisateur(utilisateurId: string): Promise<string | undefined>;
  /** Restaurants : l'utilisateur gère-t-il ce restaurant ? (inconnu = non) */
  estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean>;
  /** Restaurants : en-tête du rapport ; `null` si le restaurant est inconnu. */
  resumeRestaurant(restaurantId: string): Promise<ResumeRestaurant | null>;
  /** Commandes : commande complète ; `null` si inconnue. */
  lireCommande(commandeId: string): Promise<CommandeLue | null>;
}

export const SOURCES = Symbol('SOURCES');
