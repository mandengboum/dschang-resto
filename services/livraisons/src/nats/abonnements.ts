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
import { CoursesService } from '../metier/courses.service.js';
import { ConnexionNats } from './connexion.js';
import { RepondeurRequetes } from './repondeur.js';

const CONSOMMATEUR_COMMANDES = 'livraisons-commandes';
export const SUJETS_COMMANDES = [
  'commandes.commande.creee',
  'commandes.commande.statut_change',
] as const;
const REESSAI_MS = 5_000;

/** Aiguille un événement de Commandes vers la règle qui le traite. */
export async function traiterEvenementCommande(
  courses: CoursesService,
  e: Evenement,
): Promise<string> {
  if (e.sujet === 'commandes.commande.creee') {
    return courses.surCommandeCreee(e as Evenement<'commandes.commande.creee'>);
  }
  if (e.sujet === 'commandes.commande.statut_change') {
    return courses.surStatutCommande(e as Evenement<'commandes.commande.statut_change'>);
  }
  return 'ignore';
}

/**
 * Branche Livraisons sur NATS : répond aux requêtes internes (`livraisons.restaurant.livreurs`,
 * `livraisons.course.lire`) et consomme `commandes.commande.creee/statut_change` par un consommateur
 * JetStream durable. Tout est retenté en arrière-plan tant que NATS ou le flux COMMANDES manquent.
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
    private readonly courses: CoursesService,
  ) {}

  onApplicationBootstrap() {
    void this.reessayer('requêtes internes', () => this.repondre());
    void this.reessayer('consommateur des commandes', () => this.consommerCommandes());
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
      // Groupe de file : plusieurs instances de Livraisons se partagent les requêtes.
      const sub = nc.subscribe(sujet, {
        queue: 'livraisons',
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
    servir('livraisons.restaurant.livreurs', (d) => this.repondeur.livreursDuRestaurant(d));
    servir('livraisons.course.lire', (d) => this.repondeur.lireCourse(d));
    await nc.flush();
  }

  private async consommerCommandes() {
    const nc = await this.nats.obtenir();
    const jsm = await jetstreamManager(nc);
    // Le flux COMMANDES est créé par le service Commandes ; tant qu'il manque, on retente.
    await jsm.streams.info(FLUX.COMMANDES);
    try {
      await jsm.consumers.info(FLUX.COMMANDES, CONSOMMATEUR_COMMANDES);
    } catch {
      await jsm.consumers.add(FLUX.COMMANDES, {
        durable_name: CONSOMMATEUR_COMMANDES,
        ack_policy: AckPolicy.Explicit,
        deliver_policy: DeliverPolicy.All,
        filter_subjects: [...SUJETS_COMMANDES],
      });
    }
    const consommateur = await jetstream(nc).consumers.get(FLUX.COMMANDES, CONSOMMATEUR_COMMANDES);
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
          await traiterEvenementCommande(this.courses, e);
          m.ack();
        } catch (err) {
          this.logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
          m.nak(REESSAI_MS);
        }
      }
    })();
  }
}
