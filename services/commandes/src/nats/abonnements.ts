import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import {
  AckPolicy,
  DeliverPolicy,
  jetstream,
  jetstreamManager,
  type ConsumerMessages,
} from '@nats-io/jetstream';
import type { Subscription } from '@nats-io/nats-core';
import { FLUX, type Evenement } from '@resto/contracts';
import {
  SUJETS_PAIEMENT,
  TraitementPaiements,
  type EvenementPaiement,
} from '../paiements/traitement-paiements.js';
import { ConnexionNats } from './connexion.js';
import { RepondeurRequetes } from './repondeur.js';

const CONSOMMATEUR_PAIEMENTS = 'commandes-paiements';
const REESSAI_MS = 5_000;

/**
 * Branche Commandes sur NATS : répond aux requêtes internes (`commandes.commande.lire`, `.montant`)
 * et consomme `paiements.paiement.reussi/echoue` par un consommateur JetStream durable.
 * Tout est retenté en arrière-plan tant que NATS ou le flux PAIEMENTS n'existent pas.
 */
@Injectable()
export class AbonnementsNats implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Abonnements');
  private abonnements: Subscription[] = [];
  private messages?: ConsumerMessages;
  private minuteries: NodeJS.Timeout[] = [];
  private arret = false;

  constructor(
    private readonly nats: ConnexionNats,
    private readonly repondeur: RepondeurRequetes,
    private readonly paiements: TraitementPaiements,
  ) {}

  onApplicationBootstrap() {
    void this.reessayer('requêtes internes', () => this.repondre());
    void this.reessayer('consommateur des paiements', () => this.consommerPaiements());
  }

  async onApplicationShutdown() {
    this.arret = true;
    this.minuteries.forEach(clearTimeout);
    this.abonnements.forEach((a) => a.unsubscribe());
    await this.messages?.close().catch(() => undefined);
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

  private async repondre() {
    const nc = await this.nats.obtenir();
    const servir = (sujet: string, traiter: (donnees: never) => Promise<unknown>) => {
      // Groupe de file : plusieurs instances de Commandes se partagent les requêtes.
      const sub = nc.subscribe(sujet, {
        queue: 'commandes',
        callback: (err, msg) => {
          if (err) return;
          void (async () => {
            let reponse: unknown;
            try {
              reponse = await traiter(msg.json<never>());
            } catch (e) {
              this.logger.warn(`${sujet} : ${(e as Error).message}`);
              reponse = { erreur: { code: 'ERREUR_INTERNE' } };
            }
            msg.respond(JSON.stringify(reponse));
          })();
        },
      });
      this.abonnements.push(sub);
    };
    servir('commandes.commande.lire', (d) => this.repondeur.lire(d));
    servir('commandes.commande.montant', (d) => this.repondeur.montant(d));
    await nc.flush();
  }

  private async consommerPaiements() {
    const nc = await this.nats.obtenir();
    const jsm = await jetstreamManager(nc);
    // Le flux PAIEMENTS est créé par le service Paiements ; tant qu'il manque, on retente.
    await jsm.streams.info(FLUX.PAIEMENTS);
    try {
      await jsm.consumers.info(FLUX.PAIEMENTS, CONSOMMATEUR_PAIEMENTS);
    } catch {
      await jsm.consumers.add(FLUX.PAIEMENTS, {
        durable_name: CONSOMMATEUR_PAIEMENTS,
        ack_policy: AckPolicy.Explicit,
        deliver_policy: DeliverPolicy.All,
        filter_subjects: [...SUJETS_PAIEMENT],
      });
    }
    const consommateur = await jetstream(nc).consumers.get(FLUX.PAIEMENTS, CONSOMMATEUR_PAIEMENTS);
    this.messages = await consommateur.consume();
    void (async () => {
      for await (const m of this.messages!) {
        let e: Evenement;
        try {
          e = m.json<Evenement>();
        } catch {
          this.logger.warn(`Message illisible sur ${m.subject}, écarté`);
          m.term();
          continue;
        }
        try {
          await this.paiements.traiter(e as EvenementPaiement);
          m.ack();
        } catch (err) {
          this.logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
          m.nak(REESSAI_MS);
        }
      }
    })();
  }
}
