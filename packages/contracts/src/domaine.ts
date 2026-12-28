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
  | 'annulee';

/**
 * Machine à états d'une commande. Toute transition absente est refusée par le service Commandes.
 * - `servie` termine une commande sur place ou à emporter.
 * - `en_route` et `livree` n'existent que pour le mode livraison.
 * - Le client peut annuler tant que la commande est `recue`.
 */
export const TRANSITIONS_COMMANDE: Readonly<Record<StatutCommande, readonly StatutCommande[]>> = {
  recue: ['acceptee', 'refusee', 'annulee'],
  acceptee: ['en_preparation', 'annulee'],
  en_preparation: ['prete'],
  prete: ['en_route', 'servie'],
  en_route: ['livree'],
  refusee: [],
  livree: [],
  servie: [],
  annulee: [],
};

export function transitionCommandePermise(
  de: StatutCommande,
  vers: StatutCommande,
  mode: ModeCommande,
): boolean {
  if (!TRANSITIONS_COMMANDE[de].includes(vers)) return false;
  if (vers === 'en_route' || vers === 'livree') return mode === 'livraison';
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
  'a_attribuer' | 'proposee' | 'acceptee' | 'recuperee' | 'livree' | 'annulee';

export const TRANSITIONS_COURSE: Readonly<Record<StatutCourse, readonly StatutCourse[]>> = {
  a_attribuer: ['proposee', 'annulee'],
  proposee: ['acceptee', 'a_attribuer', 'annulee'],
  acceptee: ['recuperee', 'a_attribuer', 'annulee'],
  recuperee: ['livree'],
  livree: [],
  annulee: [],
};

export type StatutAvis = 'publie' | 'masque';
