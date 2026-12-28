import { ajouterEvenement as ajouter, type Acces } from '@resto/base-mongo';
import type { ChargesUtiles, SujetEvenement } from '@resto/contracts';
import { requestIdCourant } from '../commun/contexte.js';

/** Écrit l'événement dans l'outbox, dans la transaction de la donnée ; le relais le publiera sur NATS. */
export function ajouterEvenement<S extends SujetEvenement>(
  tx: Acces,
  sujet: S,
  donnees: ChargesUtiles[S],
): Promise<void> {
  return ajouter(tx, sujet, donnees, requestIdCourant());
}
