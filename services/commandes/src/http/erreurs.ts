import {
  CODES_ERREUR_COMMUNS,
  CODES_ERREUR_METIER,
  type ErreurApi,
  type TexteBilingue,
} from '@resto/contracts';

const CODES = {
  ...CODES_ERREUR_COMMUNS,
  ...CODES_ERREUR_METIER.commandes,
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
  MOTIF_REQUIS: {
    fr: 'Un motif est requis pour refuser ou annuler une commande.',
    en: 'A reason is required to refuse or cancel an order.',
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
  ESPECES_REFUSEES: {
    fr: 'Vous ne pouvez plus payer en espèces : plusieurs livraisons n’ont pas pu vous être remises. Payez par Mobile Money.',
    en: 'You can no longer pay in cash: several deliveries could not be handed to you. Please pay with Mobile Money.',
  },
  ESPECES_APRES_ACHATS: {
    fr: 'Pas encore assez d’achats en ligne pour payer en espèces. Payez par Mobile Money.',
    en: 'Not enough online purchases yet to pay in cash. Please pay with Mobile Money.',
  },
  BON_INVALIDE: {
    fr: 'Ce bon ne peut pas être utilisé. Il sert une seule fois, avant sa date de fin, pour un paiement Mobile Money.',
    en: 'This voucher cannot be used. It works once, before its end date, for a Mobile Money payment.',
  },
  CLIENT_BLOQUE: {
    fr: 'Vous ne pouvez plus commander : trop de livraisons n’ont pas pu vous être remises. Vous pouvez contester depuis vos commandes.',
    en: 'You can no longer order: too many deliveries could not be handed to you. You can dispute this from your orders.',
  },
  COMMANDE_INTROUVABLE: { fr: 'Commande introuvable.', en: 'Order not found.' },
  RESTAURANT_INTROUVABLE: { fr: 'Restaurant introuvable.', en: 'Restaurant not found.' },
  PLAT_INDISPONIBLE: {
    fr: 'Un ou plusieurs plats ne sont plus disponibles.',
    en: 'One or more dishes are no longer available.',
  },
  MODE_NON_PROPOSE: {
    fr: 'Ce restaurant ne propose pas ce mode de commande.',
    en: 'This restaurant does not offer this order type.',
  },
  RESTAURANT_FERME: {
    fr: 'Ce restaurant ne prend pas de commandes pour le moment.',
    en: 'This restaurant is not taking orders right now.',
  },
  HORS_ZONE_LIVRAISON: {
    fr: 'Ce restaurant ne livre pas dans ce quartier.',
    en: 'This restaurant does not deliver to this neighbourhood.',
  },
  MODE_NON_LIVRAISON: {
    fr: 'Cette commande n’est pas une livraison.',
    en: 'This order is not a delivery.',
  },
  PAIEMENT_EN_ATTENTE: {
    fr: 'Le paiement Mobile Money n’est pas encore confirmé.',
    en: 'The Mobile Money payment is not confirmed yet.',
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
