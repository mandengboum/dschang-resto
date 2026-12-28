import { Injectable, Logger, OnApplicationBootstrap, OnModuleDestroy } from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { jetstream, jetstreamManager, type JetStreamClient } from '@nats-io/jetstream';
import { ReveilOutbox } from '@resto/base-mongo';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { Base } from '../db/base.js';

export const PUBLIEUR_OUTBOX = Symbol('PUBLIEUR_OUTBOX');

/** Sujets exacts du flux (jamais `comptes.>`, qui capterait de futures requêtes internes). */
export const SUJETS_COMPTES = sujetsDuFlux(FLUX.COMPTES);

/**
 * Relaie la collection `outbox` vers JetStream (règle 6). L'`id` de l'enveloppe sert de `Nats-Msg-Id` :
 * une republication après une panne est dédupliquée par JetStream, et le consommateur ignore un `id` déjà traité.
 */
@Injectable()
export class PublieurOutboxNats implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('Outbox');
  private nc?: NatsConnection;
  private js?: JetStreamClient;
  private readonly reveil: ReveilOutbox;

  constructor(base: Base) {
    this.reveil = new ReveilOutbox(
      base,
      (e) => this.publier(e),
      (_, erreur) => this.logger.warn(`Publication différée : ${erreur.message}`),
      (erreur) => this.logger.warn(`Outbox illisible : ${erreur.message}`),
    );
  }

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
    this.reveil.demarrer();
  }

  async onModuleDestroy() {
    await this.reveil.arreter(); // laisser finir le lot en cours avant la fermeture de la base
    await this.nc?.drain().catch(() => undefined);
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

  /** Un envoi raté oublie la connexion : le prochain essai en ouvre une neuve. */
  private async publier(e: Evenement): Promise<void> {
    try {
      const js = await this.connecter();
      await js.publish(e.sujet, JSON.stringify(e), { msgID: e.id });
    } catch (erreur) {
      const nc = this.nc;
      this.js = undefined;
      this.nc = undefined;
      await nc?.close().catch(() => undefined);
      throw erreur;
    }
  }

  /** Publie un lot ; renvoie le nombre d'événements publiés. */
  publierLot(taille = 50): Promise<number> {
    return this.reveil.vider(taille);
  }
}
