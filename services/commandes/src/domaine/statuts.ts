import {
  transitionCommandePermise,
  type ModeCommande,
  type ModePaiement,
  type StatutCommande,
  type StatutPaiementCommande,
} from '@resto/contracts';
import type { CodeErreur } from '../http/erreurs.js';

export const STATUTS_COMMANDE: readonly StatutCommande[] = [
  'recue',
  'acceptee',
  'refusee',
  'en_preparation',
  'prete',
  'en_route',
  'livree',
  'servie',
  'annulee',
];

export const estStatut = (v: unknown): v is StatutCommande =>
  typeof v === 'string' && (STATUTS_COMMANDE as readonly string[]).includes(v);

/** Statuts qui exigent un motif (400 `MOTIF_REQUIS` sinon). */
export const STATUTS_AVEC_MOTIF: readonly StatutCommande[] = ['refusee', 'annulee'];

/** `client` : le client de la commande ; `gestionnaire` : restaurateur propriétaire ou admin. */
export type Acteur = 'client' | 'gestionnaire';

/** Statut de paiement d'une nouvelle commande. */
export function statutPaiementInitial(mode: ModePaiement): StatutPaiementCommande {
  return mode === 'especes' ? 'a_encaisser' : 'en_attente';
}

export interface EtatCommande {
  statut: StatutCommande;
  mode: ModeCommande;
  modePaiement: ModePaiement;
  statutPaiement: StatutPaiementCommande;
}

/**
 * Règles de changement de statut, dans l'ordre où elles sont vérifiées.
 * Renvoie le code d'erreur à lever, ou `null` si le changement est permis.
 * - Le client ne peut qu'annuler, et seulement une commande `recue`.
 * - Sinon, `transitionCommandePermise` des contrats (409 `TRANSITION_INTERDITE`).
 * - Une commande Mobile Money ne s'accepte qu'une fois payée (409 `PAIEMENT_EN_ATTENTE`).
 */
export function refusTransition(
  acteur: Acteur,
  commande: EtatCommande,
  vers: StatutCommande,
): CodeErreur | null {
  if (acteur === 'client') {
    if (vers !== 'annulee') return 'ROLE_REQUIS';
    if (commande.statut !== 'recue') return 'TRANSITION_INTERDITE';
  }
  if (!transitionCommandePermise(commande.statut, vers, commande.mode)) {
    return 'TRANSITION_INTERDITE';
  }
  if (
    vers === 'acceptee' &&
    commande.modePaiement === 'mobile_money' &&
    commande.statutPaiement !== 'reussi'
  ) {
    return 'PAIEMENT_EN_ATTENTE';
  }
  return null;
}
