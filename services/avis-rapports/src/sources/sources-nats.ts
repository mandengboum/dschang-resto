import { Injectable } from '@nestjs/common';
import {
  DELAI_REQUETE_MS,
  estErreurInterne,
  type ReponseInterne,
  type RequetesInternes,
  type SujetRequete,
} from '@resto/contracts';
import { ErreurMetier } from '../http/erreurs.js';
import { ConnexionNats } from '../nats/connexion.js';
import type { CommandeLue, ResumeRestaurant, SourcesExternes } from './sources.js';

@Injectable()
export class SourcesNats implements SourcesExternes {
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

  private indisponible(sujet: SujetRequete): never {
    throw new ErreurMetier('SERVICE_INDISPONIBLE', { requete: sujet });
  }

  async aCommandeTerminee(clientId: string, restaurantId: string): Promise<boolean> {
    const r = await this.requete('commandes.client.a_commande', { clientId, restaurantId });
    if (estErreurInterne(r)) this.indisponible('commandes.client.a_commande');
    return r.commandeTerminee === true;
  }

  async nomUtilisateur(utilisateurId: string): Promise<string | undefined> {
    try {
      const r = await this.requete('comptes.utilisateur.contact', { utilisateurId });
      return estErreurInterne(r) ? undefined : r.nom;
    } catch {
      return undefined;
    }
  }

  async estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean> {
    const r = await this.requete('restaurants.restaurant.proprietaire', {
      restaurantId,
      utilisateurId,
    });
    if (!estErreurInterne(r)) return r.proprietaire;
    if (r.erreur.code === 'RESTAURANT_INTROUVABLE') return false;
    this.indisponible('restaurants.restaurant.proprietaire');
  }

  async resumeRestaurant(restaurantId: string): Promise<ResumeRestaurant | null> {
    const r = await this.requete('restaurants.restaurant.resume', { restaurantId });
    if (!estErreurInterne(r)) return r;
    if (r.erreur.code === 'RESTAURANT_INTROUVABLE') return null;
    this.indisponible('restaurants.restaurant.resume');
  }

  async lireCommande(commandeId: string): Promise<CommandeLue | null> {
    const r = await this.requete('commandes.commande.lire', { commandeId });
    if (!estErreurInterne(r)) return r as unknown as CommandeLue;
    if (r.erreur.code === 'COMMANDE_INTROUVABLE') return null;
    this.indisponible('commandes.commande.lire');
  }
}
