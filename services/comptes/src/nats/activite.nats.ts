import { Injectable, OnModuleDestroy } from '@nestjs/common';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import {
  DELAI_REQUETE_MS,
  estErreurInterne,
  type ReponseInterne,
  type RequetesInternes,
} from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import type { ActiviteUtilisateur } from '../domaine/modele.js';

type Sujet = 'commandes.utilisateur.en_cours' | 'restaurants.utilisateur.restaurants';

/** Interroge Restaurants et Commandes avant une suppression ; sans réponse, 503 et rien n'est supprimé. */
@Injectable()
export class ActiviteUtilisateurNats implements ActiviteUtilisateur, OnModuleDestroy {
  private connexion?: Promise<NatsConnection>;

  private obtenir(): Promise<NatsConnection> {
    this.connexion ??= connect({
      servers: process.env.NATS_URL ?? 'nats://localhost:4222',
      name: 'comptes-activite',
      maxReconnectAttempts: -1,
    }).catch((e: Error) => {
      this.connexion = undefined;
      throw e;
    });
    return this.connexion;
  }

  private async requete<S extends Sujet>(
    sujet: S,
    donnees: RequetesInternes[S]['requete'],
  ): Promise<RequetesInternes[S]['reponse']> {
    let r: ReponseInterne<S>;
    try {
      const nc = await this.obtenir();
      const msg = await nc.request(sujet, JSON.stringify(donnees), { timeout: DELAI_REQUETE_MS });
      r = msg.json<ReponseInterne<S>>();
    } catch {
      throw new ErreurMetier('SERVICE_INDISPONIBLE', { requete: sujet });
    }
    if (estErreurInterne(r)) throw new ErreurMetier('SERVICE_INDISPONIBLE', { requete: sujet });
    return r;
  }

  async restaurantsDe(utilisateurId: string) {
    return (await this.requete('restaurants.utilisateur.restaurants', { utilisateurId }))
      .restaurantIds;
  }

  async commandesEnCours(utilisateurId: string, restaurantIds: string[]) {
    return (await this.requete('commandes.utilisateur.en_cours', { utilisateurId, restaurantIds }))
      .enCours;
  }

  async onModuleDestroy() {
    if (this.connexion) await (await this.connexion.catch(() => undefined))?.drain();
  }
}
