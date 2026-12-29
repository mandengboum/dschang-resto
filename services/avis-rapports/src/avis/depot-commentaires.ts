import { Injectable } from '@nestjs/common';
import type { Acces, Filter } from '@resto/base-mongo';
import type { CibleCommentaire, StatutAvis } from '@resto/contracts';
import { Base } from '../db/base.js';
import type { DocCommentaire, DocJaime, DocVente } from '../db/collections.js';

const commentaires = (a: Acces) => a.col<DocCommentaire>('commentaires');
const jaimes = (a: Acces) => a.col<DocJaime>('jaimes');

/** Réponses lues au plus pour une page de commentaires. */
const REPONSES_MAX = 1000;

export interface FiltreCommentaires {
  cible?: CibleCommentaire;
  platId?: string;
}

@Injectable()
export class DepotCommentaires {
  constructor(readonly base: Base) {}

  /**
   * Une commande terminée du client dans ce restaurant (pour ce plat, ou livrée), d'après la vue des ventes ;
   * `null` s'il n'en a pas. La vue suit Commandes en une seconde environ.
   */
  commandeTerminee(
    clientId: string,
    restaurantId: string,
    filtre: FiltreCommentaires = {},
  ): Promise<DocVente | null> {
    return this.base.acces.col<DocVente>('ventes_commandes').un(
      {
        client_id: clientId,
        restaurant_id: restaurantId,
        statut: filtre.cible === 'livraison' ? 'livree' : { $in: ['livree', 'servie'] },
        ...(filtre.platId ? { 'lignes.plat_id': filtre.platId } : {}),
      },
      { sort: { cree_le: -1 } },
    );
  }

  lire(id: string, a: Acces = this.base.acces): Promise<DocCommentaire | null> {
    return commentaires(a).un({ _id: id });
  }

  inserer(c: Acces, doc: DocCommentaire): Promise<void> {
    return commentaires(c).inserer(doc);
  }

  modifier(c: Acces, id: string, champs: Partial<DocCommentaire>): Promise<DocCommentaire | null> {
    return commentaires(c).modifierEtLire({ _id: id }, { $set: champs });
  }

  compterDepuis(auteurId: string, depuis: Date): Promise<number> {
    return commentaires(this.base.acces).compter({
      auteur_id: auteurId,
      cree_le: { $gte: depuis },
    });
  }

  /** Commentaires publiés (sans les réponses), plus récents d'abord. */
  async listerPublies(
    restaurantId: string,
    filtre: FiltreCommentaires,
    page: number,
    taillePage: number,
  ): Promise<{ elements: DocCommentaire[]; total: number }> {
    const f: Filter<DocCommentaire> = {
      restaurant_id: restaurantId,
      parent_id: null,
      statut: 'publie',
      ...(filtre.cible ? { cible: filtre.cible } : {}),
      ...(filtre.platId ? { plat_id: filtre.platId } : {}),
    };
    const [elements, total] = await Promise.all([
      commentaires(this.base.acces).trouver(f, {
        sort: { cree_le: -1, _id: 1 },
        skip: (page - 1) * taillePage,
        limit: taillePage,
      }),
      commentaires(this.base.acces).compter(f),
    ]);
    return { elements, total };
  }

  /** Réponses publiées, dans l'ordre de la conversation. */
  reponses(parentIds: string[]): Promise<DocCommentaire[]> {
    if (parentIds.length === 0) return Promise.resolve([]);
    return commentaires(this.base.acces).trouver(
      { parent_id: { $in: parentIds }, statut: 'publie' },
      { sort: { cree_le: 1, _id: 1 }, limit: REPONSES_MAX },
    );
  }

  listerAdmin(
    filtre: { statut?: StatutAvis; ids?: string[] | undefined },
    limite: number,
  ): Promise<DocCommentaire[]> {
    return commentaires(this.base.acces).trouver(
      {
        statut: filtre.statut ?? { $ne: 'supprime' },
        ...(filtre.ids ? { _id: { $in: filtre.ids } } : {}),
      },
      { sort: { cree_le: -1, _id: 1 }, limit: limite },
    );
  }

  async aimer(commentaireId: string, utilisateurId: string, aime: boolean): Promise<void> {
    const _id = `${commentaireId}:${utilisateurId}`;
    if (!aime) await jaimes(this.base.acces).effacer({ _id });
    else
      await jaimes(this.base.acces).insererSiAbsent({
        _id,
        commentaire_id: commentaireId,
        utilisateur_id: utilisateurId,
        cree_le: new Date(),
      });
  }

  /** Nombre de « J'aime » par commentaire, et ceux de [utilisateurId]. */
  async jaimes(ids: string[], utilisateurId?: string) {
    if (ids.length === 0) return { nombres: new Map<string, number>(), miens: new Set<string>() };
    const [groupes, miens] = await Promise.all([
      jaimes(this.base.acces).agreger<{ _id: string; n: number }>([
        { $match: { commentaire_id: { $in: ids } } },
        { $group: { _id: '$commentaire_id', n: { $sum: 1 } } },
      ]),
      utilisateurId
        ? jaimes(this.base.acces).trouver({
            _id: { $in: ids.map((id) => `${id}:${utilisateurId}`) },
          })
        : [],
    ]);
    return {
      nombres: new Map(groupes.map((g) => [g._id, g.n])),
      miens: new Set(miens.map((m) => m.commentaire_id)),
    };
  }
}
