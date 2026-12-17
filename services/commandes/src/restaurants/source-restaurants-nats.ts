import { Injectable } from '@nestjs/common';
import {
  DELAI_REQUETE_MS,
  estErreurInterne,
  type ReponseInterne,
  type RequetesInternes,
  type SujetRequete,
} from '@resto/contracts';
import type { Carte } from '../domaine/prix.js';
import { ErreurMetier } from '../http/erreurs.js';
import { ConnexionNats } from '../nats/connexion.js';
import type { SourceRestaurants } from './source-restaurants.js';

@Injectable()
export class SourceRestaurantsNats implements SourceRestaurants {
  constructor(private readonly nats: ConnexionNats) {}

  /** Délai dépassé ou NATS absent : 503 `SERVICE_INDISPONIBLE` (règle commune). */
  private async requete<S extends SujetRequete>(
    sujet: S,
    donnees: RequetesInternes[S]['requete'],
  ): Promise<ReponseInterne<S>> {
    try {
      const nc = await this.nats.obtenir();
      const msg = await nc.request(sujet, JSON.stringify(donnees), { timeout: DELAI_REQUETE_MS });
      return msg.json<ReponseInterne<S>>();
    } catch {
      throw new ErreurMetier('SERVICE_INDISPONIBLE', { requete: sujet });
    }
  }

  async verifierCarte(restaurantId: string, platIds: string[]): Promise<Carte | null> {
    const r = await this.requete('restaurants.carte.verifier', { restaurantId, platIds });
    if (!estErreurInterne(r)) return r;
    if (r.erreur.code === 'RESTAURANT_INTROUVABLE') return null;
    throw new ErreurMetier('SERVICE_INDISPONIBLE', { requete: 'restaurants.carte.verifier' });
  }

  async estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean> {
    const r = await this.requete('restaurants.restaurant.proprietaire', {
      restaurantId,
      utilisateurId,
    });
    if (!estErreurInterne(r)) return r.proprietaire;
    if (r.erreur.code === 'RESTAURANT_INTROUVABLE') return false;
    throw new ErreurMetier('SERVICE_INDISPONIBLE', {
      requete: 'restaurants.restaurant.proprietaire',
    });
  }
}
