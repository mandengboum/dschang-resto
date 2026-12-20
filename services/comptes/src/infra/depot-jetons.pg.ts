import { Inject, Injectable } from '@nestjs/common';
import type pg from 'pg';
import type { DepotJetons, JetonRafraichissement } from '../domaine/modele.js';
import { POOL_PG } from './pg.js';

interface Ligne {
  id: string;
  utilisateur_id: string;
  famille_id: string;
  expire_le: Date;
  utilise_le: Date | null;
  revoque_le: Date | null;
}

@Injectable()
export class DepotJetonsPg implements DepotJetons {
  constructor(@Inject(POOL_PG) private readonly pool: pg.Pool) {}

  async enregistrer(j: JetonRafraichissement & { hash: string }) {
    await this.pool.query(
      `INSERT INTO jetons_rafraichissement (id, utilisateur_id, famille_id, hash, expire_le)
       VALUES ($1, $2, $3, $4, $5)`,
      [j.id, j.utilisateurId, j.familleId, j.hash, j.expireLe],
    );
  }

  async parHash(hash: string): Promise<JetonRafraichissement | null> {
    const { rows } = await this.pool.query<Ligne>(
      `SELECT id, utilisateur_id, famille_id, expire_le, utilise_le, revoque_le
         FROM jetons_rafraichissement WHERE hash = $1`,
      [hash],
    );
    const l = rows[0];
    if (!l) return null;
    return {
      id: l.id,
      utilisateurId: l.utilisateur_id,
      familleId: l.famille_id,
      expireLe: l.expire_le,
      ...(l.utilise_le && { utiliseLe: l.utilise_le }),
      ...(l.revoque_le && { revoqueLe: l.revoque_le }),
    };
  }

  async consommer(id: string, le: Date) {
    const r = await this.pool.query(
      'UPDATE jetons_rafraichissement SET utilise_le = $2 WHERE id = $1 AND utilise_le IS NULL',
      [id, le],
    );
    return r.rowCount === 1;
  }

  async revoquerUtilisateur(utilisateurId: string, le: Date) {
    await this.pool.query(
      'UPDATE jetons_rafraichissement SET revoque_le = $2 WHERE utilisateur_id = $1 AND revoque_le IS NULL',
      [utilisateurId, le],
    );
  }

  async revoquerFamille(familleId: string, le: Date) {
    await this.pool.query(
      'UPDATE jetons_rafraichissement SET revoque_le = $2 WHERE famille_id = $1 AND revoque_le IS NULL',
      [familleId, le],
    );
  }
}
