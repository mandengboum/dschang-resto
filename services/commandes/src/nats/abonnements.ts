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
import { SUJETS_COMPTE, TraitementSuppressions } from '../comptes/traitement-suppressions.js';
import {
  SUJETS_COURSE,
  SUJETS_RECLAMATION,
  TraitementCourses,
  type EvenementCourse,
  type EvenementReclamation,
} from '../livraisons/traitement-courses.js';
import {
  SUJETS_PAIEMENT,
  TraitementPaiements,
  type EvenementPaiement,
} from '../paiements/traitement-paiements.js';
import { ConnexionNats } from './connexion.js';
import { RepondeurRequetes } from './repondeur.js';

const REESSAI_MS = 5_000;

/**
 * Branche Commandes sur NATS : répond aux requêtes internes (`commandes.commande.lire`, `.montant`,
 * `commandes.client.a_commande`, `commandes.commande.livraison`, `commandes.utilisateur.en_cours`) et
 * consomme, par des consommateurs JetStream durables, `paiements.paiement.reussi/echoue/rembourse`,
 * `livraisons.course.statut_change`, `livraisons.reclamation.tranchee` et `comptes.utilisateur.supprime`.
 * Tout est retenté en arrière-plan tant que NATS ou les flux de ces services n'existent pas.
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
    private readonly paiements: TraitementPaiements,
    private readonly courses: TraitementCourses,
    private readonly suppressions: TraitementSuppressions,
  ) {}

  onApplicationBootstrap() {
    void this.reessayer('requêtes internes', () => this.repondre());
    void this.reessayer('consommateur des paiements', () =>
      this.consommer(FLUX.PAIEMENTS, 'commandes-paiements', SUJETS_PAIEMENT, (e) =>
        this.paiements.traiter(e as EvenementPaiement),
      ),
    );
    void this.reessayer('consommateur des courses', () =>
      this.consommer(FLUX.LIVRAISONS, 'commandes-courses', SUJETS_COURSE, (e) =>
        this.courses.traiter(e as EvenementCourse),
      ),
    );
    void this.reessayer('consommateur des réclamations', () =>
      this.consommer(FLUX.LIVRAISONS, 'commandes-reclamations', SUJETS_RECLAMATION, (e) =>
        this.courses.traiterReclamation(e as EvenementReclamation),
      ),
    );
    void this.reessayer('consommateur des comptes supprimés', () =>
      this.consommer(FLUX.COMPTES, 'commandes-comptes', SUJETS_COMPTE, (e) =>
        this.suppressions.traiter(e as Evenement<'comptes.utilisateur.supprime'>),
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
    servir('commandes.client.a_commande', (d) => this.repondeur.aCommande(d));
    servir('commandes.commande.livraison', (d) => this.repondeur.livraison(d));
    servir('commandes.utilisateur.en_cours', (d) => this.repondeur.enCours(d));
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
