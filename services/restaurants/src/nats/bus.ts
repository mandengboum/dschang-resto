import {
  Inject,
  Injectable,
  Logger,
  type OnApplicationBootstrap,
  type OnModuleDestroy,
} from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { jetstream, jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux } from '@resto/contracts';
import { BASE, type Base } from '../base/base.js';
import { RestaurantsService } from '../restaurants/restaurants.service.js';
import { repondre, SUJETS_REQUETES } from './requetes-internes.js';

export const NATS_URL = Symbol('NATS_URL');

/**
 * Connexion NATS : crée le flux RESTAURANTS (sujets exacts, jamais `restaurants.>`), répond aux
 * requêtes internes et publie l'outbox. Désactivé sans URL (tests).
 */
@Injectable()
export class BusNats implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('NATS');
  private nc?: NatsConnection;
  private minuterie?: NodeJS.Timeout;
  private enCours = false;

  constructor(
    @Inject(BASE) private readonly base: Base,
    @Inject(RestaurantsService) private readonly service: RestaurantsService,
    @Inject(NATS_URL) private readonly url: string | undefined,
  ) {}

  async onApplicationBootstrap() {
    const url = this.url;
    if (!url) {
      this.logger.warn('NATS_URL absent : requêtes internes et publication désactivées.');
      return;
    }
    this.nc = await connect({ servers: url, name: 'restaurants', maxReconnectAttempts: -1 });
    await this.declarerFlux();
    for (const sujet of SUJETS_REQUETES) {
      this.nc.subscribe(sujet, {
        queue: 'restaurants',
        callback: (err, msg) => {
          if (err) return this.logger.warn(`${sujet} : ${err.message}`);
          let corps: unknown;
          try {
            corps = msg.json();
          } catch {
            corps = null;
          }
          void repondre(this.service, sujet, corps).then((r) => msg.respond(JSON.stringify(r)));
        },
      });
    }
    this.minuterie = setInterval(() => void this.publierOutbox(), 500);
    this.logger.log('Connecté à NATS.');
  }

  private async declarerFlux() {
    const jsm = await jetstreamManager(this.nc!);
    const subjects = sujetsDuFlux(FLUX.RESTAURANTS);
    try {
      const info = await jsm.streams.info(FLUX.RESTAURANTS);
      const manquants = subjects.filter((s) => !info.config.subjects?.includes(s));
      if (manquants.length)
        await jsm.streams.update(FLUX.RESTAURANTS, {
          subjects: [...(info.config.subjects ?? []), ...manquants],
        });
    } catch {
      await jsm.streams.add({ name: FLUX.RESTAURANTS, subjects });
    }
  }

  /** Publie les événements en attente ; l'id de l'enveloppe sert de Nats-Msg-Id (dédoublonnage). */
  async publierOutbox() {
    if (!this.nc || this.enCours) return;
    this.enCours = true;
    try {
      const js = jetstream(this.nc);
      await this.base.transaction(async (c) => {
        const { rows } = await c.query<{ id: string; sujet: string; enveloppe: unknown }>(
          `SELECT id, sujet, enveloppe FROM outbox WHERE publie_le IS NULL
           ORDER BY cree_le LIMIT 100 FOR UPDATE SKIP LOCKED`,
        );
        for (const r of rows) {
          await js.publish(r.sujet, JSON.stringify(r.enveloppe), { msgID: r.id });
          await c.query('UPDATE outbox SET publie_le = now() WHERE id = $1', [r.id]);
        }
      });
    } catch (e) {
      this.logger.warn(`Publication de l'outbox : ${(e as Error).message}`);
    } finally {
      this.enCours = false;
    }
  }

  async onModuleDestroy() {
    if (this.minuterie) clearInterval(this.minuterie);
    await this.nc?.drain().catch(() => undefined);
  }
}
