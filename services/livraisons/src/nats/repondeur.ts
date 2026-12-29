import { Injectable } from '@nestjs/common';
import type { ErreurInterne, ReponseInterne, RequetesInternes } from '@resto/contracts';
import { estUuid } from '../http/validation.js';
import { CoursesService } from '../metier/courses.service.js';
import { LivreursService } from '../metier/livreurs.service.js';

const INVALIDE: ErreurInterne = { erreur: { code: 'VALIDATION' } };

/** Réponses aux requêtes internes servies par Livraisons, indépendantes du transport NATS. */
@Injectable()
export class RepondeurRequetes {
  constructor(
    private readonly livreurs: LivreursService,
    private readonly courses: CoursesService,
  ) {}

  /** Commandes, Restaurants → Livraisons : livreurs validés et rattachés au restaurant. */
  async livreursDuRestaurant(
    requete: Partial<RequetesInternes['livraisons.restaurant.livreurs']['requete']>,
  ): Promise<ReponseInterne<'livraisons.restaurant.livreurs'>> {
    if (!estUuid(requete?.restaurantId)) return INVALIDE;
    return { livreurs: await this.livreurs.livreursActifs(requete.restaurantId.toLowerCase()) };
  }

  /** Paiements → Livraisons : compte Mobile Money du livreur, lu au moment de verser. */
  async compteLivreur(
    requete: Partial<RequetesInternes['livraisons.livreur.compte']['requete']>,
  ): Promise<ReponseInterne<'livraisons.livreur.compte'>> {
    if (!estUuid(requete?.livreurId)) return INVALIDE;
    return (
      (await this.livreurs.compteVersement(requete.livreurId.toLowerCase())) ?? {
        erreur: { code: 'LIVREUR_INTROUVABLE' },
      }
    );
  }

  /** Passerelle → Livraisons : objet `Course` sans code de remise, pour le flux SSE. */
  async lireCourse(
    requete: Partial<RequetesInternes['livraisons.course.lire']['requete']>,
  ): Promise<ReponseInterne<'livraisons.course.lire'>> {
    if (!estUuid(requete?.courseId)) return INVALIDE;
    const course = await this.courses.lireInterne(requete.courseId.toLowerCase());
    return course ? { ...course } : { erreur: { code: 'COURSE_INTROUVABLE' } };
  }
}
