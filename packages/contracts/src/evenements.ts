/**
 * Événements NATS JetStream échangés entre services.
 *
 * Sujet : `<domaine>.<entité>.<évènement>` (voir CONTRIBUTING.md).
 * Chaque message est une enveloppe `Evenement<S>` ; `id` sert de clé d'idempotence
 * (en-tête `Nats-Msg-Id`) : un consommateur qui reçoit deux fois le même `id` l'ignore.
 * Un changement incompatible d'une charge utile crée une nouvelle `version`, jamais une modification en place.
 */
import type { IsoDate, IsoDateTime, HeureLocale, MontantXaf, Role, Uuid } from './common.js';
import type {
  ModeCommande,
  ModePaiement,
  Operateur,
  StatutCommande,
  StatutPaiementCommande,
  StatutReservation,
} from './domaine.js';

/** Flux JetStream, un par domaine émetteur. */
export const FLUX = {
  COMPTES: 'COMPTES',
  RESTAURANTS: 'RESTAURANTS',
  COMMANDES: 'COMMANDES',
  RESERVATIONS: 'RESERVATIONS',
  PAIEMENTS: 'PAIEMENTS',
} as const;

export interface ChargesUtiles {
  'comptes.utilisateur.cree': {
    utilisateurId: Uuid;
    roles: Role[];
    telephone?: string;
    email?: string;
    langue: 'fr' | 'en';
  };

  'restaurants.restaurant.soumis': { restaurantId: Uuid; proprietaireId: Uuid; nom: string };
  'restaurants.restaurant.valide': { restaurantId: Uuid; proprietaireId: Uuid; adminId: Uuid };
  'restaurants.restaurant.refuse': {
    restaurantId: Uuid;
    proprietaireId: Uuid;
    adminId: Uuid;
    motif: string;
  };
  'restaurants.restaurant.suspendu': {
    restaurantId: Uuid;
    proprietaireId: Uuid;
    adminId: Uuid;
    motif: string;
  };
  'restaurants.services.modifies': {
    restaurantId: Uuid;
    livraison: boolean;
    emporter: boolean;
    reservation: boolean;
    fraisLivraison: MontantXaf;
  };

  'commandes.commande.creee': {
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    mode: ModeCommande;
    modePaiement: ModePaiement;
    sousTotal: MontantXaf;
    fraisLivraison: MontantXaf;
    total: MontantXaf;
    commission: MontantXaf;
  };
  'commandes.commande.statut_change': {
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    mode: ModeCommande;
    ancien: StatutCommande;
    nouveau: StatutCommande;
    parUtilisateurId: Uuid;
    motif?: string;
  };

  /** Le statut de paiement d'une commande a changé (événement de Paiements appliqué). Relayé en SSE. */
  'commandes.commande.paiement_change': {
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    ancien: StatutPaiementCommande;
    nouveau: StatutPaiementCommande;
  };

  'reservations.reservation.creee': {
    reservationId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    date: IsoDate;
    heure: HeureLocale;
    personnes: number;
  };
  'reservations.reservation.statut_change': {
    reservationId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    ancien: StatutReservation;
    nouveau: StatutReservation;
    parUtilisateurId: Uuid;
  };

  'paiements.paiement.initie': {
    paiementId: Uuid;
    commandeId: Uuid;
    montant: MontantXaf;
    operateur: Operateur;
  };
  'paiements.paiement.reussi': {
    paiementId: Uuid;
    commandeId: Uuid;
    montant: MontantXaf;
    operateur: Operateur;
    referenceAgregateur: string;
  };
  'paiements.paiement.echoue': {
    paiementId: Uuid;
    commandeId: Uuid;
    operateur: Operateur;
    raison: string;
  };
}

export type SujetEvenement = keyof ChargesUtiles;

export interface Evenement<S extends SujetEvenement = SujetEvenement> {
  id: Uuid;
  sujet: S;
  version: 1;
  produitLe: IsoDateTime;
  /** Identifiant de la requête HTTP d'origine (en-tête `X-Request-Id`), pour suivre un parcours de bout en bout. */
  correlationId?: string;
  donnees: ChargesUtiles[S];
}

export const SUJETS: readonly SujetEvenement[] = [
  'comptes.utilisateur.cree',
  'restaurants.restaurant.soumis',
  'restaurants.restaurant.valide',
  'restaurants.restaurant.refuse',
  'restaurants.restaurant.suspendu',
  'restaurants.services.modifies',
  'commandes.commande.creee',
  'commandes.commande.statut_change',
  'commandes.commande.paiement_change',
  'reservations.reservation.creee',
  'reservations.reservation.statut_change',
  'paiements.paiement.initie',
  'paiements.paiement.reussi',
  'paiements.paiement.echoue',
];

export const FORMAT_SUJET = /^[a-z]+\.[a-z_]+\.[a-z_]+$/;

/**
 * Sujets exacts d'un flux JetStream. Ne jamais déclarer un flux avec un joker (`commandes.>`) :
 * il capturerait aussi les requêtes request/reply (`commandes.commande.lire`) et y répondrait à la place du service.
 */
export function sujetsDuFlux(flux: (typeof FLUX)[keyof typeof FLUX]): SujetEvenement[] {
  return SUJETS.filter((s) => fluxDuSujet(s) === flux);
}

export function fluxDuSujet(sujet: SujetEvenement): (typeof FLUX)[keyof typeof FLUX] {
  return sujet.split('.')[0]!.toUpperCase() as (typeof FLUX)[keyof typeof FLUX];
}

/**
 * Requêtes synchrones NATS (request/reply) entre services, pour les lectures qui ne peuvent pas attendre un événement.
 * Délai maximal : 2 s ; au-delà, l'appelant répond 503 au client.
 */
export interface RequetesInternes {
  /** Commandes → Restaurants : prix et disponibilité des plats au moment de la commande. */
  'restaurants.carte.verifier': {
    requete: { restaurantId: Uuid; platIds: Uuid[] };
    reponse: {
      nom: string;
      restaurantOuvert: boolean;
      statut: 'valide' | 'autre';
      services: { livraison: boolean; emporter: boolean; reservation: boolean };
      fraisLivraison: MontantXaf;
      /** Codes des quartiers desservis ; vide = toute la ville. */
      zoneLivraison: string[];
      plats: { platId: Uuid; nom: string; prix: MontantXaf; disponible: boolean }[];
    };
  };
  /** Commandes, Réservations → Restaurants : l'utilisateur gère-t-il ce restaurant ? */
  'restaurants.restaurant.proprietaire': {
    requete: { restaurantId: Uuid; utilisateurId: Uuid };
    reponse: { proprietaire: boolean };
  };
  /** Réservations → Restaurants : configuration des créneaux. */
  'restaurants.reservation.config': {
    requete: { restaurantId: Uuid };
    reponse: {
      nom: string;
      statut: 'valide' | 'autre';
      actif: boolean;
      dureeCreneauMinutes: number;
      placesParCreneau: number;
      /** Plusieurs plages par jour possibles ; fermeture < ouverture = la plage finit le lendemain. */
      horaires: { jour: number; ouverture: HeureLocale; fermeture: HeureLocale }[];
    };
  };
  /** Paiements → Commandes : montant à encaisser. */
  'commandes.commande.montant': {
    requete: { commandeId: Uuid; clientId: Uuid };
    reponse: { total: MontantXaf; modePaiement: ModePaiement; statut: StatutCommande };
  };
  /** Passerelle → Commandes : commande complète, pour alimenter les flux SSE à chaque événement. */
  'commandes.commande.lire': {
    requete: { commandeId: Uuid };
    /** Objet `Commande` de l'OpenAPI. */
    reponse: Record<string, unknown>;
  };
}

export type SujetRequete = keyof RequetesInternes;

/**
 * Réponse d'erreur d'une requête interne, à la place de la réponse normale.
 * Ex. commande inconnue : `{ erreur: { code: 'COMMANDE_INTROUVABLE' } }`.
 */
export interface ErreurInterne {
  erreur: { code: string; message?: string };
}
export type ReponseInterne<S extends SujetRequete> = RequetesInternes[S]['reponse'] | ErreurInterne;

export function estErreurInterne(r: unknown): r is ErreurInterne {
  return typeof r === 'object' && r !== null && 'erreur' in r;
}
export const DELAI_REQUETE_MS = 2000;
