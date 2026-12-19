import { Injectable, Logger } from '@nestjs/common';
import type { Evenement, StatutCommande } from '@resto/contracts';
import { CommandesService } from '../commandes/commandes.service.js';
import { DepotCommandes, type CommandeStockee } from '../commandes/depot.js';
import { appliquerStatut } from '../commandes/transitions.js';

export type EvenementCourse = Evenement<'livraisons.course.statut_change'>;
export const SUJETS_COURSE = ['livraisons.course.statut_change'] as const;

/**
 * Suit la course de livraison d'une commande (sprint 2) d'après `livraisons.course.statut_change` :
 * - la course (id, livreur, statut) est gardée sur la commande, pour les droits du livreur et du restaurateur ;
 * - `recuperee` fait passer une commande `prete` à `en_route` ;
 * - `livree` la fait passer à `livree` (en passant par `en_route` si `recuperee` n'est pas encore arrivé),
 *   et une commande en espèces passe alors à `statutPaiement` `reussi` (+ `paiement_change`).
 * Une transition déjà faite (par le livreur via l'API) n'est pas refaite ; un `id` déjà traité est ignoré.
 */
@Injectable()
export class TraitementCourses {
  private readonly logger = new Logger('Courses');

  constructor(
    private readonly depot: DepotCommandes,
    private readonly commandes: CommandesService,
  ) {}

  async traiter(e: EvenementCourse): Promise<'applique' | 'doublon' | 'ignore'> {
    const d = e.donnees;
    return this.depot.base.transaction(async (c) => {
      if (!(await this.depot.marquerTraite(c, e.id, e.sujet))) return 'doublon';
      let cmd = await this.depot.lire(d.commandeId, c, true);
      if (!cmd || cmd.mode !== 'livraison') {
        this.logger.warn(`${e.sujet} ignoré : commande ${d.commandeId} inconnue ou sans livraison`);
        return 'ignore';
      }

      // Le livreur ne reste rattaché que tant qu'il tient la course.
      const sansLivreur = d.nouveau === 'a_attribuer' || d.nouveau === 'annulee';
      const livreurId = sansLivreur ? undefined : (d.livreurId ?? cmd.course?.livreurId);
      await this.depot.enregistrerCourse(c, cmd.id, {
        courseId: d.courseId,
        statut: d.nouveau,
        ...(livreurId ? { livreurId } : {}),
      });

      const cible: StatutCommande | undefined =
        d.nouveau === 'recuperee' ? 'en_route' : d.nouveau === 'livree' ? 'livree' : undefined;
      if (!cible) return 'applique';
      if (!livreurId) {
        this.logger.warn(`${e.sujet} ${d.nouveau} sans livreur pour la commande ${cmd.id}`);
        return 'applique';
      }

      const etapes: StatutCommande[] =
        cible === 'en_route'
          ? cmd.statut === 'prete'
            ? ['en_route']
            : []
          : cmd.statut === 'prete'
            ? ['en_route', 'livree']
            : cmd.statut === 'en_route'
              ? ['livree']
              : [];
      if (etapes.length === 0 && cmd.statut !== cible) {
        // Ex. course récupérée alors que la commande a été annulée : Livraisons ne devrait pas le permettre.
        this.logger.warn(`${e.sujet} ${d.nouveau} : commande ${cmd.id} au statut ${cmd.statut}`);
      }
      for (const vers of etapes) {
        cmd = await appliquerStatut(
          this.depot,
          c,
          cmd,
          vers,
          livreurId,
          undefined,
          e.correlationId,
        );
      }
      if (cible === 'livree' && cmd.statut === 'livree') {
        await this.commandes.encaisserEspeces(c, cmd as CommandeStockee, e.correlationId);
      }
      return 'applique';
    });
  }
}
