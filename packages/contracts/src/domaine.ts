/** Vocabulaire métier partagé : statuts, modes et transitions autorisées. */
import type { HeureLocale, MontantXaf, Uuid } from './common.js';

export type StatutRestaurant = 'en_attente' | 'valide' | 'suspendu' | 'refuse';

/** Statut d'un compte utilisateur (suspension par un admin). */
export type StatutCompte = 'actif' | 'suspendu';

export type ModeCommande = 'sur_place' | 'emporter' | 'livraison';
export type ModePaiement = 'especes' | 'mobile_money';
export type Operateur = 'mtn' | 'orange';

export type StatutCommande =
  | 'recue'
  | 'acceptee'
  | 'refusee'
  | 'en_preparation'
  | 'prete'
  | 'en_route'
  | 'livree'
  | 'servie'
  | 'annulee'
  | 'non_remise';

/**
 * Machine à états d'une commande. Toute transition absente est refusée par le service Commandes.
 * - `servie` termine une commande sur place ou à emporter.
 * - `en_route` et `livree` n'existent que pour le mode livraison.
 * - `non_remise` : le livreur est venu, mais n'a pas reçu le code de remise (voir `TypeProbleme`).
 * - En livraison, `en_route`, `livree` et `non_remise` viennent seulement de la course, jamais d'une
 *   demande directe : aucune commande n'est « livrée » sans le code du client.
 * - Le client peut annuler tant que la commande est `recue`, ou `acceptee` mais pas commencée après un
 *   gros retard (`RETARD_ANNULATION_MINUTES`).
 */
export const TRANSITIONS_COMMANDE: Readonly<Record<StatutCommande, readonly StatutCommande[]>> = {
  recue: ['acceptee', 'refusee', 'annulee'],
  acceptee: ['en_preparation', 'annulee'],
  en_preparation: ['prete'],
  prete: ['en_route', 'servie'],
  en_route: ['livree', 'non_remise'],
  refusee: [],
  livree: [],
  servie: [],
  annulee: [],
  non_remise: [],
};

export function transitionCommandePermise(
  de: StatutCommande,
  vers: StatutCommande,
  mode: ModeCommande,
): boolean {
  if (!TRANSITIONS_COMMANDE[de].includes(vers)) return false;
  if (vers === 'en_route' || vers === 'livree' || vers === 'non_remise')
    return mode === 'livraison';
  if (vers === 'servie') return mode !== 'livraison';
  return true;
}

export type StatutReservation =
  'demandee' | 'confirmee' | 'refusee' | 'annulee' | 'honoree' | 'absent';

export const TRANSITIONS_RESERVATION: Readonly<
  Record<StatutReservation, readonly StatutReservation[]>
> = {
  demandee: ['confirmee', 'refusee', 'annulee'],
  confirmee: ['annulee', 'honoree', 'absent'],
  refusee: [],
  annulee: [],
  honoree: [],
  absent: [],
};

/**
 * Type de table proposé par un restaurant (standard, VIP, terrasse…). Le prix vaut pour une réservation,
 * quel que soit le nombre de personnes.
 */
export interface TypeTable {
  id: Uuid;
  nom: string;
  prix: MontantXaf;
  /** Places de ce type par tranche horaire. */
  places: number;
}

/** Tranche horaire réservable, fixée par le restaurant ; `fin` avant `debut` = finit le lendemain. */
export interface TrancheReservation {
  /** 1 = lundi … 7 = dimanche. */
  jours: number[];
  debut: HeureLocale;
  fin: HeureLocale;
}

/** Statut d'un paiement, dans le service Paiements. */
export type StatutPaiement = 'en_attente' | 'reussi' | 'echoue' | 'rembourse';

/**
 * Statut de paiement vu depuis une commande.
 * `a_encaisser` : commande en espèces, réglée à la remise. Une commande `mobile_money`
 * ne peut passer à `acceptee` que si son paiement est `reussi` (sinon 409 PAIEMENT_EN_ATTENTE).
 */
export type StatutPaiementCommande = StatutPaiement | 'a_encaisser';

// ---- Sprint 2 : livraisons, avis ----

export type TypeLivreur = 'restaurant' | 'independant';
/** Statut d'un compte livreur indépendant, validé par l'admin (pièce d'identité). */
export type StatutLivreur = 'en_attente' | 'valide' | 'suspendu' | 'refuse';

export type StatutCollaboration = 'demandee' | 'acceptee' | 'refusee' | 'terminee';
export const TRANSITIONS_COLLABORATION: Readonly<
  Record<StatutCollaboration, readonly StatutCollaboration[]>
> = {
  demandee: ['acceptee', 'refusee'],
  acceptee: ['terminee'],
  refusee: [],
  terminee: [],
};

/**
 * Course de livraison, une par commande en mode livraison.
 * `a_attribuer` → le restaurateur choisit un livreur → `proposee` → le livreur accepte ou refuse.
 * Refus : retour à `a_attribuer`. `livree` exige le code de remise donné par le client.
 */
export type StatutCourse =
  'a_attribuer' | 'proposee' | 'acceptee' | 'recuperee' | 'livree' | 'annulee' | 'non_remise';

export const TRANSITIONS_COURSE: Readonly<Record<StatutCourse, readonly StatutCourse[]>> = {
  a_attribuer: ['proposee', 'annulee'],
  proposee: ['acceptee', 'a_attribuer', 'annulee'],
  acceptee: ['recuperee', 'a_attribuer', 'annulee'],
  recuperee: ['livree', 'non_remise'],
  livree: [],
  annulee: [],
  non_remise: [],
};

/**
 * Problème signalé par le livreur à l'adresse du client, avec photo et position.
 * - `client_absent`, `code_refuse` : le client a `DELAI_PROBLEME_MINUTES` pour donner son code, puis la
 *   course se clôt seule en `non_remise`.
 * - `repas_pris` : le client a gardé le repas sans donner le code ; la course se clôt tout de suite.
 */
export type TypeProbleme = 'client_absent' | 'code_refuse' | 'repas_pris';
export const DELAI_PROBLEME_MINUTES = 10;
/** Distance maximale entre le livreur et l'adresse du client pour signaler un problème. */
export const DISTANCE_PROBLEME_METRES = 200;

/** Commandes `non_remise` d'un client à partir desquelles il ne paie plus en espèces, puis ne commande plus. */
export const SIGNALEMENTS_SANS_ESPECES = 2;
export const SIGNALEMENTS_BLOCAGE = 3;

/**
 * Un client paie en espèces une fois, après ce nombre d'achats payés en ligne et reçus ; puis il lui en faut
 * autant pour la fois suivante. La plateforme ne touche rien sur les espèces : elle gagne sur ces achats.
 */
export const ACHATS_EN_LIGNE_AVANT_ESPECES = 2;

/** Après la fin d'une course, le client a ce délai pour réclamer ; un gain `non_remise` attend sa fin. */
export const JOURS_RECLAMATION = 7;

/**
 * Où en est la part du gain que la plateforme envoie au livreur :
 * - `aucun` : rien à envoyer (le livreur a gardé son gain sur les espèces) ;
 * - `retenu` : attend la fin du délai de réclamation, ou la décision de l'admin ;
 * - `en_cours` : demandé à Paiements ; `bloque` : le numéro Mobile Money manque ou est refusé ;
 * - `verse` : reçu par le livreur ; `annule` : gain retiré par l'admin avant l'envoi.
 */
export type StatutVersement = 'aucun' | 'retenu' | 'en_cours' | 'bloque' | 'verse' | 'annule';

/** Problème signalé par le client sur sa livraison, traité par l'admin. */
export type MotifReclamation =
  'non_recue' | 'incomplete' | 'mauvais_etat' | 'signalement_injuste' | 'autre';
export type StatutReclamation = 'ouverte' | 'acceptee' | 'refusee';

export type StatutAvis = 'publie' | 'masque';

/**
 * Retards de livraison : valeurs par défaut, modifiables sans toucher au code (`docs/configuration.md`).
 * Le montant du bon et de la prime est en FCFA.
 */
export const REGLES_RETARD = {
  /** Retard, après l'heure promise, à partir duquel le client reçoit un bon. */
  minutes: 30,
  bonMontant: 200,
  bonValiditeJours: 90,
  /** Une prime après ce nombre de livraisons où le livreur n'est pas en faute. */
  primeLivraisons: 20,
  primeMontant: 500,
  /** Un avertissement compte pendant ce délai. */
  avertissementJours: 30,
  /** À partir de ce nombre d'avertissements, au plus `coursesParJour` courses par jour. */
  avertissementsLimite: 2,
  coursesParJour: 3,
  /** À partir de ce nombre d'avertissements, le livreur est suspendu ; l'admin le réactive. */
  avertissementsSuspension: 3,
} as const;

/** Une commande payée avec un bon coûte au moins ce montant : l'agrégateur refuse un paiement nul. */
export const TOTAL_MINIMUM_AVEC_BON = 100;

export type StatutBon = 'disponible' | 'utilise' | 'expire';

/** À qui revient un retard d'au moins `REGLES_RETARD.minutes`. */
export type ResponsableRetard = 'restaurant' | 'livreur';

/**
 * `actif` : compte ; `conteste` : le livreur a donné une raison, l'admin n'a pas encore répondu, il ne compte
 * pas ; `annule` : raison acceptée ; `solde` : a déjà mené à une suspension, ne compte plus.
 */
export type StatutAvertissement = 'actif' | 'conteste' | 'annule' | 'solde';
export type MotifExcuse = 'pluie' | 'panne' | 'accident' | 'client' | 'autre';

/** Entier positif lu dans l'environnement ; la valeur par défaut si la clé manque ou est invalide. */
export function reglage(brut: string | undefined, defaut: number): number {
  const n = Number(brut?.trim() || Number.NaN);
  return Number.isInteger(n) && n >= 0 ? n : defaut;
}

/** Ce que commente un client : un plat commandé, ou la livraison. */
export type CibleCommentaire = 'plat' | 'livraison';
export const CIBLES_COMMENTAIRE: readonly CibleCommentaire[] = ['plat', 'livraison'];

/** Contenus publiés par les utilisateurs, qu'on peut signaler et qu'un admin peut retirer. */
export type TypeContenuAvis = 'avis' | 'commentaire' | 'note_livreur';
export const TYPES_CONTENU_AVIS: readonly TypeContenuAvis[] = [
  'avis',
  'commentaire',
  'note_livreur',
];

export type MotifSignalement =
  'insulte' | 'mensonge' | 'publicite' | 'donnee_personnelle' | 'autre';
export const MOTIFS_SIGNALEMENT: readonly MotifSignalement[] = [
  'insulte',
  'mensonge',
  'publicite',
  'donnee_personnelle',
  'autre',
];
