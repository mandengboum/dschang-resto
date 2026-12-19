import type { Evenement } from '@resto/contracts';

/** Publie une enveloppe sur JetStream ; l'`id` de l'enveloppe sert de `Nats-Msg-Id`. */
export interface Publicateur {
  publier(evenement: Evenement): Promise<void>;
}

export const PUBLICATEUR = Symbol('PUBLICATEUR');
