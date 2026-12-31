import {
  CODES_ERREUR_COMMUNS,
  CODES_ERREUR_METIER,
  type ErreurApi,
  type TexteBilingue,
} from '@resto/contracts';

const CODES = {
  ...CODES_ERREUR_COMMUNS,
  ...CODES_ERREUR_METIER.livraisons,
  RESTAURANT_INTROUVABLE: CODES_ERREUR_METIER.restaurants.RESTAURANT_INTROUVABLE,
  ROUTE_INCONNUE: 404,
  ERREUR_INTERNE: 500,
} as const;

export type CodeErreur = keyof typeof CODES;

const MESSAGES: Partial<Record<CodeErreur, TexteBilingue>> = {
  VALIDATION: { fr: 'Données invalides.', en: 'Invalid data.' },
  MOTIF_REQUIS: {
    fr: 'Un motif est requis pour refuser ou suspendre un livreur.',
    en: 'A reason is required to refuse or suspend a courier.',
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
  RESTAURANT_INTROUVABLE: { fr: 'Restaurant introuvable.', en: 'Restaurant not found.' },
  LIVREUR_INTROUVABLE: { fr: 'Livreur introuvable.', en: 'Courier not found.' },
  COURSE_INTROUVABLE: { fr: 'Course introuvable.', en: 'Delivery not found.' },
  COLLABORATION_INTROUVABLE: { fr: 'Collaboration introuvable.', en: 'Partnership not found.' },
  LIVREUR_DEJA_INSCRIT: {
    fr: 'Ce compte est déjà inscrit comme livreur.',
    en: 'This account is already registered as a courier.',
  },
  LIVREUR_NON_VALIDE: {
    fr: 'Ce livreur n’est pas validé.',
    en: 'This courier is not approved.',
  },
  LIVREUR_INDISPONIBLE: {
    fr: 'Ce livreur n’est pas disponible.',
    en: 'This courier is not available.',
  },
  LIVREUR_NON_RATTACHE: {
    fr: 'Ce livreur ne livre pas pour ce restaurant.',
    en: 'This courier does not deliver for this restaurant.',
  },
  COLLABORATION_EXISTANTE: {
    fr: 'Une demande ou une collaboration existe déjà avec ce restaurant.',
    en: 'A request or partnership already exists with this restaurant.',
  },
  CODE_REMISE_INVALIDE: {
    fr: 'Code de remise incorrect.',
    en: 'Incorrect delivery code.',
  },
  TROP_D_ESSAIS_CODE: {
    fr: 'Trop d’essais : demandez au restaurant de réinitialiser le code.',
    en: 'Too many attempts: ask the restaurant to reset the code.',
  },
  TROP_LOIN_DU_CLIENT: {
    fr: 'Vous êtes trop loin de l’adresse du client pour signaler un problème.',
    en: 'You are too far from the customer’s address to report a problem.',
  },
  PROBLEME_DEJA_SIGNALE: {
    fr: 'Le problème est déjà signalé : attendez la fin du délai.',
    en: 'The problem is already reported: wait for the countdown to end.',
  },
  RECLAMATION_INTROUVABLE: { fr: 'Réclamation introuvable.', en: 'Complaint not found.' },
  RECLAMATION_EXISTANTE: {
    fr: 'Vous avez déjà signalé un problème sur cette commande.',
    en: 'You have already reported a problem with this order.',
  },
  RECLAMATION_IMPOSSIBLE: {
    fr: 'Vous ne pouvez pas signaler de problème sur cette commande.',
    en: 'You cannot report a problem with this order.',
  },
  AVERTISSEMENT_INTROUVABLE: { fr: 'Avertissement introuvable.', en: 'Warning not found.' },
  AVERTISSEMENT_FERME: {
    fr: 'Cet avertissement a déjà été traité.',
    en: 'This warning has already been handled.',
  },
  LIVREUR_LIMITE: {
    fr: 'Ce livreur a déjà eu toutes ses courses du jour, à cause de retards répétés. Choisissez-en un autre.',
    en: 'This courier has reached today’s delivery limit because of repeated delays. Please choose another one.',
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
