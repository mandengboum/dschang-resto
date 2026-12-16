import { Inject, Injectable } from '@nestjs/common';
import type { Redis } from 'ioredis';
import type { ResultatEssai, StockageCodes } from '../domaine/modele.js';

export const CLIENT_REDIS = Symbol('CLIENT_REDIS');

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
    const [[, total]] = (await this.redis
      .multi()
      .incr(cleEnvois(telephone))
      .expire(cleEnvois(telephone), fenetreS, 'NX')
      .exec()) as [[null, number], [null, number]];
    return total;
  }

  async enregistrer(telephone: string, hash: string, dureeS: number) {
    await this.redis
      .multi()
      .del(cleCode(telephone))
      .hset(cleCode(telephone), { h: hash, essais: 0 })
      .expire(cleCode(telephone), dureeS)
      .exec();
  }

  async essayer(telephone: string, hash: string, maxEssais: number) {
    return (await this.redis.eval(
      ESSAYER,
      1,
      cleCode(telephone),
      hash,
      maxEssais,
    )) as ResultatEssai;
  }

  async supprimer(telephone: string) {
    await this.redis.del(cleCode(telephone));
  }
}
