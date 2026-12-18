import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import {
  AckPolicy,
  DeliverPolicy,
  jetstream,
  jetstreamManager,
  type ConsumerMessages,
} from '@nats-io/jetstream';
import { fluxDuSujet, type Evenement } from '@resto/contracts';
import { SUJETS_ECOUTES } from '../evenements/routage.js';
import { TraitementEvenements } from '../evenements/traitement.js';
import { ConnexionNats } from './connexion.js';

const REESSAI_MS = 5_000;
/** Au-delà, un message qui échoue toujours est écarté (journalisé) pour ne pas bloquer le flux. */
const LIVRAISONS_MAX = 20;

/** Sujets écoutés, regroupés par flux émetteur : un consommateur durable par flux. */
export function sujetsParFlux(): Map<string, string[]> {
  const parFlux = new Map<string, string[]>();
  for (const s of SUJETS_ECOUTES) {
    const flux = fluxDuSujet(s);
    parFlux.set(flux, [...(parFlux.get(flux) ?? []), s]);
  }
  return parFlux;
}

export const nomConsommateur = (flux: string) => `notifications-${flux.toLowerCase()}`;

/**
 * Un consommateur JetStream durable par flux (COMPTES, RESTAURANTS, COMMANDES, RESERVATIONS,
 * LIVRAISONS, AVIS, NOTIFICATIONS). Chaque flux est créé par son service émetteur : tant qu'il
 * manque, on retente en arrière-plan sans bloquer les autres.
 */
@Injectable()
export class ConsommateursNats implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Consommateurs');
  private messages: ConsumerMessages[] = [];
  private minuteries: NodeJS.Timeout[] = [];
  private arret = false;

  constructor(
    private readonly nats: ConnexionNats,
    private readonly traitement: TraitementEvenements,
  ) {}

  onApplicationBootstrap() {
    for (const [flux, sujets] of sujetsParFlux()) {
      void this.reessayer(flux, () => this.consommer(flux, sujets));
    }
  }

  async onApplicationShutdown() {
    this.arret = true;
    this.minuteries.forEach(clearTimeout);
    await Promise.all(this.messages.map((m) => m.close().catch(() => undefined)));
  }

  private async reessayer(flux: string, action: () => Promise<void>): Promise<void> {
    try {
      await action();
      this.logger.log(`Prêt : flux ${flux}`);
    } catch (e) {
      if (this.arret) return;
      this.logger.warn(`Flux ${flux} : ${(e as Error).message} ; nouvel essai dans 5 s`);
      const t = setTimeout(() => void this.reessayer(flux, action), REESSAI_MS);
      t.unref();
      this.minuteries.push(t);
    }
  }

  /** Crée (ou met à jour) le consommateur durable du flux, puis traite ses messages un par un. */
  async consommer(flux: string, sujets: string[]): Promise<void> {
    const nc = await this.nats.obtenir();
    const jsm = await jetstreamManager(nc);
    await jsm.streams.info(flux);
    const nom = nomConsommateur(flux);
    try {
      const info = await jsm.consumers.info(flux, nom);
      const actuels = info.config.filter_subjects ?? [];
      if (sujets.some((s) => !actuels.includes(s))) {
        await jsm.consumers.update(flux, nom, { filter_subjects: sujets });
      }
    } catch {
      await jsm.consumers.add(flux, {
        durable_name: nom,
        ack_policy: AckPolicy.Explicit,
        deliver_policy: DeliverPolicy.All,
        filter_subjects: sujets,
      });
    }
    const consommateur = await jetstream(nc).consumers.get(flux, nom);
    const messages = await consommateur.consume();
    this.messages.push(messages);
    void (async () => {
      for await (const m of messages) {
        let e: Evenement;
        try {
          e = m.json<Evenement>();
        } catch {
          this.logger.warn(`Message illisible sur ${m.subject}, écarté`);
          m.term();
          continue;
        }
        let pousser: () => Promise<void>;
        try {
          ({ pousser } = await this.traitement.enregistrer(e));
          m.ack();
        } catch (err) {
          if (m.info.deliveryCount >= LIVRAISONS_MAX) {
            this.logger.error(
              `${m.subject} (${e.id}) écarté après ${LIVRAISONS_MAX} essais : ${(err as Error).message}`,
            );
            m.term();
          } else {
            this.logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
            m.nak(REESSAI_MS);
          }
          continue;
        }
        // Après l'acquittement : la boîte est à jour, le push ne lève jamais.
        await pousser();
      }
    })();
  }
}
