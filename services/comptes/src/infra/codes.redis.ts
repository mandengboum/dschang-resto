import { Inject, Injectable, Logger } from '@nestjs/common';
import { Redis } from 'ioredis';
import { ErreurMetier } from '../commun/erreurs.js';
import type { ResultatEssai, StockageCodes } from '../domaine/modele.js';

export const CLIENT_REDIS = Symbol('CLIENT_REDIS');

/** Délai max d'une commande Redis : au-delà, 503 SERVICE_INDISPONIBLE (réponse en moins de 2 s). */
export const DELAI_REDIS_MS = 1500;

/**
 * Client Redis qui échoue vite : Redis arrêté (au plus une tentative de reconnexion par commande)
 * ou bloqué (délai par commande). Jamais de requête HTTP en attente indéfinie.
 */
export function creerClientRedis(url = process.env.REDIS_URL ?? 'redis://localhost:6379'): Redis {
  const client = new Redis(url, {
    maxRetriesPerRequest: 1,
    commandTimeout: DELAI_REDIS_MS,
    connectTimeout: DELAI_REDIS_MS,
  });
  const logger = new Logger('Redis');
  let dernier = 0;
  client.on('error', (e) => {
    // Un message toutes les 30 s au plus pendant une panne.
    if (Date.now() - dernier > 30_000) logger.warn(`Redis indisponible : ${e.message}`);
    dernier = Date.now();
  });
  return client;
}

async function indisponibleSiErreur<T>(operation: Promise<T>): Promise<T> {
  try {
    return await operation;
  } catch {
    throw new ErreurMetier('SERVICE_INDISPONIBLE');
  }
}

// KEYS[1] = code en attente (hash : h, essais) ; ARGV[1] = hash proposé ; ARGV[2] = essais max.
const ESSAYER = `
local h = redis.call('HGET', KEYS[1], 'h')
if not h then return 'absent' end
local essais = tonumber(redis.call('HGET', KEYS[1], 'essais') or '0')
if essais >= tonumber(ARGV[2]) then return 'bloque' end
if h == ARGV[1] then return 'ok' end
redis.call('HINCRBY', KEYS[1], 'essais', 1)
return 'invalide'
`;

const cleCode = (tel: string) => `comptes:code:${tel}`;
const cleEnvois = (tel: string) => `comptes:envois:${tel}`;

@Injectable()
export class StockageCodesRedis implements StockageCodes {
  constructor(@Inject(CLIENT_REDIS) private readonly redis: Redis) {}

  async compterEnvoi(telephone: string, fenetreS: number) {
    const r = await indisponibleSiErreur(
      this.redis
        .multi()
        .incr(cleEnvois(telephone))
        .expire(cleEnvois(telephone), fenetreS, 'NX')
        .exec(),
    );
    const [erreur, total] = (r?.[0] ?? [new Error('transaction annulée')]) as [
      Error | null,
      number,
    ];
    if (erreur) throw new ErreurMetier('SERVICE_INDISPONIBLE');
    return total;
  }

  async enregistrer(telephone: string, hash: string, dureeS: number) {
    await indisponibleSiErreur(
      this.redis
        .multi()
        .del(cleCode(telephone))
        .hset(cleCode(telephone), { h: hash, essais: 0 })
        .expire(cleCode(telephone), dureeS)
        .exec(),
    );
  }

  async essayer(telephone: string, hash: string, maxEssais: number) {
    return (await indisponibleSiErreur(
      this.redis.eval(ESSAYER, 1, cleCode(telephone), hash, maxEssais),
    )) as ResultatEssai;
  }

  async supprimer(telephone: string) {
    await indisponibleSiErreur(this.redis.del(cleCode(telephone)));
  }
}
