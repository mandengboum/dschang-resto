import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import {
  AckPolicy,
  DeliverPolicy,
  jetstream,
  jetstreamManager,
  type ConsumerMessages,
} from '@nats-io/jetstream';
import { FLUX, type Evenement } from '@resto/contracts';
import { ReservationsService } from '../reservations/reservations.service.js';
import { ConnexionNats } from '../restaurants/nats.js';

const DURABLE = 'reservations-comptes';
export const SUJETS_COMPTE = ['comptes.utilisateur.supprime'] as const;
const REESSAI_MS = 5_000;

/**
 * Consomme `comptes.utilisateur.supprime` par un consommateur JetStream durable. Retenté en
 * arrière-plan tant que NATS ou le flux COMPTES manquent.
 */
@Injectable()
export class ConsommateurComptes implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Consommateur');
  private messages?: ConsumerMessages;
  private minuterie?: NodeJS.Timeout;
  private arret = false;

  constructor(
    private readonly nats: ConnexionNats,
    private readonly reservations: ReservationsService,
  ) {}

  onApplicationBootstrap() {
    void this.demarrer();
  }

  async onApplicationShutdown() {
    this.arret = true;
    clearTimeout(this.minuterie);
    await this.messages?.close().catch(() => undefined);
  }

  private async demarrer(): Promise<void> {
    try {
      await this.consommer();
      this.logger.log(`Prêt : ${DURABLE}`);
    } catch (e) {
      if (this.arret) return;
      this.logger.warn(
        `${DURABLE} : ${(e as Error).message} ; nouvel essai dans ${REESSAI_MS / 1000} s`,
      );
      this.minuterie = setTimeout(() => void this.demarrer(), REESSAI_MS);
      this.minuterie.unref();
    }
  }

  private async consommer(): Promise<void> {
    const nc = await this.nats.obtenir();
    const jsm = await jetstreamManager(nc);
    // Le flux est créé par le service Comptes ; tant qu'il manque, on retente.
    await jsm.streams.info(FLUX.COMPTES);
    try {
      await jsm.consumers.info(FLUX.COMPTES, DURABLE);
    } catch {
      await jsm.consumers.add(FLUX.COMPTES, {
        durable_name: DURABLE,
        ack_policy: AckPolicy.Explicit,
        deliver_policy: DeliverPolicy.All,
        filter_subjects: [...SUJETS_COMPTE],
      });
    }
    const consommateur = await jetstream(nc).consumers.get(FLUX.COMPTES, DURABLE);
    const messages = await consommateur.consume();
    this.messages = messages;
    void (async () => {
      for await (const m of messages) {
        let e: Evenement<'comptes.utilisateur.supprime'>;
        try {
          e = m.json();
        } catch {
          this.logger.warn(`Message illisible sur ${m.subject}, écarté`);
          m.term();
          continue;
        }
        try {
          await this.reservations.surCompteSupprime(e);
          m.ack();
        } catch (err) {
          this.logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
          m.nak(REESSAI_MS);
        }
      }
    })();
  }
}
