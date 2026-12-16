import type { Redis } from 'ioredis';
import {
  DUREE_IDEMPOTENCE_S,
  type MagasinIdempotence,
  type ReponseEnregistree,
  type ResultatReservation,
} from '../ports.js';

interface Entree {
  empreinte: string;
  reponse?: ReponseEnregistree;
}

/** Clé `idem:<clé>` : empreinte du corps + réponse, conservée 24 h. */
export class IdempotenceRedis implements MagasinIdempotence {
  constructor(private readonly redis: Redis) {}

  async reserver(cle: string, empreinte: string): Promise<ResultatReservation> {
    const k = `idem:${cle}`;
    const pose = await this.redis.set(
      k,
      JSON.stringify({ empreinte }),
      'EX',
      DUREE_IDEMPOTENCE_S,
      'NX',
    );
    if (pose === 'OK') return { etat: 'nouvelle' };
    const brut = await this.redis.get(k);
    if (!brut) return this.reserver(cle, empreinte);
    const e = JSON.parse(brut) as Entree;
    // Même clé, autre corps ; ou première demande encore en cours : 409 IDEMPOTENCE_CONFLIT.
    if (e.empreinte !== empreinte || !e.reponse) return { etat: 'conflit' };
    return { etat: 'rejeu', reponse: e.reponse };
  }

  async enregistrer(cle: string, empreinte: string, reponse: ReponseEnregistree) {
    await this.redis.set(
      `idem:${cle}`,
      JSON.stringify({ empreinte, reponse }),
      'EX',
      DUREE_IDEMPOTENCE_S,
    );
  }

  async liberer(cle: string) {
    await this.redis.del(`idem:${cle}`);
  }
}
