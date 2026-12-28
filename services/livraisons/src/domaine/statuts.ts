import {
  TRANSITIONS_COLLABORATION,
  TRANSITIONS_COURSE,
  type StatutCollaboration,
  type StatutCourse,
  type StatutLivreur,
} from '@resto/contracts';

export const STATUTS_COURSE: readonly StatutCourse[] = [
  'a_attribuer',
  'proposee',
  'acceptee',
  'recuperee',
  'livree',
  'annulee',
  'non_remise',
];
export const STATUTS_COLLABORATION: readonly StatutCollaboration[] = [
  'demandee',
  'acceptee',
  'refusee',
  'terminee',
];
export const STATUTS_LIVREUR: readonly StatutLivreur[] = [
  'en_attente',
  'valide',
  'suspendu',
  'refuse',
];

/** Courses encore en cours (une course `annulee`, `livree` ou `non_remise` est terminée). */
export const COURSES_EN_COURS: readonly StatutCourse[] = [
  'a_attribuer',
  'proposee',
  'acceptee',
  'recuperee',
];

export const coursePermise = (de: StatutCourse, vers: StatutCourse) =>
  TRANSITIONS_COURSE[de].includes(vers);

/**
 * Qui peut demander quel statut de course par `POST /courses/{id}/statut` :
 * - le livreur de la course : `acceptee` (proposee), `a_attribuer` (refus ou abandon avant récupération),
 *   `recuperee`, `livree` ;
 * - le restaurateur propriétaire ou l'admin : `a_attribuer` (retirer la proposition ou l'attribution).
 * `non_remise` passe par `/probleme` ; `proposee` passe par `/attribution` ; `annulee` vient seulement de l'annulation de la commande.
 */
export type ActeurCourse = 'livreur' | 'gestionnaire';
export function statutsPermisPour(acteur: ActeurCourse): readonly StatutCourse[] {
  return acteur === 'livreur'
    ? ['acceptee', 'a_attribuer', 'recuperee', 'livree']
    : ['a_attribuer'];
}

export const collaborationPermise = (de: StatutCollaboration, vers: StatutCollaboration) =>
  TRANSITIONS_COLLABORATION[de].includes(vers);

/**
 * Décision de l'admin sur un livreur indépendant : valider ou refuser une inscription en attente,
 * suspendre un livreur validé, réactiver un livreur suspendu ou refusé (nouvelle pièce).
 */
const TRANSITIONS_LIVREUR: Readonly<Record<StatutLivreur, readonly StatutLivreur[]>> = {
  en_attente: ['valide', 'refuse'],
  valide: ['suspendu'],
  suspendu: ['valide'],
  refuse: ['valide'],
};
export const decisionLivreurPermise = (de: StatutLivreur, vers: StatutLivreur) =>
  TRANSITIONS_LIVREUR[de].includes(vers);
