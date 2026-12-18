import {
  Inject,
  Injectable,
  Logger,
  type OnApplicationBootstrap,
  type OnModuleDestroy,
} from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import {
  AckPolicy,
  DeliverPolicy,
  jetstream,
  jetstreamManager,
  type ConsumerMessages,
} from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { BASE, type Base } from '../base/base.js';
import { RestaurantsService } from '../restaurants/restaurants.service.js';
import { repondre, SUJETS_REQUETES } from './requetes-internes.js';

export const NATS_URL = Symbol('NATS_URL');
export const REESSAI_AVIS_MS = Symbol('REESSAI_AVIS_MS');

/** Consommateur durable de Restaurants sur le flux AVIS. */
export const CONSOMMATEUR_AVIS = 'restaurants-notes';
const SUJETS_AVIS = ['avis.avis.publie', 'avis.avis.masque'] as const;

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
  private messagesAvis?: ConsumerMessages;
  private reessaiAvis?: NodeJS.Timeout;
  private arrete = false;

  constructor(
    @Inject(BASE) private readonly base: Base,
    @Inject(RestaurantsService) private readonly service: RestaurantsService,
    @Inject(NATS_URL) private readonly url: string | undefined,
    @Inject(REESSAI_AVIS_MS) private readonly reessaiAvisMs: number,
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
    void this.consommerAvis();
    this.logger.log('Connecté à NATS.');
  }

  /**
   * Notes des avis : consommateur durable sur AVIS. Le flux est créé par le service Avis ;
   * tant qu'il n'existe pas, on réessaie (sans bloquer le démarrage).
   */
  private async consommerAvis() {
    if (this.arrete || !this.nc) return;
    try {
      const jsm = await jetstreamManager(this.nc);
      await jsm.streams.info(FLUX.AVIS);
      try {
        await jsm.consumers.info(FLUX.AVIS, CONSOMMATEUR_AVIS);
      } catch {
        await jsm.consumers.add(FLUX.AVIS, {
          durable_name: CONSOMMATEUR_AVIS,
          ack_policy: AckPolicy.Explicit,
          deliver_policy: DeliverPolicy.All,
          filter_subjects: [...SUJETS_AVIS],
        });
      }
      const consommateur = await jetstream(this.nc).consumers.get(FLUX.AVIS, CONSOMMATEUR_AVIS);
      this.messagesAvis = await consommateur.consume();
      this.logger.log(`Consommateur ${CONSOMMATEUR_AVIS} actif sur ${FLUX.AVIS}.`);
    } catch (e) {
      this.logger.warn(
        `Flux ${FLUX.AVIS} indisponible (${(e as Error).message}) ; nouvel essai dans ${this.reessaiAvisMs} ms`,
      );
      this.reessaiAvis = setTimeout(() => void this.consommerAvis(), this.reessaiAvisMs);
      this.reessaiAvis.unref();
      return;
    }
    for await (const m of this.messagesAvis) {
      let e: Evenement<'avis.avis.publie' | 'avis.avis.masque'>;
      try {
        e = m.json();
      } catch {
        this.logger.warn(`Message illisible sur ${m.subject}, écarté`);
        m.term();
        continue;
      }
      try {
        const r = await this.service.appliquerNoteAvis(e);
        if (r !== 'applique') this.logger.log(`${m.subject} ${e.id} : ${r}`);
        m.ack();
      } catch (err) {
        if ((err as { code?: string }).code === 'EVENEMENT_INVALIDE') {
          this.logger.warn(`${m.subject} : événement invalide, écarté`);
          m.term();
        } else {
          this.logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
          m.nak(this.reessaiAvisMs);
        }
      }
    }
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
    this.arrete = true;
    if (this.minuterie) clearInterval(this.minuterie);
    if (this.reessaiAvis) clearTimeout(this.reessaiAvis);
    await this.messagesAvis?.close().catch(() => undefined);
    await this.nc?.drain().catch(() => undefined);
  }
}
