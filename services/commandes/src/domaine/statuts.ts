import {
  transitionCommandePermise,
  type StatutCourse,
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

/**
 * `client` : le client de la commande ; `gestionnaire` : restaurateur propriétaire ou admin ;
 * `livreur` : le livreur qui tient la course de la commande (sprint 2).
 */
export type Acteur = 'client' | 'gestionnaire' | 'livreur';

/** Statuts de course où un livreur tient la commande : le restaurateur ne la fait plus avancer lui-même. */
export const COURSE_ATTRIBUEE: readonly StatutCourse[] = [
  'proposee',
  'acceptee',
  'recuperee',
  'livree',
];

/** Transitions de livraison, faites par le livreur de la course ou, sans course attribuée, par le restaurateur. */
export const STATUTS_LIVRAISON: readonly StatutCommande[] = ['en_route', 'livree'];

/** Statut de paiement d'une nouvelle commande. */
export function statutPaiementInitial(mode: ModePaiement): StatutPaiementCommande {
  return mode === 'especes' ? 'a_encaisser' : 'en_attente';
}

export interface EtatCommande {
  statut: StatutCommande;
  mode: ModeCommande;
  modePaiement: ModePaiement;
  statutPaiement: StatutPaiementCommande;
  course?: { livreurId?: string; statut: StatutCourse };
}

export interface Refus {
  code: CodeErreur;
  /** Précision pour `details.raison`. */
  raison?: 'course_attribuee' | 'pas_le_livreur_de_la_course';
}

/**
 * Règles de changement de statut, dans l'ordre où elles sont vérifiées.
 * Renvoie le refus à lever, ou `null` si le changement est permis.
 * - Le client ne peut qu'annuler, et seulement une commande `recue`.
 * - Le livreur ne fait que `en_route` et `livree`, et seulement s'il tient la course.
 * - Le restaurateur ne fait `en_route`/`livree` que pour une commande sans course attribuée
 *   (livreur hors application) ; sinon c'est la course qui les déclenche.
 * - Sinon, `transitionCommandePermise` des contrats (409 `TRANSITION_INTERDITE`).
 * - Une commande Mobile Money ne s'accepte qu'une fois payée (409 `PAIEMENT_EN_ATTENTE`).
 */
export function refusTransition(
  acteur: Acteur,
  commande: EtatCommande,
  vers: StatutCommande,
  utilisateurId?: string,
): Refus | null {
  if (acteur === 'client') {
    if (vers !== 'annulee') return { code: 'ROLE_REQUIS' };
    if (commande.statut !== 'recue') return { code: 'TRANSITION_INTERDITE' };
  }
  if (acteur === 'livreur') {
    if (!STATUTS_LIVRAISON.includes(vers)) return { code: 'ROLE_REQUIS' };
    const course = commande.course;
    if (
      !course?.livreurId ||
      !COURSE_ATTRIBUEE.includes(course.statut) ||
      course.livreurId.toLowerCase() !== utilisateurId?.toLowerCase()
    ) {
      return { code: 'TRANSITION_INTERDITE', raison: 'pas_le_livreur_de_la_course' };
    }
  }
  if (
    acteur === 'gestionnaire' &&
    STATUTS_LIVRAISON.includes(vers) &&
    commande.course?.livreurId &&
    COURSE_ATTRIBUEE.includes(commande.course.statut)
  ) {
    return { code: 'TRANSITION_INTERDITE', raison: 'course_attribuee' };
  }
  if (!transitionCommandePermise(commande.statut, vers, commande.mode)) {
    return { code: 'TRANSITION_INTERDITE' };
  }
  if (
    vers === 'acceptee' &&
    commande.modePaiement === 'mobile_money' &&
    commande.statutPaiement !== 'reussi'
  ) {
    return { code: 'PAIEMENT_EN_ATTENTE' };
  }
  return null;
}
