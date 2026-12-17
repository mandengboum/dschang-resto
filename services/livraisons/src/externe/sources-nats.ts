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
import type { InfosLivraison, Lecture, Sources } from './sources.js';

const INDISPONIBLE = { ok: false, raison: 'indisponible' } as const;
const INTROUVABLE = { ok: false, raison: 'introuvable' } as const;

@Injectable()
export class SourcesNats implements Sources {
  constructor(private readonly nats: ConnexionNats) {}

  /** Délai dépassé ou NATS absent : `null`. */
  private async requete<S extends SujetRequete>(
    sujet: S,
    donnees: RequetesInternes[S]['requete'],
  ): Promise<ReponseInterne<S> | null> {
    try {
      const nc = await this.nats.obtenir();
      const msg = await nc.request(sujet, JSON.stringify(donnees), { timeout: DELAI_REQUETE_MS });
      return msg.json<ReponseInterne<S>>();
    } catch {
      return null;
    }
  }

  async estProprietaire(restaurantId: string, utilisateurId: string): Promise<boolean> {
    const r = await this.requete('restaurants.restaurant.proprietaire', {
      restaurantId,
      utilisateurId,
    });
    if (r && !estErreurInterne(r)) return r.proprietaire;
    if (r && r.erreur.code === 'RESTAURANT_INTROUVABLE') return false;
    throw new ErreurMetier('SERVICE_INDISPONIBLE', {
      requete: 'restaurants.restaurant.proprietaire',
    });
  }

  async nomRestaurant(restaurantId: string): Promise<Lecture<string>> {
    const r = await this.requete('restaurants.restaurant.resume', { restaurantId });
    if (!r) return INDISPONIBLE;
    if (!estErreurInterne(r)) return { ok: true, valeur: r.nom };
    return r.erreur.code === 'RESTAURANT_INTROUVABLE' ? INTROUVABLE : INDISPONIBLE;
  }

  async ajouterRoleLivreur(
    demande: { utilisateurId: string } | { telephone: string; nom: string },
  ): Promise<{ utilisateurId: string; cree: boolean }> {
    const r = await this.requete('comptes.utilisateur.ajouter_role', {
      role: 'livreur',
      ...demande,
    });
    if (r && !estErreurInterne(r)) return r;
    throw new ErreurMetier('SERVICE_INDISPONIBLE', {
      requete: 'comptes.utilisateur.ajouter_role',
      ...(r ? { code: r.erreur.code } : {}),
    });
  }

  async livraisonCommande(commandeId: string): Promise<Lecture<InfosLivraison>> {
    const r = await this.requete('commandes.commande.livraison', { commandeId });
    if (!r) return INDISPONIBLE;
    if (!estErreurInterne(r)) return { ok: true, valeur: r };
    return r.erreur.code === 'COMMANDE_INTROUVABLE' ? INTROUVABLE : INDISPONIBLE;
  }
}
