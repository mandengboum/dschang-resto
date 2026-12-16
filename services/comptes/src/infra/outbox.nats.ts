import {
  Inject,
  Injectable,
  Logger,
  OnApplicationBootstrap,
  OnModuleDestroy,
} from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { jetstream, jetstreamManager, type JetStreamClient } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import type pg from 'pg';
import { POOL_PG } from './pg.js';

export const PUBLIEUR_OUTBOX = Symbol('PUBLIEUR_OUTBOX');

/** Sujets exacts du flux (jamais `comptes.>`, qui capterait de futures requêtes internes). */
export const SUJETS_COMPTES = sujetsDuFlux(FLUX.COMPTES);

/**
 * Relaie la table `outbox` vers JetStream (règle 6). L'`id` de l'enveloppe sert de `Nats-Msg-Id` :
 * une republication après une panne est dédupliquée par JetStream, et le consommateur ignore un `id` déjà traité.
 */
@Injectable()
export class PublieurOutboxNats implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('Outbox');
  private nc?: NatsConnection;
  private js?: JetStreamClient;
  private minuterie?: NodeJS.Timeout;
  private enCours?: Promise<void>;
  private arrete = false;

  constructor(@Inject(POOL_PG) private readonly pool: pg.Pool) {}

  /**
   * Crée le flux COMPTES dès le démarrage, même sans événement à publier, pour que les
   * consommateurs puissent créer leurs consommateurs durables. NATS absent : le service démarre
   * quand même et réessaie à chaque tour de publication.
   */
  async onApplicationBootstrap() {
    try {
      await this.connecter();
    } catch (e) {
      this.logger.warn(
        `NATS injoignable au démarrage, flux créé plus tard : ${(e as Error).message}`,
      );
    }
    this.planifier(0);
  }

  async onModuleDestroy() {
    this.arrete = true;
    clearTimeout(this.minuterie);
    await this.enCours; // laisser finir le lot en cours avant la fermeture du pool
    await this.nc?.drain().catch(() => undefined);
  }

  private planifier(delaiMs: number) {
    if (this.arrete) return;
    this.minuterie = setTimeout(() => {
      this.enCours = this.tour().finally(() => (this.enCours = undefined));
    }, delaiMs);
  }

  private async connecter(): Promise<JetStreamClient> {
    if (this.js) return this.js;
    const nc = await connect({
      servers: process.env.NATS_URL ?? 'nats://localhost:4222',
      name: 'comptes',
      maxReconnectAttempts: -1,
    });
    const jsm = await jetstreamManager(nc);
    try {
      await jsm.streams.info(FLUX.COMPTES);
      await jsm.streams.update(FLUX.COMPTES, { subjects: SUJETS_COMPTES });
    } catch {
      await jsm.streams.add({ name: FLUX.COMPTES, subjects: SUJETS_COMPTES });
      this.logger.log(`Flux ${FLUX.COMPTES} créé (${SUJETS_COMPTES.join(', ')})`);
    }
    this.nc = nc;
    this.js = jetstream(nc);
    return this.js;
  }

  /** Publie un lot ; renvoie le nombre d'événements publiés. */
  async publierLot(taille = 50): Promise<number> {
    const js = await this.connecter();
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const { rows } = await client.query<{ id: string; sujet: string; enveloppe: Evenement }>(
        `SELECT id, sujet, enveloppe FROM outbox WHERE publie_le IS NULL
          ORDER BY cree_le LIMIT $1 FOR UPDATE SKIP LOCKED`,
        [taille],
      );
      for (const l of rows) {
        await js.publish(l.sujet, JSON.stringify(l.enveloppe), { msgID: l.id });
        await client.query('UPDATE outbox SET publie_le = now() WHERE id = $1', [l.id]);
      }
      await client.query('COMMIT');
      return rows.length;
    } catch (e) {
      await client.query('ROLLBACK').catch(() => undefined);
      throw e;
    } finally {
      client.release();
    }
  }

  private async tour() {
    let delai = 1000;
    try {
      const n = await this.publierLot();
      if (n > 0) delai = 0;
    } catch (e) {
      this.logger.warn(`Publication différée : ${(e as Error).message}`);
      this.js = undefined;
      await this.nc?.close().catch(() => undefined);
      this.nc = undefined;
      delai = 5000;
    } finally {
      this.planifier(delai);
    }
  }
}
