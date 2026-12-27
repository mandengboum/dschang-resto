import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import {
  AckPolicy,
  DeliverPolicy,
  jetstream,
  jetstreamManager,
  type ConsumerMessages,
  type JetStreamManager,
} from '@nats-io/jetstream';
import { FLUX } from '@resto/contracts';
import { ConnexionNats } from '../nats/connexion.js';
import {
  ProjectionVentes,
  SUJETS_COMMANDES,
  SUJETS_COMPTES,
  SUJETS_RESERVATIONS,
  type EvenementVentes,
} from './projection.js';

const REESSAI_MS = 5_000;

/** Consommateurs durables de la vue de lecture, un par flux écouté. */
export interface ConfigConsommateur {
  flux: string;
  nom: string;
  sujets: readonly string[];
}

export const CONSOMMATEURS: readonly ConfigConsommateur[] = [
  { flux: FLUX.COMMANDES, nom: 'avis-rapports-commandes', sujets: SUJETS_COMMANDES },
  { flux: FLUX.RESERVATIONS, nom: 'avis-rapports-reservations', sujets: SUJETS_RESERVATIONS },
  // Compte supprimé : ses avis sont anonymisés.
  { flux: FLUX.COMPTES, nom: 'avis-rapports-comptes', sujets: SUJETS_COMPTES },
];

/**
 * Branche la vue de lecture des ventes sur JetStream (`commandes.*`, `reservations.*`).
 * Tout est retenté en arrière-plan tant que NATS ou les flux n'existent pas.
 *
 * Reconstruction : relancer le service (une seule instance) avec `VENTES_RECONSTRUIRE=1`. Avant de
 * consommer, il supprime ses consommateurs durables et vide la vue ; les consommateurs recréés relisent
 * alors les flux depuis le début (`DeliverPolicy.All`).
 */
@Injectable()
export class ConsommateursVentes implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Consommateurs');
  private messages: ConsumerMessages[] = [];
  private minuteries: NodeJS.Timeout[] = [];
  private arret = false;
  /** Remplacé dans les tests par des flux temporaires, pour ne pas toucher aux flux des autres services. */
  consommateurs: readonly ConfigConsommateur[] = CONSOMMATEURS;

  constructor(
    private readonly nats: ConnexionNats,
    private readonly projection: ProjectionVentes,
  ) {}

  onApplicationBootstrap() {
    void this.reessayer('démarrage', async () => {
      if (process.env.VENTES_RECONSTRUIRE === '1') await this.preparerReconstruction();
      for (const c of this.consommateurs) {
        void this.reessayer(`consommateur ${c.nom}`, () => this.consommer(c));
      }
    });
  }

  async onApplicationShutdown() {
    this.arret = true;
    this.minuteries.forEach(clearTimeout);
    await Promise.all(this.messages.map((m) => m.close().catch(() => undefined)));
  }

  private async reessayer(nom: string, action: () => Promise<void>): Promise<void> {
    try {
      await action();
      this.logger.log(`Prêt : ${nom}`);
    } catch (e) {
      if (this.arret) return;
      this.logger.warn(
        `${nom} : ${(e as Error).message} ; nouvel essai dans ${REESSAI_MS / 1000} s`,
      );
      const t = setTimeout(() => void this.reessayer(nom, action), REESSAI_MS);
      t.unref();
      this.minuteries.push(t);
    }
  }

  /** Supprime les consommateurs durables et vide la vue, pour rejouer les flux depuis le début. */
  async preparerReconstruction(): Promise<void> {
    const jsm = await jetstreamManager(await this.nats.obtenir());
    for (const c of this.consommateurs) {
      await jsm.consumers.delete(c.flux, c.nom).catch(() => undefined);
    }
    await this.projection.vider();
    this.logger.log('Vue des ventes vidée : les flux sont relus depuis le début');
  }

  private async assurerConsommateur(jsm: JetStreamManager, c: ConfigConsommateur): Promise<void> {
    // Le flux est créé par le service émetteur ; tant qu'il manque, on retente.
    await jsm.streams.info(c.flux);
    try {
      await jsm.consumers.info(c.flux, c.nom);
    } catch {
      await jsm.consumers.add(c.flux, {
        durable_name: c.nom,
        ack_policy: AckPolicy.Explicit,
        deliver_policy: DeliverPolicy.All,
        filter_subjects: [...c.sujets],
      });
    }
  }

  private async consommer(c: ConfigConsommateur) {
    const nc = await this.nats.obtenir();
    await this.assurerConsommateur(await jetstreamManager(nc), c);
    const consommateur = await jetstream(nc).consumers.get(c.flux, c.nom);
    const messages = await consommateur.consume();
    this.messages.push(messages);
    void (async () => {
      for await (const m of messages) {
        let e: EvenementVentes;
        try {
          e = m.json<EvenementVentes>();
        } catch {
          this.logger.warn(`Message illisible sur ${m.subject}, écarté`);
          m.term();
          continue;
        }
        try {
          await this.projection.appliquer(e);
          m.ack();
        } catch (err) {
          this.logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
          m.nak(REESSAI_MS);
        }
      }
    })();
  }
}
