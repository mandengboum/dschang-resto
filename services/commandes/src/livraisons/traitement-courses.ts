import { Injectable, Logger } from '@nestjs/common';
import { ajouterEvenement, marquerTraite, type Acces } from '@resto/base-mongo';
import type { Evenement, StatutCommande } from '@resto/contracts';
import { CommandesService } from '../commandes/commandes.service.js';
import { offrirBon, responsableDe } from '../bons/bons.js';
import { mesurerRetard, type Retard } from '../domaine/estimation.js';
import { DepotCommandes, type CommandeStockee } from '../commandes/depot.js';
import { appliquerStatut } from '../commandes/transitions.js';

export type EvenementCourse = Evenement<'livraisons.course.statut_change'>;
export const SUJETS_COURSE = ['livraisons.course.statut_change'] as const;
export type EvenementReclamation = Evenement<'livraisons.reclamation.tranchee'>;
export const SUJETS_RECLAMATION = ['livraisons.reclamation.tranchee'] as const;

/**
 * Suit la course de livraison d'une commande (sprint 2) d'après `livraisons.course.statut_change` :
 * - la course (id, livreur, statut) est gardée sur la commande, pour les droits du livreur et du restaurateur ;
 * - `recuperee` fait passer une commande `prete` à `en_route` ;
 * - `livree` la fait passer à `livree` (en passant par `en_route` si `recuperee` n'est pas encore arrivé),
 *   et une commande en espèces passe alors à `statutPaiement` `reussi` (+ `paiement_change`).
 * - `non_remise` la clôt en `non_remise` ; si le livreur a encaissé tout le montant (client parti avec
 *   le repas sans donner le code), le paiement en espèces passe aussi à `reussi`.
 * L'heure de chaque étape est gardée : à la livraison, le retard est réparti entre restaurant et livreur.
 * Une transition déjà faite n'est pas refaite ; un `id` déjà traité est ignoré.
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
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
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

      const le = new Date(e.produitLe);
      if (d.nouveau !== d.ancien) {
        const temps =
          d.nouveau === 'acceptee'
            ? { courseAccepteeLe: le }
            : d.nouveau === 'recuperee'
              ? { recupereeLe: le }
              : d.nouveau === 'a_attribuer'
                ? { courseAccepteeLe: undefined }
                : {};
        await this.depot.majTemps(c, cmd.id, temps);
        cmd = { ...cmd, temps: { ...cmd.temps, ...temps } };
      }

      const cible: StatutCommande | undefined =
        d.nouveau === 'recuperee'
          ? 'en_route'
          : d.nouveau === 'livree' || d.nouveau === 'non_remise'
            ? d.nouveau
            : undefined;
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
            ? ['en_route', cible]
            : cmd.statut === 'en_route'
              ? [cible]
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
      if (d.nouveau === 'livree' && etapes.length > 0) {
        const prete = cmd.historique.find((h) => h.statut === 'prete')?.le;
        const retard = mesurerRetard(cmd.temps, prete ? new Date(prete) : undefined, le);
        if (retard) await this.depot.enregistrerRetard(c, cmd.id, retard);
        // Sans heure promise (commande d'avant les estimations), il n'y a rien à mesurer.
        if (cmd.temps.promiseLe) await this.tirerConsequences(c, cmd, e, livreurId, retard);
      }
      const encaisse =
        cible === 'livree' ||
        (cible === 'non_remise' && cmd.total > 0 && (d.especesEncaissees ?? 0) >= cmd.total);
      if (encaisse && cmd.statut === cible) {
        await this.commandes.encaisserEspeces(c, cmd as CommandeStockee, e.correlationId);
      }
      return 'applique';
    });
  }

  /** Mesure publiée pour Livraisons (avertissement, prime) et, après un grand retard, bon pour le client. */
  private async tirerConsequences(
    c: Acces,
    cmd: CommandeStockee,
    e: EvenementCourse,
    livreurId: string,
    retard: Retard | null,
  ) {
    const responsable = retard ? responsableDe(retard) : undefined;
    const commun = {
      commandeId: cmd.id,
      restaurantId: cmd.restaurantId,
      clientId: cmd.clientId,
    };
    await ajouterEvenement(
      c,
      'commandes.livraison.mesuree',
      {
        ...commun,
        courseId: e.donnees.courseId,
        livreurId,
        minutes: retard?.minutes ?? 0,
        restaurantMinutes: retard?.restaurantMinutes ?? 0,
        livreurMinutes: retard?.livreurMinutes ?? 0,
        ...(responsable ? { responsable } : {}),
      },
      e.correlationId,
    );
    if (!retard || !responsable) return;
    const bon = await offrirBon(c, { ...commun, restaurantNom: cmd.restaurantNom, responsable });
    if (!bon) return;
    await ajouterEvenement(
      c,
      'commandes.bon.offert',
      {
        ...commun,
        bonId: bon._id,
        montant: bon.montant,
        aCharge: bon.a_charge,
        minutes: retard.minutes,
        expireLe: bon.expire_le.toISOString(),
      },
      e.correlationId,
    );
  }

  /** L'admin donne raison au client : la livraison non remise ne compte plus contre lui. */
  async traiterReclamation(e: EvenementReclamation): Promise<'applique' | 'doublon' | 'ignore'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      if (!e.donnees.annulerSignalement) return 'ignore';
      await this.depot.annulerSignalement(c, e.donnees.commandeId);
      return 'applique';
    });
  }
}
