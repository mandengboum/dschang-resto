import {
  CODES_ERREUR_COMMUNS,
  CODES_ERREUR_METIER,
  type ErreurApi,
  type TexteBilingue,
} from '@resto/contracts';

const CODES = {
  ...CODES_ERREUR_COMMUNS,
  ...CODES_ERREUR_METIER.avis,
  ...CODES_ERREUR_METIER.rapports,
  RESTAURANT_INTROUVABLE: CODES_ERREUR_METIER.restaurants.RESTAURANT_INTROUVABLE,
  ROUTE_INCONNUE: 404,
  ERREUR_INTERNE: 500,
} as const;

export type CodeErreur = keyof typeof CODES;

const MESSAGES: Partial<Record<CodeErreur, TexteBilingue>> = {
  VALIDATION: { fr: 'Données invalides.', en: 'Invalid data.' },
  MOTIF_REQUIS: {
    fr: 'Un motif est requis pour masquer un avis.',
    en: 'A reason is required to hide a review.',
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
  SERVICE_INDISPONIBLE: {
    fr: 'Service momentanément indisponible, réessayez.',
    en: 'Service temporarily unavailable, please retry.',
  },
  AVIS_INTROUVABLE: { fr: 'Avis introuvable.', en: 'Review not found.' },
  COMMANDE_REQUISE: {
    fr: 'Vous pourrez noter ce restaurant après une commande livrée ou servie.',
    en: 'You can rate this restaurant after a delivered or served order.',
  },
  PERIODE_INVALIDE: {
    fr: 'Période invalide : la date de fin doit suivre la date de début.',
    en: 'Invalid period: the end date must not be before the start date.',
  },
  PERIODE_TROP_LONGUE: {
    fr: 'La période ne peut pas dépasser 366 jours.',
    en: 'The period cannot exceed 366 days.',
  },
  RESTAURANT_INTROUVABLE: { fr: 'Restaurant introuvable.', en: 'Restaurant not found.' },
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

export type Langue = 'fr' | 'en';

export const langueDe = (acceptLanguage: string | undefined): Langue =>
  /^\s*en\b/i.test(acceptLanguage ?? '') ? 'en' : 'fr';

export function corpsErreur(
  code: CodeErreur,
  acceptLanguage: string | undefined,
  details?: Record<string, unknown>,
): ErreurApi {
  const message = MESSAGES[code]?.[langueDe(acceptLanguage)] ?? code;
  return details ? { code, message, details } : { code, message };
}

export function statutDe(code: CodeErreur): number {
  return CODES[code];
}
