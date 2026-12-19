import { randomUUID } from 'node:crypto';
import type { ChargesUtiles, Evenement, SujetEvenement } from '@resto/contracts';
import type { Executant } from '../base/base.js';
import { requestIdCourant } from '../commun/contexte.js';

/** Écrit l'événement dans l'outbox, dans la transaction de la donnée ; le relais le publiera sur NATS. */
export async function ajouterEvenement<S extends SujetEvenement>(
  client: Executant,
  sujet: S,
  donnees: ChargesUtiles[S],
): Promise<Evenement<S>> {
  const correlationId = requestIdCourant();
  const enveloppe: Evenement<S> = {
    id: randomUUID(),
    sujet,
    version: 1,
    produitLe: new Date().toISOString(),
    ...(correlationId ? { correlationId } : {}),
    donnees,
  };
  await client.query('INSERT INTO outbox (id, sujet, enveloppe) VALUES ($1, $2, $3)', [
    enveloppe.id,
    sujet,
    JSON.stringify(enveloppe),
  ]);
  return enveloppe;
}
