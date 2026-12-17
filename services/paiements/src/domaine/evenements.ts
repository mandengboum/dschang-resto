import { randomUUID } from 'node:crypto';
import type { ChargesUtiles, Evenement, SujetEvenement } from '@resto/contracts';

/** Enveloppe d'événement ; son `id` sert de `Nats-Msg-Id` (déduplication JetStream). */
export function evenement<S extends SujetEvenement>(
  sujet: S,
  donnees: ChargesUtiles[S],
  correlationId?: string,
): Evenement<S> {
  return {
    id: randomUUID(),
    sujet,
    version: 1,
    produitLe: new Date().toISOString(),
    ...(correlationId ? { correlationId } : {}),
    donnees,
  };
}
