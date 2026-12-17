import type { Evenement } from '@resto/contracts';

/** Publie une enveloppe sur JetStream ; l'`id` de l'enveloppe sert de `Nats-Msg-Id`. */
export interface Publicateur {
  /** Crée (ou remet d'aplomb) le flux publié par le service. Appelé au démarrage. */
  preparer(): Promise<void>;
  publier(evenement: Evenement): Promise<void>;
}

export const PUBLICATEUR = Symbol('PUBLICATEUR');
