import { Inject, Injectable } from '@nestjs/common';
import { ajouterEvenement, type Acces } from '@resto/base-mongo';
import type { StatutAvis } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import type { DocAvis } from '../db/collections.js';
import { nomAffiche } from '../domaine/avis.js';
import { ErreurMetier } from '../http/erreurs.js';
import { estAdmin, exigerRole, type Identite } from '../http/identite.js';
import { SOURCES, type SourcesExternes } from '../sources/sources.js';
import { DepotAvis, versApi, type AvisApi } from './depot.js';
import { DepotCommentaires } from './depot-commentaires.js';
import { Signalements } from './signalements.js';

/** Nombre maximal d'avis renvoyés par la liste de modération. */
export const LIMITE_ADMIN = 500;

@Injectable()
export class AvisService {
  constructor(
    private readonly depot: DepotAvis,
    @Inject(SOURCES) private readonly sources: SourcesExternes,
    private readonly signalements: Signalements,
    private readonly commentaires: DepotCommentaires,
  ) {}

  /**
   * Publie l'avis du client sur un restaurant, ou le modifie s'il existe déjà.
   * Exige une commande `livree` ou `servie` dans ce restaurant (403 `COMMANDE_REQUISE`).
   * Un avis masqué par l'admin reste masqué après modification.
   */
  async publier(
    identite: Identite,
    restaurantId: string,
    saisie: { note: number; commentaire?: string },
    correlationId?: string,
  ): Promise<AvisApi> {
    exigerRole(identite, 'client');
    const clientId = identite.utilisateurId;
    if (!(await this.sources.aCommandeTerminee(clientId, restaurantId))) {
      throw new ErreurMetier('COMMANDE_REQUISE');
    }
    if (await this.gere(identite, restaurantId)) throw new ErreurMetier('PROPRE_RESTAURANT');
    const clientNom = nomAffiche(await this.sources.nomUtilisateur(clientId));
    const avis = await this.depot.base.transaction(async (c) => {
      await this.depot.verrouillerRestaurant(c, restaurantId);
      const a = await this.depot.enregistrer(c, {
        id: randomUUID(),
        restaurantId,
        clientId,
        ...(clientNom ? { clientNom } : {}),
        note: saisie.note,
        ...(saisie.commentaire ? { commentaire: saisie.commentaire } : {}),
      });
      if (a.statut === 'publie') await this.publierNote(c, a, correlationId);
      return a;
    });
    return versApi(avis);
  }

  /** Réponse du restaurateur propriétaire (ou de l'admin), une seule, modifiable. */
  async repondre(
    identite: Identite,
    avisId: string,
    texte: string,
    correlationId?: string,
  ): Promise<AvisApi> {
    exigerRole(identite, 'restaurateur', 'admin');
    const existant = await this.depot.lire(avisId);
    if (!existant) throw new ErreurMetier('AVIS_INTROUVABLE');
    if (
      !estAdmin(identite) &&
      !(await this.sources.estProprietaire(existant.restaurant_id, identite.utilisateurId))
    ) {
      throw new ErreurMetier('NON_PROPRIETAIRE');
    }
    const avis = await this.depot.base.transaction(async (c) => {
      const a = await this.depot.repondre(c, avisId, texte);
      await ajouterEvenement(
        c,
        'avis.reponse.publiee',
        { avisId: a._id, restaurantId: a.restaurant_id, clientId: a.client_id },
        correlationId,
      );
      return a;
    });
    return versApi(avis);
  }

  /** Masquer (motif requis) ou republier un avis ; publie la moyenne recalculée. */
  async moderer(
    identite: Identite,
    avisId: string,
    statut: StatutAvis,
    motif: string | undefined,
    correlationId?: string,
  ): Promise<AvisApi> {
    exigerRole(identite, 'admin');
    if (statut === 'masque' && !motif) throw new ErreurMetier('MOTIF_REQUIS');
    const avis = await this.depot.base.transaction(async (c) => {
      const avant = await this.depot.lire(avisId, c);
      if (!avant) throw new ErreurMetier('AVIS_INTROUVABLE');
      await this.depot.verrouillerRestaurant(c, avant.restaurant_id);
      const a = await this.depot.moderer(c, avisId, statut, identite.utilisateurId, motif);
      await this.signalements.clore(c, 'avis', avisId);
      if (avant.statut === statut) return a; // rien ne change pour la fiche du restaurant
      if (statut === 'publie') {
        await this.publierNote(c, a, correlationId);
      } else {
        const note = await this.depot.note(a.restaurant_id, c);
        await ajouterEvenement(
          c,
          'avis.avis.masque',
          {
            avisId: a._id,
            restaurantId: a.restaurant_id,
            adminId: identite.utilisateurId,
            motif: motif!,
            noteMoyenne: note.noteMoyenne,
            nombreAvis: note.nombreAvis,
          },
          correlationId,
        );
        await ajouterEvenement(
          c,
          'avis.contenu.retire',
          {
            type: 'avis',
            contenuId: a._id,
            restaurantId: a.restaurant_id,
            auteurId: a.client_id,
            motif: motif!,
          },
          correlationId,
        );
      }
      return a;
    });
    return versApi(avis);
  }

  /** L'utilisateur est-il restaurateur de ce restaurant ? Aucune requête pour un simple client. */
  private async gere(identite: Identite, restaurantId: string): Promise<boolean> {
    return (
      identite.roles.includes('restaurateur') &&
      (await this.sources.estProprietaire(restaurantId, identite.utilisateurId))
    );
  }

  /** [identite] : lecteur connecté, facultatif. Il reçoit en plus son propre avis et s'il peut noter. */
  async lister(restaurantId: string, page: number, taillePage: number, identite?: Identite) {
    const moi = identite?.utilisateurId;
    const [{ elements, total }, note, mien, client] = await Promise.all([
      this.depot.listerPublies(restaurantId, page, taillePage),
      this.depot.note(restaurantId),
      moi ? this.depot.duClient(restaurantId, moi) : null,
      moi ? this.commentaires.commandeTerminee(moi, restaurantId) : null,
    ]);
    return {
      elements: elements.map(versApi),
      page,
      taillePage,
      total,
      noteMoyenne: note.noteMoyenne,
      repartition: note.repartition,
      ...(mien ? { monAvis: versApi(mien) } : {}),
      peutNoter: client !== null,
    };
  }

  async listerAdmin(
    identite: Identite,
    { signales, ...filtre }: { statut?: StatutAvis; restaurantId?: string; signales?: boolean },
  ) {
    exigerRole(identite, 'admin');
    const motifs = await this.signalements.ouverts('avis');
    const ids = signales ? [...motifs.keys()] : undefined;
    return (await this.depot.listerAdmin({ ...filtre, ids }, LIMITE_ADMIN)).map((a) => ({
      ...versApi(a),
      signalements: motifs.get(a._id) ?? [],
    }));
  }

  private async publierNote(c: Acces, a: DocAvis, correlationId?: string) {
    const note = await this.depot.note(a.restaurant_id, c);
    await ajouterEvenement(
      c,
      'avis.avis.publie',
      {
        avisId: a._id,
        restaurantId: a.restaurant_id,
        clientId: a.client_id,
        note: a.note,
        noteMoyenne: note.noteMoyenne,
        nombreAvis: note.nombreAvis,
      },
      correlationId,
    );
  }
}
