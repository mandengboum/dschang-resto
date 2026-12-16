import { Injectable, Logger } from '@nestjs/common';
import { jetstream, jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { ConnexionNats } from '../restaurants/nats.js';
import type { Publicateur } from './publicateur.js';

@Injectable()
export class PublicateurJetStream implements Publicateur {
  private readonly logger = new Logger('JetStream');
  private fluxPret?: Promise<void>;

  constructor(private readonly nats: ConnexionNats) {}

  /** Crée le flux RESERVATIONS s'il n'existe pas, avec ses sujets exacts (jamais de joker). */
  private assurerFlux(): Promise<void> {
    this.fluxPret ??= (async () => {
      const jsm = await jetstreamManager(await this.nats.obtenir());
      const sujets = sujetsDuFlux(FLUX.RESERVATIONS);
      try {
        await jsm.streams.info(FLUX.RESERVATIONS);
      } catch {
        await jsm.streams.add({ name: FLUX.RESERVATIONS, subjects: [...sujets] });
        this.logger.log(`Flux ${FLUX.RESERVATIONS} créé (${sujets.join(', ')})`);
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
