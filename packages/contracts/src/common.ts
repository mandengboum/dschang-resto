/**
 * Types partagés par tous les services.
 *
 * Règles :
 * - Les montants sont des entiers en francs CFA (XAF), sans décimales.
 * - Les identifiants sont des UUID v4 (chaîne).
 * - Les dates sont des chaînes ISO 8601 en UTC (`2026-12-15T09:30:00Z`).
 * - Les numéros de téléphone sont au format E.164 (`+2376XXXXXXXX`).
 */

export type Uuid = string;
export type IsoDateTime = string;
/** Date seule, `AAAA-MM-JJ`, heure locale de Dschang (Africa/Douala). */
export type IsoDate = string;
/** Heure seule, `HH:MM`, heure locale de Dschang. */
export type HeureLocale = string;
export type MontantXaf = number;
export type TelephoneE164 = string;

export const FUSEAU_HORAIRE = 'Africa/Douala';
/**
 * Part de la plateforme sur le prix des plats payés en ligne ; elle couvre aussi les frais de l'agrégateur de
 * paiement. Chaque commande garde la commission calculée à sa création.
 */
export const TAUX_COMMISSION_MAX = 0.075;

/**
 * Version (date) des conditions d'utilisation et de la politique de confidentialité en vigueur.
 * La même valeur est affichée par l'app (`versionConditions`). La changer redemande l'accord de
 * chaque compte à sa prochaine ouverture de l'app.
 */
export const VERSION_CONDITIONS = '2027-01-01';

export type Langue = 'fr' | 'en';

export type Role = 'client' | 'restaurateur' | 'livreur' | 'admin';
export const ROLES: readonly Role[] = ['client', 'restaurateur', 'livreur', 'admin'];

/** Texte affiché aux utilisateurs, dans les deux langues. */
export interface TexteBilingue {
  fr: string;
  en: string;
}

/** Corps d'erreur commun à toutes les réponses 4xx/5xx de la passerelle. */
export interface ErreurApi {
  /** Code stable, en SCREAMING_SNAKE_CASE, utilisé par l'application pour choisir le message. */
  code: string;
  message: string;
  details?: Record<string, unknown>;
}

export interface Page<T> {
  elements: T[];
  page: number;
  taillePage: number;
  total: number;
}

/** Commission de la plateforme, arrondie à l'unité inférieure. */
export function calculerCommission(montant: MontantXaf, taux = TAUX_COMMISSION_MAX): MontantXaf {
  if (!Number.isInteger(montant) || montant < 0) {
    throw new RangeError('Le montant doit être un entier positif en XAF');
  }
  if (taux < 0 || taux > TAUX_COMMISSION_MAX) {
    throw new RangeError(
      `Le taux de commission doit être compris entre 0 et ${TAUX_COMMISSION_MAX}`,
    );
  }
  // Taux en millièmes : le calcul reste en entiers, sans erreur d'arrondi.
  return Math.floor((montant * Math.round(taux * 1000)) / 1000);
}

/** Prix minimum d'une réservation, fixé par le restaurant pour chaque type de table (nombre de places indifférent). */
export const PRIX_RESERVATION_MIN: MontantXaf = 500;
/**
 * Part de la plateforme sur chaque réservation payée, quel que soit le prix. Elle reste due, à la charge
 * du restaurant, quand c'est lui qui refuse ou annule et que le client est remboursé en entier.
 */
export const COMMISSION_RESERVATION: MontantXaf = 200;

/**
 * Codes d'erreur communs. Chaque service peut ajouter ses codes métier (liste dans docs/architecture.md),
 * mais réutilise ceux-ci pour les cas génériques.
 */
export const CODES_ERREUR_COMMUNS = {
  VALIDATION: 400,
  IDEMPOTENCY_KEY_REQUISE: 400,
  MOTIF_REQUIS: 400,
  NON_AUTHENTIFIE: 401,
  JETON_INVALIDE: 401,
  ROLE_REQUIS: 403,
  NON_PROPRIETAIRE: 403,
  TRANSITION_INTERDITE: 409,
  IDEMPOTENCE_CONFLIT: 409,
  TROP_DE_DEMANDES: 429,
  SERVICE_INDISPONIBLE: 503,
} as const;
export type CodeErreurCommun = keyof typeof CODES_ERREUR_COMMUNS;

/** Codes d'erreur métier par service : l'app choisit son message à partir du code. */
export const CODES_ERREUR_METIER = {
  comptes: {
    CODE_INVALIDE: 401,
    CODE_EXPIRE: 401,
    IDENTIFIANTS_INVALIDES: 401,
    TROP_D_ESSAIS: 429,
    NOM_REQUIS: 400,
    EMAIL_DEJA_UTILISE: 409,
    TELEPHONE_DEJA_UTILISE: 409,
    UTILISATEUR_INTROUVABLE: 404,
    /** Compte suspendu par un admin : connexion et renouvellement du jeton refusés. */
    COMPTE_SUSPENDU: 403,
    /** Jeton Google refusé (signature, audience, expiration ou e-mail non vérifié). */
    GOOGLE_JETON_INVALIDE: 401,
    /** Compte administrateur : connexion par mot de passe seulement (ni code e-mail, ni Google). */
    MOT_DE_PASSE_REQUIS: 403,
    /** Changement de mot de passe : le mot de passe actuel donné est faux. */
    MOT_DE_PASSE_INCORRECT: 403,
    /** Création d'un compte sans accord aux conditions en vigueur (`conditionsVersion`). */
    CONDITIONS_REQUISES: 400,
    /** Suppression refusée : commande ou livraison en cours, ou compte administrateur. */
    SUPPRESSION_IMPOSSIBLE: 409,
  },
  restaurants: {
    RESTAURANT_INTROUVABLE: 404,
    PLAT_INTROUVABLE: 404,
    IMAGE_INTROUVABLE: 404,
  },
  commandes: {
    COMMANDE_INTROUVABLE: 404,
    PLAT_INDISPONIBLE: 422,
    MODE_NON_PROPOSE: 422,
    RESTAURANT_FERME: 422,
    HORS_ZONE_LIVRAISON: 422,
    PAIEMENT_EN_ATTENTE: 409,
    /** Requête `commandes.commande.livraison` sur une commande sur place ou à emporter. */
    MODE_NON_LIVRAISON: 422,
    /** Trop de livraisons non remises : paiement en espèces refusé, Mobile Money accepté. */
    ESPECES_REFUSEES: 403,
    /** Pas encore assez d'achats en ligne pour payer en espèces (`details.achatsManquants`). */
    ESPECES_APRES_ACHATS: 403,
    /** Trop de livraisons non remises : le client ne peut plus commander. */
    CLIENT_BLOQUE: 403,
    /** Bon inconnu, expiré, déjà utilisé, ou commande en espèces. */
    BON_INVALIDE: 422,
  },
  reservations: {
    RESERVATION_INTROUVABLE: 404,
    DATE_PASSEE: 422,
    CRENEAU_INVALIDE: 422,
    RESERVATIONS_FERMEES: 409,
    CRENEAU_COMPLET: 409,
    CRENEAU_NON_COMMENCE: 422,
    /** Type de table inconnu du restaurant, ou non précisé alors qu'il y en a plusieurs. */
    TYPE_TABLE_INVALIDE: 422,
    /** Confirmation d'une réservation que le client n'a pas encore payée. */
    PAIEMENT_EN_ATTENTE: 409,
  },
  livraisons: {
    LIVREUR_INTROUVABLE: 404,
    COURSE_INTROUVABLE: 404,
    COLLABORATION_INTROUVABLE: 404,
    LIVREUR_DEJA_INSCRIT: 409,
    LIVREUR_NON_VALIDE: 409,
    LIVREUR_INDISPONIBLE: 409,
    LIVREUR_NON_RATTACHE: 409,
    COLLABORATION_EXISTANTE: 409,
    CODE_REMISE_INVALIDE: 422,
    TROP_D_ESSAIS_CODE: 429,
    /** Le livreur signale un problème loin de l'adresse du client (`details.distanceMetres`). */
    TROP_LOIN_DU_CLIENT: 422,
    PROBLEME_DEJA_SIGNALE: 409,
    RECLAMATION_INTROUVABLE: 404,
    RECLAMATION_EXISTANTE: 409,
    /** Course pas encore récupérée, ou terminée depuis trop longtemps. */
    RECLAMATION_IMPOSSIBLE: 409,
    AVERTISSEMENT_INTROUVABLE: 404,
    /** Avertissement déjà contesté ou plus en cours. */
    AVERTISSEMENT_FERME: 409,
    /** Trop de grands retards : le livreur a déjà eu toutes ses courses du jour. */
    LIVREUR_LIMITE: 409,
  },
  avis: {
    AVIS_INTROUVABLE: 404,
    COMMANDE_REQUISE: 403,
    COMMENTAIRE_INTROUVABLE: 404,
    NOTE_INTROUVABLE: 404,
    /** Un restaurateur ne note pas et ne commente pas son propre restaurant (il répond aux clients). */
    PROPRE_RESTAURANT: 403,
    /** Modifier ou supprimer le commentaire de quelqu'un d'autre. */
    NON_AUTEUR: 403,
    /** Le livreur ne se note qu'une fois la livraison terminée. */
    COURSE_NON_TERMINEE: 409,
  },
  rapports: {
    PERIODE_INVALIDE: 400,
    PERIODE_TROP_LONGUE: 400,
  },
  paiements: {
    PAIEMENT_INTROUVABLE: 404,
    COMMANDE_INTROUVABLE: 404,
    MODE_PAIEMENT_ESPECES: 409,
    PAIEMENT_DEJA_REUSSI: 409,
    PAIEMENT_EN_COURS: 409,
    COMMANDE_NON_PAYABLE: 409,
    RESERVATION_INTROUVABLE: 404,
    RESERVATION_NON_PAYABLE: 409,
    SIGNATURE_INVALIDE: 401,
  },
} as const;
