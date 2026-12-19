import { Injectable } from '@nestjs/common';
import type { StatutAvis } from '@resto/contracts';
import type pg from 'pg';
import { Base } from '../db/base.js';
import { arrondirMoyenne } from '../domaine/avis.js';

export interface LigneAvis {
  id: string;
  restaurant_id: string;
  client_id: string;
  client_nom: string | null;
  note: number;
  commentaire: string | null;
  statut: StatutAvis;
  reponse_texte: string | null;
  reponse_le: Date | null;
  cree_le: Date;
}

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

export function versApi(l: LigneAvis): AvisApi {
  return {
    id: l.id,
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

type Executant = Pick<pg.PoolClient, 'query'>;

@Injectable()
export class DepotAvis {
  constructor(readonly base: Base) {}

  /** Sérialise les écritures d'un même restaurant, pour que la moyenne publiée soit à jour. */
  async verrouillerRestaurant(c: Executant, restaurantId: string): Promise<void> {
    await c.query('SELECT pg_advisory_xact_lock(hashtext($1))', [`avis:${restaurantId}`]);
  }

  async lire(
    id: string,
    c: Executant = this.base.pool,
    pourMaj = false,
  ): Promise<LigneAvis | null> {
    const { rows } = await c.query<LigneAvis>(
      `SELECT * FROM avis WHERE id = $1${pourMaj ? ' FOR UPDATE' : ''}`,
      [id],
    );
    return rows[0] ?? null;
  }

  /** Crée l'avis du client, ou le modifie s'il existe (statut de modération inchangé). */
  async enregistrer(
    c: Executant,
    a: {
      id: string;
      restaurantId: string;
      clientId: string;
      clientNom?: string;
      note: number;
      commentaire?: string;
    },
  ): Promise<LigneAvis> {
    const { rows } = await c.query<LigneAvis>(
      `INSERT INTO avis (id, restaurant_id, client_id, client_nom, note, commentaire)
       VALUES ($1, $2, $3, $4, $5, $6)
       ON CONFLICT (restaurant_id, client_id) DO UPDATE
         SET note = EXCLUDED.note,
             commentaire = EXCLUDED.commentaire,
             client_nom = COALESCE(EXCLUDED.client_nom, avis.client_nom),
             modifie_le = now()
       RETURNING *`,
      [a.id, a.restaurantId, a.clientId, a.clientNom ?? null, a.note, a.commentaire ?? null],
    );
    return rows[0]!;
  }

  async repondre(c: Executant, id: string, texte: string): Promise<LigneAvis> {
    const { rows } = await c.query<LigneAvis>(
      `UPDATE avis SET reponse_texte = $2, reponse_le = now(), modifie_le = now()
       WHERE id = $1 RETURNING *`,
      [id, texte],
    );
    return rows[0]!;
  }

  async moderer(
    c: Executant,
    id: string,
    statut: StatutAvis,
    adminId: string,
    motif: string | undefined,
  ): Promise<LigneAvis> {
    const { rows } = await c.query<LigneAvis>(
      `UPDATE avis SET statut = $2, motif_moderation = $3, modere_par = $4, modifie_le = now()
       WHERE id = $1 RETURNING *`,
      [id, statut, motif ?? null, adminId],
    );
    return rows[0]!;
  }

  /** Moyenne, nombre et répartition des avis publiés d'un restaurant. */
  async note(restaurantId: string, c: Executant = this.base.pool): Promise<NoteRestaurant> {
    const { rows } = await c.query<{ note: number; n: string }>(
      `SELECT note, count(*) AS n FROM avis
       WHERE restaurant_id = $1 AND statut = 'publie' GROUP BY note`,
      [restaurantId],
    );
    const repartition = { '1': 0, '2': 0, '3': 0, '4': 0, '5': 0 };
    let somme = 0;
    let nombre = 0;
    for (const r of rows) {
      const n = Number(r.n);
      repartition[String(r.note) as keyof typeof repartition] = n;
      somme += r.note * n;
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
  ): Promise<{ elements: LigneAvis[]; total: number }> {
    const [elements, total] = await Promise.all([
      this.base.pool.query<LigneAvis>(
        `SELECT * FROM avis WHERE restaurant_id = $1 AND statut = 'publie'
         ORDER BY cree_le DESC, id LIMIT $2 OFFSET $3`,
        [restaurantId, taillePage, (page - 1) * taillePage],
      ),
      this.base.pool.query<{ n: string }>(
        `SELECT count(*) AS n FROM avis WHERE restaurant_id = $1 AND statut = 'publie'`,
        [restaurantId],
      ),
    ]);
    return { elements: elements.rows, total: Number(total.rows[0]!.n) };
  }

  async listerAdmin(filtre: { statut?: StatutAvis; restaurantId?: string }, limite: number) {
    const conditions: string[] = [];
    const params: unknown[] = [];
    if (filtre.statut) {
      params.push(filtre.statut);
      conditions.push(`statut = $${params.length}`);
    }
    if (filtre.restaurantId) {
      params.push(filtre.restaurantId);
      conditions.push(`restaurant_id = $${params.length}`);
    }
    params.push(limite);
    const { rows } = await this.base.pool.query<LigneAvis>(
      `SELECT * FROM avis ${conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''}
       ORDER BY cree_le DESC, id LIMIT $${params.length}`,
      params,
    );
    return rows;
  }
}
