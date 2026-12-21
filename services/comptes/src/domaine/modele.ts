import type { Evenement, Langue, Role, StatutCompte } from '@resto/contracts';

export interface Utilisateur {
  id: string;
  nom: string;
  telephone?: string;
  email?: string;
  roles: Role[];
  langue: Langue;
}

export interface UtilisateurAvecSecret extends Utilisateur {
  hashMotDePasse?: string;
}

export interface NouvelUtilisateur extends Utilisateur {
  hashMotDePasse?: string;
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
  /**
   * Crée l'utilisateur et écrit l'événement dans l'outbox, dans la même transaction (règle 6).
   * Lève `ErreurMetier` EMAIL_DEJA_UTILISE / TELEPHONE_DEJA_UTILISE en cas de doublon.
   */
  creer(u: NouvelUtilisateur, evenement: Evenement<'comptes.utilisateur.cree'>): Promise<void>;
  modifier(id: string, champs: { nom?: string; langue?: Langue }): Promise<Utilisateur | null>;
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
