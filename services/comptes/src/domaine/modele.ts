import type { Evenement, Langue, Role, StatutCompte } from '@resto/contracts';

export interface Utilisateur {
  id: string;
  nom: string;
  telephone?: string;
  email?: string;
  roles: Role[];
  langue: Langue;
  /** Photo de profil (URL https ou image servie par la plateforme `/api/v1/images/…`). */
  photoUrl?: string;
  /** Quartier de Dschang habituel (code de la liste des quartiers), pour préremplir les livraisons. */
  quartier?: string;
  /** Adresse ou point de repère habituel (« face pharmacie du Marché A »). */
  adresse?: string;
}

/** Champs du profil modifiables par l'utilisateur ; `null` efface un champ facultatif. */
export interface ChampsProfil {
  nom?: string;
  langue?: Langue;
  telephone?: string | null;
  photoUrl?: string | null;
  quartier?: string | null;
  adresse?: string | null;
}

export interface UtilisateurAvecSecret extends Utilisateur {
  hashMotDePasse?: string;
}

export interface NouvelUtilisateur extends Utilisateur {
  hashMotDePasse?: string;
  /** Identifiant Google (`sub` du jeton) d'un compte créé ou lié par « Continuer avec Google ». */
  googleSub?: string;
}

/** Vue admin d'un compte (`UtilisateurAdmin` du contrat). */
export interface UtilisateurAdmin extends Utilisateur {
  statut: StatutCompte;
  creeLe: string;
}

export interface FiltresComptes {
  role?: Role;
  statut?: StatutCompte;
  /** Recherche dans le nom, le téléphone ou l'e-mail (insensible à la casse). */
  q?: string;
}

/** Données utilisateur, seul `comptes` y accède (règle 1). */
export interface DepotUtilisateurs {
  parId(id: string): Promise<Utilisateur | null>;
  parTelephone(telephone: string): Promise<Utilisateur | null>;
  parEmail(email: string): Promise<UtilisateurAvecSecret | null>;
  parGoogle(sub: string): Promise<Utilisateur | null>;
  /** Lie un identifiant Google à un compte existant (même e-mail vérifié par Google). */
  lierGoogle(id: string, sub: string): Promise<void>;
  /**
   * Crée l'utilisateur et écrit l'événement dans l'outbox, dans la même transaction (règle 6).
   * Lève `ErreurMetier` EMAIL_DEJA_UTILISE / TELEPHONE_DEJA_UTILISE en cas de doublon.
   */
  creer(u: NouvelUtilisateur, evenement: Evenement<'comptes.utilisateur.cree'>): Promise<void>;
  /** Lève `ErreurMetier` TELEPHONE_DEJA_UTILISE si le numéro appartient à un autre compte. */
  modifier(id: string, champs: ChampsProfil): Promise<Utilisateur | null>;
  /**
   * Ajoute un rôle et écrit `comptes.utilisateur.roles_modifies` dans l'outbox, dans la même transaction.
   * Renvoie les rôles après ajout, ou `null` si l'utilisateur est inconnu ou avait déjà ce rôle (rien n'est publié).
   */
  ajouterRole(
    id: string,
    role: Role,
    evenement: (roles: Role[]) => Evenement<'comptes.utilisateur.roles_modifies'>,
  ): Promise<Role[] | null>;
  /**
   * Remplace les rôles (admin) et écrit `comptes.utilisateur.roles_modifies` dans l'outbox si
   * l'ensemble change, dans la même transaction. `null` si l'utilisateur est inconnu.
   */
  definirRoles(
    id: string,
    roles: Role[],
    evenement: (roles: Role[]) => Evenement<'comptes.utilisateur.roles_modifies'>,
  ): Promise<UtilisateurAdmin | null>;
  /** Statut du compte, ou `null` si l'utilisateur est inconnu. */
  statut(id: string): Promise<StatutCompte | null>;
  /** Comptes, plus récents d'abord. */
  lister(
    filtres: FiltresComptes,
    page: number,
    taillePage: number,
  ): Promise<{ elements: UtilisateurAdmin[]; total: number }>;
  /** Change le statut ; `null` si l'utilisateur est inconnu. */
  changerStatut(id: string, statut: StatutCompte, motif?: string): Promise<UtilisateurAdmin | null>;
}
export const DEPOT_UTILISATEURS = Symbol('DEPOT_UTILISATEURS');

export interface JetonRafraichissement {
  id: string;
  utilisateurId: string;
  familleId: string;
  expireLe: Date;
  utiliseLe?: Date;
  revoqueLe?: Date;
}

/** Jetons de rafraîchissement, stockés hachés. */
export interface DepotJetons {
  enregistrer(j: JetonRafraichissement & { hash: string }): Promise<void>;
  parHash(hash: string): Promise<JetonRafraichissement | null>;
  /** Marque le jeton consommé ; `false` s'il l'était déjà (course entre deux rafraîchissements). */
  consommer(id: string, le: Date): Promise<boolean>;
  revoquerFamille(familleId: string, le: Date): Promise<void>;
  /** Révoque tous les jetons d'un utilisateur (suspension du compte). */
  revoquerUtilisateur(utilisateurId: string, le: Date): Promise<void>;
}
export const DEPOT_JETONS = Symbol('DEPOT_JETONS');

export type ResultatEssai = 'absent' | 'bloque' | 'invalide' | 'ok';

/** Codes SMS en attente (Redis), indexés par numéro. */
export interface StockageCodes {
  /** Compte un envoi dans une fenêtre ouverte au premier envoi ; renvoie le total, cet envoi compris. */
  compterEnvoi(telephone: string, fenetreS: number): Promise<number>;
  /** Remplace le code en attente (et remet les essais à zéro). */
  enregistrer(telephone: string, hash: string, dureeS: number): Promise<void>;
  /**
   * Compare un hash au code en attente, de façon atomique :
   * `absent` (aucun code ou expiré), `bloque` (essais épuisés),
   * `invalide` (compte un essai), `ok` (le code reste en place).
   */
  essayer(telephone: string, hash: string, maxEssais: number): Promise<ResultatEssai>;
  supprimer(telephone: string): Promise<void>;
}
export const STOCKAGE_CODES = Symbol('STOCKAGE_CODES');

/** Envoi des SMS : console (développement) ou Twilio (voir infra/sms.ts). */
export interface EnvoyeurSms {
  envoyer(telephone: string, texte: string): Promise<void>;
}
export const ENVOYEUR_SMS = Symbol('ENVOYEUR_SMS');

/** Envoi des e-mails (codes de connexion) : console (développement), Brevo ou Resend (voir infra/email.ts). */
export interface EnvoyeurEmail {
  envoyer(message: { a: string; sujet: string; texte: string; html?: string }): Promise<void>;
}
export const ENVOYEUR_EMAIL = Symbol('ENVOYEUR_EMAIL');

/** Contenu utile d'un jeton d'identité Google vérifié. */
export interface IdentiteGoogle {
  sub: string;
  email: string;
  nom?: string;
  photoUrl?: string;
}

/** Vérifie un jeton d'identité Google (signature, émetteur, audience, expiration, e-mail vérifié). */
export interface VerificateurGoogle {
  /** `true` si au moins un identifiant client Google est configuré (GOOGLE_CLIENT_IDS). */
  readonly configure: boolean;
  verifier(idToken: string): Promise<IdentiteGoogle>;
}
export const VERIFICATEUR_GOOGLE = Symbol('VERIFICATEUR_GOOGLE');
