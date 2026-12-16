import { Injectable, Logger } from '@nestjs/common';
import { jetstream, jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { ConnexionNats } from '../restaurants/nats.js';
import type { Publicateur } from './publicateur.js';

export const SUJETS_RESERVATIONS = sujetsDuFlux(FLUX.RESERVATIONS);

@Injectable()
export class PublicateurJetStream implements Publicateur {
  private readonly logger = new Logger('JetStream');
  private fluxPret?: Promise<void>;

  constructor(private readonly nats: ConnexionNats) {}

  /**
   * Crée le flux RESERVATIONS s'il n'existe pas, avec ses sujets exacts (jamais de joker).
   * S'il existe avec d'autres sujets, les remet à la liste du contrat.
   */
  preparer(): Promise<void> {
    this.fluxPret ??= (async () => {
      const jsm = await jetstreamManager(await this.nats.obtenir());
      const sujets = [...SUJETS_RESERVATIONS];
      let existants: string[] | undefined;
      try {
        existants = (await jsm.streams.info(FLUX.RESERVATIONS)).config.subjects ?? [];
      } catch {
        existants = undefined;
      }
      if (existants === undefined) {
        await jsm.streams.add({ name: FLUX.RESERVATIONS, subjects: sujets });
        this.logger.log(`Flux ${FLUX.RESERVATIONS} créé (${sujets.join(', ')})`);
      } else if ([...existants].sort().join() !== [...sujets].sort().join()) {
        await jsm.streams.update(FLUX.RESERVATIONS, { subjects: sujets });
        this.logger.warn(`Sujets du flux ${FLUX.RESERVATIONS} remis à : ${sujets.join(', ')}`);
      }
    })().catch((e) => {
      this.fluxPret = undefined;
      throw e;
    });
    return this.fluxPret;
  }

  async publier(evenement: Evenement): Promise<void> {
    await this.preparer();
    const js = jetstream(await this.nats.obtenir());
    await js.publish(evenement.sujet, JSON.stringify(evenement), { msgID: evenement.id });
  }
}
