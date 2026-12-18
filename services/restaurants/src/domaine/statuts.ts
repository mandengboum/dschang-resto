import type { StatutRestaurant } from '@resto/contracts';

export type Decision = 'valide' | 'refuse' | 'suspendu';
export const DECISIONS: readonly Decision[] = ['valide', 'refuse', 'suspendu'];

/** en_attente → valide | refuse ; valide ↔ suspendu. Toute autre transition : 409 TRANSITION_INTERDITE. */
export const TRANSITIONS_RESTAURANT: Readonly<Record<StatutRestaurant, readonly Decision[]>> = {
  en_attente: ['valide', 'refuse'],
  valide: ['suspendu'],
  suspendu: ['valide'],
  refuse: [],
};

export const transitionRestaurantPermise = (de: StatutRestaurant, vers: Decision) =>
  TRANSITIONS_RESTAURANT[de].includes(vers);

export const motifRequis = (d: Decision) => d !== 'valide';
