import { Injectable, Logger, OnApplicationBootstrap, OnModuleDestroy } from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { ServiceRequetesInternes, SUJETS_SERVIS } from './requetes-internes.js';

export const REPONDEUR_NATS = Symbol('REPONDEUR_NATS');

/** Abonne Comptes aux requêtes internes, en groupe `comptes` (plusieurs instances se partagent la charge). */
@Injectable()
export class RepondeurNats implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('RepondeurNats');
  private nc?: NatsConnection;

  constructor(private readonly requetes: ServiceRequetesInternes) {}

  async onApplicationBootstrap() {
    // waitOnFirstConnect : NATS absent au démarrage n'empêche pas le service de démarrer.
    connect({
      servers: process.env.NATS_URL ?? 'nats://localhost:4222',
      name: 'comptes-repondeur',
      maxReconnectAttempts: -1,
      waitOnFirstConnect: true,
    })
      .then((nc) => {
        this.nc = nc;
        for (const sujet of SUJETS_SERVIS) {
          nc.subscribe(sujet, {
            queue: 'comptes',
            callback: (err, msg) => {
              if (err) return;
              let donnees: unknown;
              try {
                donnees = msg.json();
              } catch {
                donnees = undefined;
              }
              void this.requetes
                .traiter(sujet, donnees)
                .then((r) => msg.respond(JSON.stringify(r)));
            },
          });
        }
        this.logger.log(`Abonné à ${SUJETS_SERVIS.join(', ')}`);
      })
      .catch((e) => this.logger.error(`Connexion NATS impossible : ${(e as Error).message}`));
  }

  async onModuleDestroy() {
    await this.nc?.drain().catch(() => undefined);
  }
}
