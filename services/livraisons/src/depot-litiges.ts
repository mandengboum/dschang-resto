import { Injectable } from '@nestjs/common';
import type { MotifReclamation, StatutReclamation, TypeProbleme } from '@resto/contracts';
import type pg from 'pg';
import { Base } from './db/base.js';
import type { Position } from './domaine/distance.js';

type Executeur = pg.Pool | pg.PoolClient;

export type StatutProbleme = 'attente' | 'resolu' | 'clos' | 'annule';

export interface Probleme {
  type: TypeProbleme;
  statut: StatutProbleme;
  photoUrl: string;
  distanceMetres?: number;
  signaleLe: string;
  echeance: string;
}

export interface Reclamation {
  id: string;
  courseId: string;
  motif: MotifReclamation;
  description?: string;
  photoUrl?: string;
  statut: StatutReclamation;
  reponse?: string;
  remboursee: boolean;
  gainRetire: boolean;
  creeLe: string;
  trancheeLe?: string;
}

/** Livreur « à surveiller » : au moins 3 courses non remises en 30 jours, et plus d'une sur cinq. */
export const SURVEILLANCE = { jours: 30, minimum: 3, part: 0.2 } as const;

function problemeDepuis(r: Record<string, any>): Probleme {
  return {
    type: r.type,
    statut: r.statut,
    photoUrl: r.photo_url,
    ...(r.distance_metres !== null ? { distanceMetres: r.distance_metres } : {}),
    signaleLe: r.signale_le.toISOString(),
    echeance: r.echeance.toISOString(),
  };
}

function reclamationDepuis(r: Record<string, any>): Reclamation {
  return {
    id: r.id,
    courseId: r.course_id,
    motif: r.motif,
    ...(r.description ? { description: r.description } : {}),
    ...(r.photo_url ? { photoUrl: r.photo_url } : {}),
    statut: r.statut,
    ...(r.reponse ? { reponse: r.reponse } : {}),
    remboursee: r.remboursee,
    gainRetire: r.gain_retire,
    creeLe: r.cree_le.toISOString(),
    ...(r.tranchee_le ? { trancheeLe: r.tranchee_le.toISOString() } : {}),
  };
}

/** Problèmes signalés par les livreurs et réclamations des clients. */
@Injectable()
export class DepotLitiges {
  constructor(readonly base: Base) {}

  // ---- Problèmes ----

  async lireProbleme(courseId: string, ex: Executeur = this.base.pool): Promise<Probleme | null> {
    const { rows } = await ex.query('SELECT * FROM problemes WHERE course_id = $1', [courseId]);
    return rows[0] ? problemeDepuis(rows[0]) : null;
  }

  /** Enregistre le problème ; un second signalement (repas pris pendant l'attente) remplace le premier. */
  async enregistrerProbleme(
    c: pg.PoolClient,
    p: {
      courseId: string;
      livreurId: string;
      clientId: string;
      type: TypeProbleme;
      statut: StatutProbleme;
      photoUrl: string;
      position: Position;
      distanceMetres?: number;
      echeance: Date;
    },
  ) {
    await c.query(
      `INSERT INTO problemes (course_id, livreur_id, client_id, type, statut, photo_url, lat, lng,
         distance_metres, echeance)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
       ON CONFLICT (course_id) DO UPDATE SET type = EXCLUDED.type, statut = EXCLUDED.statut,
         photo_url = EXCLUDED.photo_url, lat = EXCLUDED.lat, lng = EXCLUDED.lng,
         distance_metres = EXCLUDED.distance_metres, signale_le = now(), echeance = EXCLUDED.echeance`,
      [
        p.courseId,
        p.livreurId,
        p.clientId,
        p.type,
        p.statut,
        p.photoUrl,
        p.position.lat,
        p.position.lng,
        p.distanceMetres ?? null,
        p.echeance,
      ],
    );
  }

  async changerStatutProbleme(
    c: pg.PoolClient,
    courseId: string,
    de: StatutProbleme,
    vers: StatutProbleme,
  ) {
    await c.query('UPDATE problemes SET statut = $3 WHERE course_id = $1 AND statut = $2', [
      courseId,
      de,
      vers,
    ]);
  }

  /** Courses dont l'attente est finie. */
  async echues(limite = 50): Promise<string[]> {
    const { rows } = await this.base.pool.query<{ course_id: string }>(
      `SELECT course_id FROM problemes WHERE statut = 'attente' AND echeance <= now()
       ORDER BY echeance LIMIT $1`,
      [limite],
    );
    return rows.map((r) => r.course_id);
  }

  /** Livraisons non remises retenues contre un client. */
  async signalementsClient(clientId: string): Promise<number> {
    const { rows } = await this.base.pool.query<{ n: number }>(
      `SELECT count(*)::int AS n FROM problemes WHERE client_id = $1 AND statut = 'clos'`,
      [clientId],
    );
    return rows[0]!.n;
  }

  /** Courses non remises de ces livreurs sur `SURVEILLANCE.jours`, et ceux qui en ont trop. */
  async surveillance(ids: string[]) {
    const { rows } = await this.base.pool.query<{ id: string; non_remises: number; total: number }>(
      `SELECT livreur_id AS id, count(*)::int AS total,
              (count(*) FILTER (WHERE statut = 'non_remise'))::int AS non_remises
       FROM courses
       WHERE livreur_id = ANY($1::uuid[]) AND statut IN ('livree', 'non_remise')
         AND COALESCE(livree_le, non_remise_le) > now() - make_interval(days => $2)
       GROUP BY livreur_id`,
      [ids, SURVEILLANCE.jours],
    );
    return new Map(
      rows.map((r) => [
        r.id,
        {
          nonRemises: r.non_remises,
          aSurveiller:
            r.non_remises >= SURVEILLANCE.minimum && r.non_remises > r.total * SURVEILLANCE.part,
        },
      ]),
    );
  }

  // ---- Réclamations ----

  async lireReclamationDeCourse(courseId: string): Promise<Reclamation | null> {
    const { rows } = await this.base.pool.query('SELECT * FROM reclamations WHERE course_id = $1', [
      courseId,
    ]);
    return rows[0] ? reclamationDepuis(rows[0]) : null;
  }

  async lireReclamation(id: string, ex: Executeur = this.base.pool, verrou = false) {
    const { rows } = await ex.query(
      `SELECT * FROM reclamations WHERE id = $1${verrou ? ' FOR UPDATE' : ''}`,
      [id],
    );
    return rows[0] ? reclamationDepuis(rows[0]) : null;
  }

  /** `false` si la course a déjà sa réclamation. */
  async insererReclamation(
    c: pg.PoolClient,
    r: {
      id: string;
      courseId: string;
      clientId: string;
      motif: MotifReclamation;
      description?: string;
      photoUrl?: string;
    },
  ): Promise<boolean> {
    const { rowCount } = await c.query(
      `INSERT INTO reclamations (id, course_id, client_id, motif, description, photo_url)
       VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT (course_id) DO NOTHING`,
      [r.id, r.courseId, r.clientId, r.motif, r.description ?? null, r.photoUrl ?? null],
    );
    return (rowCount ?? 0) > 0;
  }

  /** Réclamations, les plus anciennes d'abord tant qu'elles sont ouvertes, sinon les plus récentes. */
  async listerReclamations(statut?: StatutReclamation): Promise<Reclamation[]> {
    const { rows } = await this.base.pool.query(
      `SELECT * FROM reclamations WHERE $1::text IS NULL OR statut = $1
       ORDER BY (statut = 'ouverte') DESC,
                CASE WHEN statut = 'ouverte' THEN cree_le END,
                cree_le DESC
       LIMIT 200`,
      [statut ?? null],
    );
    return rows.map(reclamationDepuis);
  }

  async trancher(
    c: pg.PoolClient,
    id: string,
    d: {
      statut: StatutReclamation;
      reponse?: string;
      remboursee: boolean;
      gainRetire: boolean;
      adminId: string;
    },
  ) {
    await c.query(
      `UPDATE reclamations SET statut = $2, reponse = $3, remboursee = $4, gain_retire = $5,
         tranchee_le = now(), tranchee_par = $6
       WHERE id = $1`,
      [id, d.statut, d.reponse ?? null, d.remboursee, d.gainRetire, d.adminId],
    );
  }

  async retirerGain(c: pg.PoolClient, courseId: string) {
    await c.query('UPDATE courses SET gain_retire = true, modifie_le = now() WHERE id = $1', [
      courseId,
    ]);
  }

  /** Compte supprimé : ni photo, ni position, ni texte libre ; les décisions et les compteurs restent. */
  async anonymiser(c: pg.PoolClient, id: string) {
    await c.query(
      `UPDATE problemes SET photo_url = '', lat = NULL, lng = NULL WHERE client_id = $1 OR livreur_id = $1`,
      [id],
    );
    await c.query(
      'UPDATE reclamations SET description = NULL, photo_url = NULL WHERE client_id = $1',
      [id],
    );
  }
}
