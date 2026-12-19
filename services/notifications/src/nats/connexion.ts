import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';

/** Connexion NATS partagée, ouverte à la première utilisation et rétablie en cas de coupure. */
@Injectable()
export class ConnexionNats implements OnModuleDestroy {
  private readonly logger = new Logger('NATS');
  private connexion?: Promise<NatsConnection>;

  obtenir(): Promise<NatsConnection> {
    this.connexion ??= connect({
      servers: process.env.NATS_URL ?? 'nats://localhost:4222',
      name: 'notifications',
      maxReconnectAttempts: -1,
    }).catch((e: Error) => {
      this.connexion = undefined;
      this.logger.warn(`Connexion impossible : ${e.message}`);
      throw e;
    });
    return this.connexion;
  }

  async onModuleDestroy() {
    if (this.connexion) await (await this.connexion.catch(() => undefined))?.drain();
  }
}
