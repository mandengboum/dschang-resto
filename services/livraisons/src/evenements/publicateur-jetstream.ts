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
   * Le flux est créé dès le démarrage (décision de contrat du 15/12) : la passerelle peut ouvrir
   * un flux SSE avant la toute première course. Sans NATS, on retente en arrière-plan.
   */
  onApplicationBootstrap() {
    const essayer = () =>
      this.assurerFlux().catch((e: Error) => {
        this.logger.warn(`Flux ${FLUX.LIVRAISONS} : ${e.message} ; nouvel essai dans 5 s`);
        this.minuterie = setTimeout(essayer, REESSAI_MS);
        this.minuterie.unref();
      });
    void essayer();
  }

  onApplicationShutdown() {
    clearTimeout(this.minuterie);
  }

  /** Crée le flux LIVRAISONS s'il n'existe pas, avec ses sujets exacts (jamais `livraisons.>`). */
  private assurerFlux(): Promise<void> {
    this.fluxPret ??= (async () => {
      const jsm = await jetstreamManager(await this.nats.obtenir());
      const sujets = sujetsDuFlux(FLUX.LIVRAISONS);
      let existants: string[] | undefined;
      try {
        existants = (await jsm.streams.info(FLUX.LIVRAISONS)).config.subjects ?? [];
      } catch {
        await jsm.streams.add({ name: FLUX.LIVRAISONS, subjects: [...sujets] });
        this.logger.log(`Flux ${FLUX.LIVRAISONS} créé (${sujets.join(', ')})`);
        return;
      }
      // Sujets ajoutés aux contrats, ou flux déclaré avec un joker : on remet les sujets exacts.
      if ([...existants].sort().join(',') !== [...sujets].sort().join(',')) {
        await jsm.streams.update(FLUX.LIVRAISONS, { subjects: [...sujets] });
        this.logger.log(`Flux ${FLUX.LIVRAISONS} mis à jour (${sujets.join(', ')})`);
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
