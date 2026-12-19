/** Contenu d'un push : titre et texte affichés, données pour ouvrir le bon écran. */
export interface MessagePush {
  titre: string;
  texte: string;
  donnees: Record<string, string>;
}

/**
 * `ok` : accepté par le fournisseur ; `jeton_invalide` : jeton refusé définitivement (FCM `UNREGISTERED`),
 * à supprimer ; `echec` : erreur passagère, le message reste dans la boîte.
 */
export type ResultatPush = 'ok' | 'jeton_invalide' | 'echec';

export interface EnvoyeurPush {
  envoyer(jeton: string, message: MessagePush): Promise<ResultatPush>;
}

export const ENVOYEUR_PUSH = Symbol('ENVOYEUR_PUSH');
