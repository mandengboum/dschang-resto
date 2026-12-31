import { Injectable } from '@nestjs/common';
import type { Acces, Filter } from '@resto/base-mongo';
import type { StatutAvis } from '@resto/contracts';
import { Base } from '../db/base.js';
import type { DocAvis } from '../db/collections.js';
import { arrondirMoyenne } from '../domaine/avis.js';

/** Objet `Avis` de l'OpenAPI. */
export interface AvisApi {
  id: string;
  restaurantId: string;
  clientId: string;
  clientNom?: string;
  note: number;
  commentaire?: string;
  statut: StatutAvis;
  reponse?: { texte: string; le: string };
  creeLe: string;
}

export function versApi(l: DocAvis): AvisApi {
  return {
    id: l._id,
    restaurantId: l.restaurant_id,
    clientId: l.client_id,
    ...(l.client_nom ? { clientNom: l.client_nom } : {}),
    note: l.note,
    ...(l.commentaire ? { commentaire: l.commentaire } : {}),
    statut: l.statut,
    ...(l.reponse_texte && l.reponse_le
      ? { reponse: { texte: l.reponse_texte, le: l.reponse_le.toISOString() } }
      : {}),
    creeLe: l.cree_le.toISOString(),
  };
}

export interface NoteRestaurant {
  noteMoyenne: number;
  nombreAvis: number;
  /** Nombre d'avis publiés par note, clés 1 à 5. */
  repartition: Record<'1' | '2' | '3' | '4' | '5', number>;
}

const avis = (a: Acces) => a.col<DocAvis>('avis');

/** Plus récents d'abord ; l'id départage, pour des pages stables. */
const TRI = { cree_le: -1, _id: 1 } as const;

@Injectable()
export class DepotAvis {
  constructor(readonly base: Base) {}

  /** Les écritures d'un même restaurant passent l'une après l'autre : la moyenne publiée est à jour. */
  verrouillerRestaurant(c: Acces, restaurantId: string): Promise<void> {
    return c.verrou(`avis:${restaurantId}`);
  }

  lire(id: string, a: Acces = this.base.acces): Promise<DocAvis | null> {
    return avis(a).un({ _id: id });
  }

  duClient(restaurantId: string, clientId: string): Promise<DocAvis | null> {
    return avis(this.base.acces).un({ restaurant_id: restaurantId, client_id: clientId });
  }

  /** Crée l'avis du client, ou le modifie s'il existe (statut de modération inchangé). */
  async enregistrer(
    c: Acces,
    a: {
      id: string;
      restaurantId: string;
      clientId: string;
      clientNom?: string;
      note: number;
      commentaire?: string;
    },
  ): Promise<DocAvis> {
    const maintenant = new Date();
    const doc = await avis(c).modifierEtLire(
      { restaurant_id: a.restaurantId, client_id: a.clientId },
      {
        $set: {
          note: a.note,
          commentaire: a.commentaire ?? null,
          modifie_le: maintenant,
          ...(a.clientNom ? { client_nom: a.clientNom } : {}),
        },
        $setOnInsert: {
          _id: a.id,
          ...(a.clientNom ? {} : { client_nom: null }),
          statut: 'publie',
          motif_moderation: null,
          modere_par: null,
          reponse_texte: null,
          reponse_le: null,
          cree_le: maintenant,
        },
      },
      { upsert: true },
    );
    return doc!;
  }

  private async modifier(c: Acces, id: string, champs: Partial<DocAvis>): Promise<DocAvis> {
    const doc = await avis(c).modifierEtLire({ _id: id }, { $set: champs });
    return doc!;
  }

  repondre(c: Acces, id: string, texte: string): Promise<DocAvis> {
    const le = new Date();
    return this.modifier(c, id, { reponse_texte: texte, reponse_le: le, modifie_le: le });
  }

  moderer(
    c: Acces,
    id: string,
    statut: StatutAvis,
    adminId: string,
    motif: string | undefined,
  ): Promise<DocAvis> {
    return this.modifier(c, id, {
      statut,
      motif_moderation: motif ?? null,
      modere_par: adminId,
      modifie_le: new Date(),
    });
  }

  /** Moyenne, nombre et répartition des avis publiés d'un restaurant. */
  async note(restaurantId: string, a: Acces = this.base.acces): Promise<NoteRestaurant> {
    const lignes = await avis(a).agreger<{ _id: number; n: number }>([
      { $match: { restaurant_id: restaurantId, statut: 'publie' } },
      { $group: { _id: '$note', n: { $sum: 1 } } },
    ]);
    const repartition = { '1': 0, '2': 0, '3': 0, '4': 0, '5': 0 };
    let somme = 0;
    let nombre = 0;
    for (const { _id: note, n } of lignes) {
      repartition[String(note) as keyof typeof repartition] = n;
      somme += note * n;
      nombre += n;
    }
    return {
      noteMoyenne: nombre ? arrondirMoyenne(somme / nombre) : 0,
      nombreAvis: nombre,
      repartition,
    };
  }

  async listerPublies(
    restaurantId: string,
    page: number,
    taillePage: number,
  ): Promise<{ elements: DocAvis[]; total: number }> {
    const filtre: Filter<DocAvis> = { restaurant_id: restaurantId, statut: 'publie' };
    const [elements, total] = await Promise.all([
      avis(this.base.acces).trouver(filtre, {
        sort: TRI,
        skip: (page - 1) * taillePage,
        limit: taillePage,
      }),
      avis(this.base.acces).compter(filtre),
    ]);
    return { elements, total };
  }

  listerAdmin(
    filtre: { statut?: StatutAvis; restaurantId?: string; ids?: string[] | undefined },
    limite: number,
  ): Promise<DocAvis[]> {
    return avis(this.base.acces).trouver(
      {
        ...(filtre.statut ? { statut: filtre.statut } : {}),
        ...(filtre.ids ? { _id: { $in: filtre.ids } } : {}),
        ...(filtre.restaurantId ? { restaurant_id: filtre.restaurantId } : {}),
      },
      { sort: TRI, limit: limite },
    );
  }
}
