import { TRANSITIONS_RESERVATION, type StatutReservation } from '@resto/contracts';

/** Statuts qui occupent des places sur un créneau. */
export const STATUTS_OCCUPANTS: readonly StatutReservation[] = ['demandee', 'confirmee'];

export const STATUTS: readonly StatutReservation[] = Object.keys(
  TRANSITIONS_RESERVATION,
) as StatutReservation[];

export function estStatut(valeur: unknown): valeur is StatutReservation {
  return typeof valeur === 'string' && (STATUTS as readonly string[]).includes(valeur);
}

export function transitionAutorisee(de: StatutReservation, vers: StatutReservation): boolean {
  return TRANSITIONS_RESERVATION[de].includes(vers);
}

export function occupe(statut: StatutReservation): boolean {
  return STATUTS_OCCUPANTS.includes(statut);
}

/**
 * Qui peut demander une transition : le client de la réservation peut seulement l'annuler ;
 * le restaurateur propriétaire (ou l'admin) fait toutes les transitions autorisées.
 */
export type Acteur = 'client' | 'gestionnaire';

export function acteurPermis(acteur: Acteur, vers: StatutReservation): boolean {
  return acteur === 'gestionnaire' || vers === 'annulee';
}
