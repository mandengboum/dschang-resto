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
  /** Client gardé à part de sa connexion, pour pouvoir le couper même s'il ne s'est jamais connecté. */
  private instance?: RedisClientType;
  private connexion?: Promise<RedisClientType>;

  private redis(): Promise<RedisClientType> {
    if (!this.connexion) {
      const client = createClient({
        url: process.env.REDIS_URL ?? 'redis://localhost:6379',
        // Hors connexion, les commandes échouent tout de suite au lieu d'attendre en file.
        disableOfflineQueue: true,
        socket: {
          connectTimeout: 2000,
          reconnectStrategy: (essais) => Math.min(essais * 200, 2000),
        },
      }).on('error', () => undefined) as RedisClientType;
      this.instance = client;
      this.connexion = client.connect().catch((e: Error) => {
        this.connexion = undefined;
        throw e;
      }) as Promise<RedisClientType>;
    }
    return this.connexion;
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

  /** Coupe sans attendre la connexion : un client qui se reconnecte sans fin ne bloque pas l'arrêt. */
  async onModuleDestroy() {
    const client = this.instance;
    this.instance = undefined;
    this.connexion = undefined;
    if (client?.isOpen) await client.disconnect().catch(() => undefined);
  }
}
