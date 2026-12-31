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
import type { CommandeLue, CourseLue, ResumeRestaurant, SourcesExternes } from './sources.js';

const IMAGE_PLATEFORME =
  /^\/api\/v1\/images\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/i;
/** Limite d'envoi du service Restaurants. */
const TAILLE_MAX_IMAGE = 2 * 1024 * 1024;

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

  async lireImage(url: string): Promise<Buffer | null> {
    const imageId = IMAGE_PLATEFORME.exec(url)?.[1];
    if (!imageId) return null;
    try {
      const morceaux: Buffer[] = [];
      let lus = 0;
      let taille: number;
      do {
        const r = await this.requete('restaurants.image.lire', { imageId, debut: lus });
        if (estErreurInterne(r) || r.taille > TAILLE_MAX_IMAGE) return null;
        const morceau = Buffer.from(r.contenuBase64, 'base64');
        if (morceau.length === 0) return null;
        morceaux.push(morceau);
        lus += morceau.length;
        taille = r.taille;
      } while (lus < taille);
      return Buffer.concat(morceaux);
    } catch {
      return null;
    }
  }

  async lireCommande(commandeId: string): Promise<CommandeLue | null> {
    const r = await this.requete('commandes.commande.lire', { commandeId });
    if (!estErreurInterne(r)) return r as unknown as CommandeLue;
    if (r.erreur.code === 'COMMANDE_INTROUVABLE') return null;
    this.indisponible('commandes.commande.lire');
  }

  async lireCourse(courseId: string): Promise<CourseLue | null> {
    const r = await this.requete('livraisons.course.lire', { courseId });
    if (!estErreurInterne(r)) return r as unknown as CourseLue;
    if (r.erreur.code === 'COURSE_INTROUVABLE') return null;
    this.indisponible('livraisons.course.lire');
  }
}
