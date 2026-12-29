// Réglages du service Comptes, lus une fois dans l'environnement (voir .env.example).

export const DUREES = {
  /** Jeton d'accès : 15 min (contrat). */
  ACCES_S: 15 * 60,
  /** Jeton de rafraîchissement : 30 jours, usage unique. */
  RAFRAICHISSEMENT_S: 30 * 24 * 3600,
  /** Code SMS : 5 min. */
  CODE_S: 5 * 60,
  /** Code envoyé par e-mail : 10 min (l'e-mail peut mettre un peu plus de temps à arriver). */
  CODE_EMAIL_S: 10 * 60,
  /** Fenêtre de la limite d'envoi des codes : 15 min. */
  FENETRE_ENVOIS_S: 15 * 60,
} as const;

export const LIMITES = {
  ENVOIS_PAR_FENETRE: 3,
  ESSAIS_PAR_CODE: 5,
  LONGUEUR_MOT_DE_PASSE: 8,
  LONGUEUR_MOT_DE_PASSE_ADMIN: 12,
} as const;

export const JWT = {
  EMETTEUR: 'dschang-resto/comptes',
  AUDIENCE: 'dschang-resto',
} as const;

/** Les PEM peuvent arriver sur une ligne avec des `\n` littéraux (fichiers .env). */
export function pemDepuisEnv(valeur: string | undefined): string | undefined {
  return valeur ? valeur.replace(/\\n/g, '\n') : undefined;
}
