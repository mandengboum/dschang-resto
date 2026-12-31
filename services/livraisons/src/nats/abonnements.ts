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
import { PonctualiteService } from '../metier/ponctualite.service.js';
import { ConnexionNats } from './connexion.js';
import { RepondeurRequetes } from './repondeur.js';

export const SUJETS_COMMANDES = [
  'commandes.commande.creee',
  'commandes.commande.statut_change',
  'commandes.commande.estimation_change',
  'commandes.livraison.mesuree',
] as const;
export const SUJETS_COMPTE = ['comptes.utilisateur.supprime'] as const;
export const SUJETS_VERSEMENTS = [
  'paiements.versement.reussi',
  'paiements.versement.echoue',
] as const;
export const SUJETS_PRIMES = ['paiements.prime.reussi', 'paiements.prime.echoue'] as const;
const REESSAI_MS = 5_000;

/** Aiguille un événement de Commandes vers la règle qui le traite. */
export async function traiterEvenementCommande(
  courses: CoursesService,
  e: Evenement,
  ponctualite: PonctualiteService,
): Promise<string> {
  if (e.sujet === 'commandes.commande.creee') {
    return courses.surCommandeCreee(e as Evenement<'commandes.commande.creee'>);
  }
  if (e.sujet === 'commandes.commande.statut_change') {
    return courses.surStatutCommande(e as Evenement<'commandes.commande.statut_change'>);
  }
  if (e.sujet === 'commandes.commande.estimation_change') {
    return courses.surEstimation(e as Evenement<'commandes.commande.estimation_change'>);
  }
  if (e.sujet === 'commandes.livraison.mesuree') {
    return ponctualite.surLivraisonMesuree(e as Evenement<'commandes.livraison.mesuree'>);
  }
  return 'ignore';
}

/**
 * Branche Livraisons sur NATS : répond aux requêtes internes (`livraisons.restaurant.livreurs`,
 * `livraisons.course.lire`, `livraisons.livreur.compte`) et consomme
 * `commandes.commande.creee/statut_change/estimation_change`, `commandes.livraison.mesuree`, `comptes.utilisateur.supprime` et
 * `paiements.versement.reussi/echoue`, `paiements.prime.reussi/echoue` par des consommateurs JetStream durables. Tout est retenté en
 * arrière-plan tant que NATS ou les flux de ces services manquent.
 */
@Injectable()
export class AbonnementsNats implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Abonnements');
  private abonnements: Subscription[] = [];
  private messages: ConsumerMessages[] = [];
  private minuteries: NodeJS.Timeout[] = [];
  private arret = false;

  constructor(
    private readonly nats: ConnexionNats,
    private readonly repondeur: RepondeurRequetes,
    private readonly courses: CoursesService,
    private readonly ponctualite: PonctualiteService,
  ) {}

  onApplicationBootstrap() {
    void this.reessayer('requêtes internes', () => this.repondre());
    void this.reessayer('consommateur des commandes', () =>
      this.consommer(FLUX.COMMANDES, 'livraisons-commandes', SUJETS_COMMANDES, (e) =>
        traiterEvenementCommande(this.courses, e, this.ponctualite),
      ),
    );
    void this.reessayer('consommateur des comptes supprimés', () =>
      this.consommer(FLUX.COMPTES, 'livraisons-comptes', SUJETS_COMPTE, (e) =>
        this.courses.surCompteSupprime(e as Evenement<'comptes.utilisateur.supprime'>),
      ),
    );
    void this.reessayer('consommateur des versements', () =>
      this.consommer(FLUX.PAIEMENTS, 'livraisons-versements', SUJETS_VERSEMENTS, (e) =>
        this.courses.surVersement(e as Evenement<'paiements.versement.reussi'>),
      ),
    );
    void this.reessayer('consommateur des primes', () =>
      this.consommer(FLUX.PAIEMENTS, 'livraisons-primes', SUJETS_PRIMES, (e) =>
        this.ponctualite.surPrime(e as Evenement<'paiements.prime.reussi'>),
      ),
    );
  }

  async onApplicationShutdown() {
    this.arret = true;
    this.minuteries.forEach(clearTimeout);
    this.abonnements.forEach((a) => a.unsubscribe());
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
    servir('livraisons.livreur.compte', (d) => this.repondeur.compteLivreur(d));
    await nc.flush();
  }

  /** Consommateur durable sur un flux publié par un autre service ; retenté tant que le flux manque. */
  private async consommer(
    flux: (typeof FLUX)[keyof typeof FLUX],
    durable: string,
    sujets: readonly string[],
    traiter: (e: Evenement) => Promise<unknown>,
  ) {
    const nc = await this.nats.obtenir();
    const jsm = await jetstreamManager(nc);
    await jsm.streams.info(flux);
    try {
      const { config } = await jsm.consumers.info(flux, durable);
      // Consommateur créé par une version précédente : on lui ajoute les nouveaux sujets.
      const actuels = config.filter_subjects ?? [config.filter_subject];
      if (sujets.some((s) => !actuels.includes(s)))
        await jsm.consumers.update(flux, durable, { filter_subjects: [...sujets] });
    } catch {
      await jsm.consumers.add(flux, {
        durable_name: durable,
        ack_policy: AckPolicy.Explicit,
        deliver_policy: DeliverPolicy.All,
        filter_subjects: [...sujets],
      });
    }
    const consommateur = await jetstream(nc).consumers.get(flux, durable);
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
        try {
          await traiter(e);
          m.ack();
        } catch (err) {
          this.logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
          m.nak(REESSAI_MS);
        }
      }
    })();
  }
}
