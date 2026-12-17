import { Injectable, OnModuleDestroy } from '@nestjs/common';
import { createClient, type RedisClientType } from 'redis';
import {
  DUREE_EN_COURS_S,
  DUREE_IDEMPOTENCE_S,
  type MagasinIdempotence,
  type EtatCle,
  type ReponseConservee,
} from './magasin.js';

@Injectable()
export class MagasinIdempotenceRedis implements MagasinIdempotence, OnModuleDestroy {
  private brut?: RedisClientType;
  private client?: Promise<RedisClientType>;

  private redis(): Promise<RedisClientType> {
    if (!this.client) {
      this.brut = createClient({
        url: process.env.REDIS_URL ?? 'redis://localhost:6379',
        // Hors connexion, les commandes échouent tout de suite au lieu d'attendre en file.
        disableOfflineQueue: true,
        socket: {
          connectTimeout: 2000,
          reconnectStrategy: (essais) => Math.min(essais * 200, 2000),
        },
      }).on('error', () => undefined) as RedisClientType;
      this.client = this.brut.connect().catch((e: Error) => {
        this.client = undefined;
        throw e;
      }) as Promise<RedisClientType>;
    }
    return this.client;
  }

  async prendre(cle: string, empreinte: string): Promise<EtatCle> {
    const r = await this.redis();
    const pris = await r.set(cle, JSON.stringify({ etat: 'en_cours', empreinte }), {
      condition: 'NX',
      expiration: { type: 'EX', value: DUREE_EN_COURS_S },
    });
    if (pris === 'OK') return { etat: 'reserve' };
    const valeur = await r.get(cle);
    // Expirée entre les deux appels : on retente une fois.
    if (valeur === null) return this.prendre(cle, empreinte);
    return JSON.parse(valeur) as EtatCle;
  }

  async conserver(cle: string, reponse: ReponseConservee) {
    const r = await this.redis();
    await r.set(cle, JSON.stringify({ etat: 'termine', ...reponse }), {
      expiration: { type: 'EX', value: DUREE_IDEMPOTENCE_S },
    });
  }

  async liberer(cle: string) {
    await (await this.redis()).del(cle);
  }

  /** Ferme la connexion ; si Redis n'a jamais répondu, coupe les tentatives de reconnexion. */
  async onModuleDestroy() {
    const brut = this.brut;
    this.brut = undefined;
    this.client = undefined;
    if (!brut) return;
    if (brut.isReady) await brut.close().catch(() => brut.destroy());
    else if (brut.isOpen) brut.destroy();
  }
}
