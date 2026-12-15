import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { DeliverPolicy, jetstream } from '@nats-io/jetstream';
import {
  DELAI_REQUETE_MS,
  FLUX,
  SUJETS,
  type Evenement,
  type RequetesInternes,
} from '@resto/contracts';

// Sujets d'événements exacts : `commandes.commande.>` attraperait aussi les requêtes
// `commandes.commande.lire` et `commandes.commande.montant`.
const SUJETS_COMMANDES = SUJETS.filter((s) => s.startsWith('commandes.commande.'));
import type { SourceCommandes } from '../flux/source-commandes.js';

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

  private async requete<S extends keyof RequetesInternes>(
    sujet: S,
    donnees: RequetesInternes[S]['requete'],
  ): Promise<RequetesInternes[S]['reponse']> {
    const nc = await this.nc();
    const msg = await nc.request(sujet, JSON.stringify(donnees), { timeout: DELAI_REQUETE_MS });
    return msg.json();
  }

  async lire(commandeId: string) {
    const commande = await this.requete('commandes.commande.lire', { commandeId });
    return commande && 'id' in commande ? commande : null;
  }

  async estProprietaire(restaurantId: string, utilisateurId: string) {
    const r = await this.requete('restaurants.restaurant.proprietaire', {
      restaurantId,
      utilisateurId,
    });
    return r.proprietaire;
  }

  async suivre(
    depuisSequence: number | undefined,
    surEvenement: (sequence: number, evenement: Evenement) => void,
  ) {
    const js = jetstream(await this.nc());
    const consommateur = await js.consumers.get(FLUX.COMMANDES, {
      filter_subjects: [...SUJETS_COMMANDES],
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
