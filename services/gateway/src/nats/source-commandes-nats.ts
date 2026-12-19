import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { DeliverPolicy, jetstream } from '@nats-io/jetstream';
import {
  DELAI_REQUETE_MS,
  estErreurInterne,
  FLUX,
  sujetsDuFlux,
  type Evenement,
  type ReponseInterne,
  type RequetesInternes,
  type SujetRequete,
} from '@resto/contracts';

import type { FluxSuivi, SourceCommandes } from '../flux/source-commandes.js';

// Sujets d'événements exacts (règle 10 : pas de joker, qui capterait les requêtes internes).
const SUJETS = {
  COMMANDES: sujetsDuFlux(FLUX.COMMANDES),
  LIVRAISONS: sujetsDuFlux(FLUX.LIVRAISONS),
};

@Injectable()
export class SourceCommandesNats implements SourceCommandes, OnModuleDestroy {
  private readonly logger = new Logger('NATS');
  private connexion?: Promise<NatsConnection>;

  private nc(): Promise<NatsConnection> {
    this.connexion ??= connect({
      servers: process.env.NATS_URL ?? 'nats://localhost:4222',
      name: 'passerelle',
      maxReconnectAttempts: -1,
    }).catch((e) => {
      this.connexion = undefined;
      throw e;
    });
    return this.connexion;
  }

  private async requete<S extends SujetRequete>(
    sujet: S,
    donnees: RequetesInternes[S]['requete'],
  ): Promise<ReponseInterne<S>> {
    const nc = await this.nc();
    const msg = await nc.request(sujet, JSON.stringify(donnees), { timeout: DELAI_REQUETE_MS });
    return msg.json();
  }

  async lire(commandeId: string) {
    const r = await this.requete('commandes.commande.lire', { commandeId });
    if (!estErreurInterne(r)) return r;
    if (r.erreur.code === 'COMMANDE_INTROUVABLE') return null;
    throw new Error(`commandes.commande.lire : ${r.erreur.code}`);
  }

  async estProprietaire(restaurantId: string, utilisateurId: string) {
    const r = await this.requete('restaurants.restaurant.proprietaire', {
      restaurantId,
      utilisateurId,
    });
    if (estErreurInterne(r)) {
      if (r.erreur.code === 'RESTAURANT_INTROUVABLE') return false;
      throw new Error(`restaurants.restaurant.proprietaire : ${r.erreur.code}`);
    }
    return r.proprietaire;
  }

  async lireCourse(courseId: string) {
    const r = await this.requete('livraisons.course.lire', { courseId });
    if (!estErreurInterne(r)) return r;
    if (r.erreur.code === 'COURSE_INTROUVABLE') return null;
    throw new Error(`livraisons.course.lire : ${r.erreur.code}`);
  }

  async suivre(
    flux: FluxSuivi,
    depuisSequence: number | undefined,
    surEvenement: (sequence: number, evenement: Evenement) => void,
  ) {
    const js = jetstream(await this.nc());
    const consommateur = await js.consumers.get(FLUX[flux], {
      filter_subjects: [...SUJETS[flux]],
      ...(depuisSequence
        ? { deliver_policy: DeliverPolicy.StartSequence, opt_start_seq: depuisSequence }
        : { deliver_policy: DeliverPolicy.New }),
    });
    const messages = await consommateur.consume();
    void (async () => {
      for await (const m of messages) {
        try {
          surEvenement(m.seq, m.json<Evenement>());
        } catch (e) {
          this.logger.warn(`Événement illisible (${m.subject}) : ${(e as Error).message}`);
        }
      }
    })();
    return async () => {
      await messages.close();
    };
  }

  async onModuleDestroy() {
    if (this.connexion) await (await this.connexion.catch(() => undefined))?.drain();
  }
}
