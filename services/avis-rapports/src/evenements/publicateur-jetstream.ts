import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import { jetstream, jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { ConnexionNats } from '../nats/connexion.js';
import type { Publicateur } from './publicateur.js';

const REESSAI_MS = 5_000;

@Injectable()
export class PublicateurJetStream
  implements Publicateur, OnApplicationBootstrap, OnApplicationShutdown
{
  private readonly logger = new Logger('JetStream');
  private fluxPret?: Promise<void>;
  private minuterie?: NodeJS.Timeout;

  constructor(private readonly nats: ConnexionNats) {}

  /**
   * Le flux est créé dès le démarrage (décision de contrat du 15/12) : Restaurants peut créer son
   * consommateur avant le tout premier avis. Sans NATS, on retente en arrière-plan.
   */
  onApplicationBootstrap() {
    const essayer = () =>
      this.assurerFlux().catch((e: Error) => {
        this.logger.warn(`Flux ${FLUX.AVIS} : ${e.message} ; nouvel essai dans 5 s`);
        this.minuterie = setTimeout(essayer, REESSAI_MS);
        this.minuterie.unref();
      });
    void essayer();
  }

  onApplicationShutdown() {
    clearTimeout(this.minuterie);
  }

  /** Crée le flux AVIS s'il n'existe pas, avec ses sujets exacts (jamais `avis.>`). */
  private assurerFlux(): Promise<void> {
    this.fluxPret ??= (async () => {
      const jsm = await jetstreamManager(await this.nats.obtenir());
      const sujets = sujetsDuFlux(FLUX.AVIS);
      let existants: string[] | undefined;
      try {
        existants = (await jsm.streams.info(FLUX.AVIS)).config.subjects ?? [];
      } catch {
        await jsm.streams.add({ name: FLUX.AVIS, subjects: [...sujets] });
        this.logger.log(`Flux ${FLUX.AVIS} créé (${sujets.join(', ')})`);
        return;
      }
      // Sujets ajoutés aux contrats, ou joker posé à la main : le flux reprend les sujets exacts.
      if (sujets.length !== existants.length || sujets.some((s) => !existants.includes(s))) {
        await jsm.streams.update(FLUX.AVIS, { subjects: [...sujets] });
        this.logger.log(`Flux ${FLUX.AVIS} mis à jour (${sujets.join(', ')})`);
      }
    })().catch((e) => {
      this.fluxPret = undefined;
      throw e;
    });
    return this.fluxPret;
  }

  async publier(evenement: Evenement): Promise<void> {
    await this.assurerFlux();
    const js = jetstream(await this.nats.obtenir());
    await js.publish(evenement.sujet, JSON.stringify(evenement), { msgID: evenement.id });
  }
}
