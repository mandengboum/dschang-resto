import {
  Inject,
  Injectable,
  Logger,
  type OnApplicationBootstrap,
  type OnModuleDestroy,
} from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import {
  AckPolicy,
  DeliverPolicy,
  jetstream,
  jetstreamManager,
  type ConsumerMessages,
} from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { BASE, type Base } from '../base/base.js';
import { RestaurantsService } from '../restaurants/restaurants.service.js';
import { repondre, SUJETS_REQUETES } from './requetes-internes.js';

export const CONFIG_NATS = Symbol('CONFIG_NATS');

/** Consommateur durable de Restaurants sur le flux AVIS. */
export const CONSOMMATEUR_AVIS = 'restaurants-notes';
export const SUJETS_AVIS = ['avis.avis.publie', 'avis.avis.masque'] as const;

/** Consommateur durable de Restaurants sur le flux COMPTES. */
export const CONSOMMATEUR_COMPTES = 'restaurants-comptes';
export const SUJETS_COMPTE = ['comptes.utilisateur.supprime'] as const;

export interface ConfigNats {
  /** Sans URL : ni requêtes internes, ni publication, ni consommation (tests sans NATS). */
  url?: string;
  /**
   * Espace de test : préfixe tous les sujets (`<espace>.restaurants.…`) et suffixe les noms de flux
   * et de consommateur, pour ne jamais toucher aux flux réels partagés en CI. Vide en production.
   */
  espace?: string;
  /** Délai entre deux tentatives d'abonnement au flux AVIS. */
  reessaiAvisMs: number;
}

/** Noms effectifs (sujets, flux, consommateur) selon l'espace. */
export function nommage(espace?: string) {
  const suffixe = espace ? `_${espace.toUpperCase().replace(/[^A-Z0-9]/g, '_')}` : '';
  return {
    sujet: (s: string) => (espace ? `${espace}.${s}` : s),
    fluxRestaurants: `${FLUX.RESTAURANTS}${suffixe}`,
    fluxAvis: `${FLUX.AVIS}${suffixe}`,
    consommateurAvis: `${CONSOMMATEUR_AVIS}${suffixe.toLowerCase().replace(/_/g, '-')}`,
    fluxComptes: `${FLUX.COMPTES}${suffixe}`,
    consommateurComptes: `${CONSOMMATEUR_COMPTES}${suffixe.toLowerCase().replace(/_/g, '-')}`,
  };
}

/**
 * Connexion NATS : crée au démarrage le flux RESTAURANTS (sujets exacts, jamais `restaurants.>`),
 * répond aux requêtes internes, publie l'outbox et consomme les notes du flux AVIS et les comptes
 * supprimés du flux COMPTES.
 */
@Injectable()
export class BusNats implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('NATS');
  private nc?: NatsConnection;
  private minuterie?: NodeJS.Timeout;
  private enCours = false;
  private messages: ConsumerMessages[] = [];
  private readonly reessais = new Set<NodeJS.Timeout>();
  private arrete = false;
  private readonly noms: ReturnType<typeof nommage>;

  constructor(
    @Inject(BASE) private readonly base: Base,
    @Inject(RestaurantsService) private readonly service: RestaurantsService,
    @Inject(CONFIG_NATS) private readonly config: ConfigNats,
  ) {
    this.noms = nommage(config.espace);
  }

  async onApplicationBootstrap() {
    if (!this.config.url) {
      this.logger.warn('NATS_URL absent : requêtes internes et publication désactivées.');
      return;
    }
    this.nc = await connect({
      servers: this.config.url,
      name: 'restaurants',
      maxReconnectAttempts: -1,
    });
    await this.declarerFlux();
    for (const sujet of SUJETS_REQUETES) {
      this.nc.subscribe(this.noms.sujet(sujet), {
        queue: 'restaurants',
        callback: (err, msg) => {
          if (err) return this.logger.warn(`${sujet} : ${err.message}`);
          let corps: unknown;
          try {
            corps = msg.json();
          } catch {
            corps = null;
          }
          void repondre(this.service, sujet, corps).then((r) => msg.respond(JSON.stringify(r)));
        },
      });
    }
    this.minuterie = setInterval(() => void this.publierOutbox(), 500);
    void this.consommer(this.noms.fluxAvis, this.noms.consommateurAvis, SUJETS_AVIS, (e) =>
      this.service.appliquerNoteAvis(e as Evenement<'avis.avis.publie' | 'avis.avis.masque'>),
    );
    void this.consommer(this.noms.fluxComptes, this.noms.consommateurComptes, SUJETS_COMPTE, (e) =>
      this.service.surCompteSupprime(e as Evenement<'comptes.utilisateur.supprime'>),
    );
    this.logger.log('Connecté à NATS.');
  }

  private async declarerFlux() {
    const jsm = await jetstreamManager(this.nc!);
    const nom = this.noms.fluxRestaurants;
    const subjects = sujetsDuFlux(FLUX.RESTAURANTS).map(this.noms.sujet);
    try {
      const info = await jsm.streams.info(nom);
      const manquants = subjects.filter((s) => !info.config.subjects?.includes(s));
      if (manquants.length)
        await jsm.streams.update(nom, {
          subjects: [...(info.config.subjects ?? []), ...manquants],
        });
    } catch {
      await jsm.streams.add({ name: nom, subjects });
    }
  }

  /**
   * Consommateur durable sur un flux créé par un autre service ; tant qu'il n'existe pas, on
   * réessaie (sans bloquer le démarrage). `traiter` renvoie ce qui a été fait, pour les journaux.
   */
  private async consommer(
    flux: string,
    durable: string,
    sujets: readonly string[],
    traiter: (e: Evenement) => Promise<string>,
  ): Promise<void> {
    if (this.arrete || !this.nc) return;
    let messages: ConsumerMessages;
    try {
      const jsm = await jetstreamManager(this.nc);
      await jsm.streams.info(flux);
      try {
        await jsm.consumers.info(flux, durable);
      } catch {
        await jsm.consumers.add(flux, {
          durable_name: durable,
          ack_policy: AckPolicy.Explicit,
          deliver_policy: DeliverPolicy.All,
          filter_subjects: sujets.map(this.noms.sujet),
        });
      }
      const consommateur = await jetstream(this.nc).consumers.get(flux, durable);
      messages = await consommateur.consume();
      this.messages.push(messages);
      this.logger.log(`Consommateur ${durable} actif sur ${flux}.`);
    } catch (e) {
      if (this.arrete) return;
      this.logger.warn(
        `Flux ${flux} indisponible (${(e as Error).message}) ; nouvel essai dans ${this.config.reessaiAvisMs} ms`,
      );
      const reessai = setTimeout(() => {
        this.reessais.delete(reessai);
        void this.consommer(flux, durable, sujets, traiter);
      }, this.config.reessaiAvisMs);
      reessai.unref();
      this.reessais.add(reessai);
      return;
    }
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
        const r = await traiter(e);
        if (r !== 'applique') this.logger.log(`${m.subject} ${e.id} : ${r}`);
        m.ack();
      } catch (err) {
        if ((err as { code?: string }).code === 'EVENEMENT_INVALIDE') {
          this.logger.warn(`${m.subject} : événement invalide, écarté`);
          m.term();
        } else {
          this.logger.warn(`${m.subject} : ${(err as Error).message} ; renvoi plus tard`);
          m.nak(this.config.reessaiAvisMs);
        }
      }
    }
  }

  /** Publie les événements en attente ; l'id de l'enveloppe sert de Nats-Msg-Id (dédoublonnage). */
  async publierOutbox() {
    if (!this.nc || this.enCours) return;
    this.enCours = true;
    try {
      const js = jetstream(this.nc);
      await this.base.transaction(async (c) => {
        const { rows } = await c.query<{ id: string; sujet: string; enveloppe: unknown }>(
          `SELECT id, sujet, enveloppe FROM outbox WHERE publie_le IS NULL
           ORDER BY cree_le LIMIT 100 FOR UPDATE SKIP LOCKED`,
        );
        for (const r of rows) {
          await js.publish(this.noms.sujet(r.sujet), JSON.stringify(r.enveloppe), { msgID: r.id });
          await c.query('UPDATE outbox SET publie_le = now() WHERE id = $1', [r.id]);
        }
      });
    } catch (e) {
      this.logger.warn(`Publication de l'outbox : ${(e as Error).message}`);
    } finally {
      this.enCours = false;
    }
  }

  async onModuleDestroy() {
    this.arrete = true;
    if (this.minuterie) clearInterval(this.minuterie);
    this.reessais.forEach(clearTimeout);
    await Promise.all(this.messages.map((m) => m.close().catch(() => undefined)));
    await this.nc?.drain().catch(() => undefined);
  }
}
