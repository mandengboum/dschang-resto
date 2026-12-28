import {
  CODES_ERREUR_COMMUNS,
  CODES_ERREUR_METIER,
  type ErreurApi,
  type TexteBilingue,
} from '@resto/contracts';

const CODES = {
  ...CODES_ERREUR_COMMUNS,
  ...CODES_ERREUR_METIER.reservations,
  RESTAURANT_INTROUVABLE: CODES_ERREUR_METIER.restaurants.RESTAURANT_INTROUVABLE,
  ROUTE_INCONNUE: 404,
  ERREUR_INTERNE: 500,
} as const;

export type CodeErreur = keyof typeof CODES;

const MESSAGES: Partial<Record<CodeErreur, TexteBilingue>> = {
  VALIDATION: { fr: 'Données invalides.', en: 'Invalid data.' },
  IDEMPOTENCY_KEY_REQUISE: {
    fr: "L'en-tête Idempotency-Key est obligatoire.",
    en: 'The Idempotency-Key header is required.',
  },
  IDEMPOTENCE_CONFLIT: {
    fr: 'Cette clé d’idempotence a déjà servi pour une autre demande, ou la demande est en cours.',
    en: 'This idempotency key was already used for another request, or the request is in progress.',
  },
  NON_AUTHENTIFIE: { fr: 'Authentification requise.', en: 'Authentication required.' },
  ROLE_REQUIS: {
    fr: 'Votre rôle ne permet pas cette action.',
    en: 'Your role does not allow this action.',
  },
  NON_PROPRIETAIRE: {
    fr: 'Vous ne gérez pas ce restaurant.',
    en: 'You do not manage this restaurant.',
  },
  TRANSITION_INTERDITE: {
    fr: 'Ce changement de statut n’est pas permis.',
    en: 'This status change is not allowed.',
  },
  SERVICE_INDISPONIBLE: {
    fr: 'Service momentanément indisponible, réessayez.',
    en: 'Service temporarily unavailable, please retry.',
  },
  RESERVATION_INTROUVABLE: { fr: 'Réservation introuvable.', en: 'Reservation not found.' },
  RESTAURANT_INTROUVABLE: { fr: 'Restaurant introuvable.', en: 'Restaurant not found.' },
  DATE_PASSEE: {
    fr: 'Ce créneau est déjà passé.',
    en: 'This time slot is in the past.',
  },
  CRENEAU_INVALIDE: {
    fr: 'Ce créneau n’existe pas pour ce restaurant.',
    en: 'This time slot does not exist for this restaurant.',
  },
  RESERVATIONS_FERMEES: {
    fr: 'Ce restaurant ne prend pas de réservations.',
    en: 'This restaurant does not take reservations.',
  },
  CRENEAU_COMPLET: {
    fr: 'Plus assez de places sur ce créneau.',
    en: 'Not enough seats left in this time slot.',
  },
  CRENEAU_NON_COMMENCE: {
    fr: 'Le créneau n’a pas encore commencé.',
    en: 'The time slot has not started yet.',
  },
  TYPE_TABLE_INVALIDE: {
    fr: 'Choisissez un type de table de ce restaurant.',
    en: 'Choose one of this restaurant’s table types.',
  },
  PAIEMENT_EN_ATTENTE: {
    fr: 'Le client n’a pas encore payé cette réservation.',
    en: 'The customer has not paid for this booking yet.',
  },
  ROUTE_INCONNUE: { fr: 'Route inconnue.', en: 'Unknown route.' },
  ERREUR_INTERNE: { fr: 'Erreur interne.', en: 'Internal error.' },
};

/** Erreur à renvoyer telle quelle au client, au format `{ code, message, details? }`. */
export class ErreurMetier extends Error {
  constructor(
    readonly code: CodeErreur,
    readonly details?: Record<string, unknown>,
  ) {
    super(code);
  }

  get statut(): number {
    return CODES[this.code];
  }
}

export function corpsErreur(
  code: CodeErreur,
  acceptLanguage: string | undefined,
  details?: Record<string, unknown>,
): ErreurApi {
  const langue = /^\s*en\b/i.test(acceptLanguage ?? '') ? 'en' : 'fr';
  const message = MESSAGES[code]?.[langue] ?? code;
  return details ? { code, message, details } : { code, message };
}

export function statutDe(code: CodeErreur): number {
  return CODES[code];
}
