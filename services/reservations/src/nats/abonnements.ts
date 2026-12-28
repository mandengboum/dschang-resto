import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import {
  AckPolicy,
  DeliverPolicy,
  jetstream,
  jetstreamManager,
  type ConsumerMessages,
} from '@nats-io/jetstream';
import type { Subscription } from '@nats-io/nats-core';
import {
  FLUX,
  type Evenement,
  type ReponseInterne,
  type RequetesInternes,
  type SujetEvenement,
} from '@resto/contracts';
import { estUuid } from '../http/validation.js';
import {
  ReservationsService,
  type EvenementPaiementReservation,
} from '../reservations/reservations.service.js';
import { ConnexionNats } from '../restaurants/nats.js';

export const SUJETS_COMPTE = ['comptes.utilisateur.supprime'] as const;
export const SUJETS_PAIEMENT = [
  'paiements.reservation.initie',
  'paiements.reservation.reussi',
  'paiements.reservation.echoue',
  'paiements.reservation.rembourse',
] as const;
const REESSAI_MS = 5_000;

/**
 * Branche Réservations sur NATS : répond à `reservations.reservation.montant` (Paiements) et consomme,
 * par des consommateurs JetStream durables, `comptes.utilisateur.supprime` et `paiements.reservation.*`.
 * Tout est retenté en arrière-plan tant que NATS ou les flux des autres services manquent.
 */
@Injectable()
export class AbonnementsNats implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Abonnements');
  private abonnement?: Subscription;
  private readonly messages: ConsumerMessages[] = [];
  private readonly minuteries = new Set<NodeJS.Timeout>();
  private arret = false;

  constructor(
    private readonly nats: ConnexionNats,
    private readonly reservations: ReservationsService,
  ) {}

  onApplicationBootstrap() {
    void this.reessayer('requêtes internes', () => this.repondre());
    void this.reessayer('reservations-comptes', () =>
      this.consommer(FLUX.COMPTES, 'reservations-comptes', SUJETS_COMPTE, (e) =>
        this.reservations.surCompteSupprime(e as Evenement<'comptes.utilisateur.supprime'>),
      ),
    );
    void this.reessayer('reservations-paiements', () =>
      this.consommer(FLUX.PAIEMENTS, 'reservations-paiements', SUJETS_PAIEMENT, (e) =>
        this.reservations.surPaiement(e as EvenementPaiementReservation),
      ),
    );
  }

  async onApplicationShutdown() {
    this.arret = true;
    this.minuteries.forEach(clearTimeout);
    this.abonnement?.unsubscribe();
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
      const t = setTimeout(() => {
        this.minuteries.delete(t);
        void this.reessayer(nom, action);
      }, REESSAI_MS);
      t.unref();
      this.minuteries.add(t);
    }
  }

  private async montant(
    requete: Partial<RequetesInternes['reservations.reservation.montant']['requete']>,
  ): Promise<ReponseInterne<'reservations.reservation.montant'>> {
    if (!estUuid(requete?.reservationId) || !estUuid(requete?.clientId))
      return { erreur: { code: 'VALIDATION' } };
    return (
      (await this.reservations.montant(
        requete.reservationId.toLowerCase(),
        requete.clientId.toLowerCase(),
      )) ?? {
        erreur: { code: 'RESERVATION_INTROUVABLE' },
      }
    );
  }

  private async repondre(): Promise<void> {
    const nc = await this.nats.obtenir();
    // Groupe de file : plusieurs instances se partagent les requêtes.
    this.abonnement = nc.subscribe('reservations.reservation.montant', {
      queue: 'reservations',
      callback: (err, msg) => {
        if (err) return;
        void (async () => {
          let reponse: unknown;
          try {
            reponse = await this.montant(msg.json());
          } catch (e) {
            this.logger.warn(`${msg.subject} : ${(e as Error).message}`);
            reponse = { erreur: { code: 'ERREUR_INTERNE' } };
          }
          msg.respond(JSON.stringify(reponse));
        })();
      },
    });
    await nc.flush();
  }

  /** Le flux est créé par le service qui le publie ; tant qu'il manque, l'appelant réessaie. */
  private async consommer(
    flux: (typeof FLUX)[keyof typeof FLUX],
    durable: string,
    sujets: readonly SujetEvenement[],
    traiter: (e: Evenement) => Promise<unknown>,
  ): Promise<void> {
    const nc = await this.nats.obtenir();
    const jsm = await jetstreamManager(nc);
    await jsm.streams.info(flux);
    try {
      await jsm.consumers.info(flux, durable);
    } catch {
      await jsm.consumers.add(flux, {
        durable_name: durable,
        ack_policy: AckPolicy.Explicit,
        deliver_policy: DeliverPolicy.All,
        filter_subjects: [...sujets],
      });
    }
    const messages = await (await jetstream(nc).consumers.get(flux, durable)).consume();
    this.messages.push(messages);
    void (async () => {
      for await (const m of messages) {
        let e: Evenement;
        try {
          e = m.json();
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
