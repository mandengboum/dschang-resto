import { Redis } from 'ioredis';
import {
  DUREE_IDEMPOTENCE_S,
  IdempotenceIndisponible,
  type MagasinIdempotence,
  type ReponseEnregistree,
  type ResultatReservation,
} from '../ports.js';

interface Entree {
  empreinte: string;
  reponse?: ReponseEnregistree;
}

/** Délai maximal d'une commande Redis : au-delà, POST répond 503 (moins de 2 s au total). */
export const DELAI_REDIS_MS = 1500;

/**
 * Client Redis qui échoue vite si Redis est absent : pas de file hors ligne (sinon les commandes
 * attendent indéfiniment la reconnexion), délai par commande, reconnexion en arrière-plan.
 */
export function creerClientRedis(url: string): Redis {
  const redis = new Redis(url, {
    enableOfflineQueue: false,
    commandTimeout: DELAI_REDIS_MS,
    connectTimeout: DELAI_REDIS_MS,
    maxRetriesPerRequest: 0,
    retryStrategy: (essai) => Math.min(essai * 200, 2000),
  });
  redis.on('error', () => {}); // journalisé par l'appelant au moment de la requête
  return redis;
}

/** Clé `idem:<clé>` : empreinte du corps + réponse, conservée 24 h. */
export class IdempotenceRedis implements MagasinIdempotence {
  constructor(private readonly redis: Redis) {}

  async reserver(cle: string, empreinte: string): Promise<ResultatReservation> {
    return indisponibleSiErreur(() => this.reserverSansGarde(cle, empreinte));
  }

  private async reserverSansGarde(cle: string, empreinte: string): Promise<ResultatReservation> {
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
    if (!brut) return this.reserverSansGarde(cle, empreinte);
    const e = JSON.parse(brut) as Entree;
    // Même clé, autre corps ; ou première demande encore en cours : 409 IDEMPOTENCE_CONFLIT.
    if (e.empreinte !== empreinte || !e.reponse) return { etat: 'conflit' };
    return { etat: 'rejeu', reponse: e.reponse };
  }

  async enregistrer(cle: string, empreinte: string, reponse: ReponseEnregistree) {
    await indisponibleSiErreur(() =>
      this.redis.set(
        `idem:${cle}`,
        JSON.stringify({ empreinte, reponse }),
        'EX',
        DUREE_IDEMPOTENCE_S,
      ),
    );
  }

  async liberer(cle: string) {
    await indisponibleSiErreur(() => this.redis.del(`idem:${cle}`));
  }
}

async function indisponibleSiErreur<T>(f: () => Promise<T>): Promise<T> {
  try {
    return await f();
  } catch (e) {
    throw new IdempotenceIndisponible((e as Error).message);
  }
}
