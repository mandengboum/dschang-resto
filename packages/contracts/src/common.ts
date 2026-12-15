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
export const TAUX_COMMISSION_MAX = 0.05;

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
  return Math.floor(montant * taux);
}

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
