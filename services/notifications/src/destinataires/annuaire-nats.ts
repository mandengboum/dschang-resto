import { Injectable } from '@nestjs/common';
import {
  DELAI_REQUETE_MS,
  estErreurInterne,
  type ReponseInterne,
  type RequetesInternes,
  type SujetRequete,
} from '@resto/contracts';
import { ConnexionNats } from '../nats/connexion.js';
import type { Annuaire } from './annuaire.js';

/** Requêtes `comptes.utilisateur.contact` et `restaurants.restaurant.resume` (délai 2 s). */
@Injectable()
export class AnnuaireNats implements Annuaire {
  constructor(private readonly nats: ConnexionNats) {}

  private async requete<S extends SujetRequete>(
    sujet: S,
    donnees: RequetesInternes[S]['requete'],
  ): Promise<ReponseInterne<S>> {
    const nc = await this.nats.obtenir();
    const msg = await nc.request(sujet, JSON.stringify(donnees), { timeout: DELAI_REQUETE_MS });
    return msg.json<ReponseInterne<S>>();
  }

  async langue(utilisateurId: string) {
    const r = await this.requete('comptes.utilisateur.contact', { utilisateurId });
    // Utilisateur inconnu ou autre erreur de Comptes : langue de secours.
    return estErreurInterne(r) ? null : r.langue;
  }

  async restaurant(restaurantId: string) {
    const r = await this.requete('restaurants.restaurant.resume', { restaurantId });
    if (!estErreurInterne(r)) return { nom: r.nom, proprietaireId: r.proprietaireId };
    if (r.erreur.code === 'RESTAURANT_INTROUVABLE') return null;
    throw new Error(`restaurants.restaurant.resume : ${r.erreur.code}`);
  }
}
