/** Vocabulaire métier partagé : statuts, modes et transitions autorisées. */

export type StatutRestaurant = 'en_attente' | 'valide' | 'suspendu' | 'refuse';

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

/** Statut d'un paiement, dans le service Paiements. */
export type StatutPaiement = 'en_attente' | 'reussi' | 'echoue' | 'rembourse';

/**
 * Statut de paiement vu depuis une commande.
 * `a_encaisser` : commande en espèces, réglée à la remise. Une commande `mobile_money`
 * ne peut passer à `acceptee` que si son paiement est `reussi` (sinon 409 PAIEMENT_EN_ATTENTE).
 */
export type StatutPaiementCommande = StatutPaiement | 'a_encaisser';
