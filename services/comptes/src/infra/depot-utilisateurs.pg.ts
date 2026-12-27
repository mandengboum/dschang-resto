import { Inject, Injectable } from '@nestjs/common';
import type pg from 'pg';
import type { Evenement, Langue, Role, StatutCompte } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import type {
  AccordConditions,
  ChampsAdmin,
  ChampsProfil,
  DepotUtilisateurs,
  FiltresComptes,
  NouvelUtilisateur,
  Utilisateur,
  UtilisateurAdmin,
  UtilisateurAvecSecret,
} from '../domaine/modele.js';
import { POOL_PG } from './pg.js';

interface Ligne {
  id: string;
  nom: string;
  telephone: string | null;
  email: string | null;
  hash_mot_de_passe: string | null;
  roles: Role[];
  langue: Langue;
  photo_url: string | null;
  quartier: string | null;
  adresse: string | null;
  conditions_version: string | null;
}

const COLONNES =
  'id, nom, telephone, email, hash_mot_de_passe, roles, langue, photo_url, quartier, adresse, conditions_version';

function versUtilisateur(l: Ligne): UtilisateurAvecSecret {
  return {
    id: l.id,
    nom: l.nom,
    roles: l.roles,
    langue: l.langue,
    ...(l.telephone && { telephone: l.telephone }),
    ...(l.email && { email: l.email }),
    ...(l.photo_url && { photoUrl: l.photo_url }),
    ...(l.quartier && { quartier: l.quartier }),
    ...(l.adresse && { adresse: l.adresse }),
    ...(l.conditions_version && { conditionsVersion: l.conditions_version }),
    ...(l.hash_mot_de_passe && { hashMotDePasse: l.hash_mot_de_passe }),
  };
}

interface LigneAdmin extends Ligne {
  statut: StatutCompte;
  cree_le: Date;
}

function versAdmin(l: LigneAdmin): UtilisateurAdmin {
  const { hashMotDePasse: _, ...u } = versUtilisateur(l);
  return { ...u, statut: l.statut, creeLe: l.cree_le.toISOString() };
}

/** Doublon de contact, ou compte laissé sans téléphone ni e-mail ; toute autre erreur est rendue telle quelle. */
function erreurContact(e: unknown): unknown {
  const err = e as { code?: string; constraint?: string };
  if (err.code === '23505' && err.constraint === 'utilisateurs_email_key')
    return new ErreurMetier('EMAIL_DEJA_UTILISE');
  if (err.code === '23505' && err.constraint === 'utilisateurs_telephone_key')
    return new ErreurMetier('TELEPHONE_DEJA_UTILISE');
  if (err.code === '23514') return new ErreurMetier('VALIDATION', { champ: 'telephone' });
  return e;
}

const COLONNES_ADMIN = `${COLONNES}, statut, cree_le`;

function sansSecret(u: UtilisateurAvecSecret | null): Utilisateur | null {
  if (!u) return null;
  const { hashMotDePasse: _, ...reste } = u;
  return reste;
}

@Injectable()
export class DepotUtilisateursPg implements DepotUtilisateurs {
  constructor(@Inject(POOL_PG) private readonly pool: pg.Pool) {}

  private async un(sql: string, valeurs: unknown[]): Promise<UtilisateurAvecSecret | null> {
    const { rows } = await this.pool.query<Ligne>(sql, valeurs);
    return rows[0] ? versUtilisateur(rows[0]) : null;
  }

  async parId(id: string) {
    return sansSecret(await this.un(`SELECT ${COLONNES} FROM utilisateurs WHERE id = $1`, [id]));
  }

  async parTelephone(telephone: string) {
    return sansSecret(
      await this.un(`SELECT ${COLONNES} FROM utilisateurs WHERE telephone = $1`, [telephone]),
    );
  }

  parEmail(email: string) {
    return this.un(`SELECT ${COLONNES} FROM utilisateurs WHERE email = $1`, [email]);
  }

  async parGoogle(sub: string) {
    return sansSecret(
      await this.un(`SELECT ${COLONNES} FROM utilisateurs WHERE google_sub = $1`, [sub]),
    );
  }

  async lierGoogle(id: string, sub: string) {
    await this.pool.query(
      'UPDATE utilisateurs SET google_sub = $2, modifie_le = now() WHERE id = $1',
      [id, sub],
    );
  }

  async creer(u: NouvelUtilisateur, evenement: Evenement<'comptes.utilisateur.cree'>) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      await client.query(
        `INSERT INTO utilisateurs
           (id, nom, telephone, email, hash_mot_de_passe, roles, langue, google_sub, photo_url,
            conditions_version, conditions_acceptees_le)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)`,
        [
          u.id,
          u.nom,
          u.telephone ?? null,
          u.email ?? null,
          u.hashMotDePasse ?? null,
          u.roles,
          u.langue,
          u.googleSub ?? null,
          u.photoUrl ?? null,
          u.conditions?.version ?? null,
          u.conditions?.le ?? null,
        ],
      );
      await client.query('INSERT INTO outbox (id, sujet, enveloppe) VALUES ($1, $2, $3)', [
        evenement.id,
        evenement.sujet,
        evenement,
      ]);
      await client.query('COMMIT');
    } catch (e) {
      await client.query('ROLLBACK');
      throw erreurContact(e);
    } finally {
      client.release();
    }
  }

  async accepterConditions(id: string, accord: AccordConditions) {
    return sansSecret(
      await this.un(
        `UPDATE utilisateurs
            SET conditions_version = $2, conditions_acceptees_le = $3, modifie_le = now()
          WHERE id = $1 RETURNING ${COLONNES}`,
        [id, accord.version, accord.le],
      ),
    );
  }

  async supprimer(id: string, evenement: Evenement<'comptes.utilisateur.supprime'>) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      // Les jetons de rafraîchissement partent avec le compte (ON DELETE CASCADE).
      const { rowCount } = await client.query('DELETE FROM utilisateurs WHERE id = $1', [id]);
      if (rowCount)
        await client.query('INSERT INTO outbox (id, sujet, enveloppe) VALUES ($1, $2, $3)', [
          evenement.id,
          evenement.sujet,
          evenement,
        ]);
      await client.query('COMMIT');
      return rowCount === 1;
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  }

  async modifier(id: string, champs: ChampsProfil) {
    const colonnes: Array<[string, unknown]> = [
      ['nom', champs.nom],
      ['langue', champs.langue],
      ['telephone', champs.telephone],
      ['photo_url', champs.photoUrl],
      ['quartier', champs.quartier],
      ['adresse', champs.adresse],
    ];
    const valeurs: unknown[] = [id];
    const sets = ['modifie_le = now()'];
    for (const [col, val] of colonnes) {
      if (val === undefined) continue;
      valeurs.push(val);
      sets.push(`${col} = $${valeurs.length}`);
    }
    try {
      return sansSecret(
        await this.un(
          `UPDATE utilisateurs SET ${sets.join(', ')} WHERE id = $1 RETURNING ${COLONNES}`,
          valeurs,
        ),
      );
    } catch (e) {
      throw erreurContact(e);
    }
  }

  async modifierAdmin(id: string, c: ChampsAdmin) {
    try {
      const { rows } = await this.pool.query<LigneAdmin>(
        `UPDATE utilisateurs SET
            nom = COALESCE($2, nom),
            langue = COALESCE($3, langue),
            telephone = CASE WHEN $4 THEN $5 ELSE telephone END,
            google_sub = CASE WHEN $6 AND email IS DISTINCT FROM $7 THEN NULL ELSE google_sub END,
            email = CASE WHEN $6 THEN $7 ELSE email END,
            modifie_le = now()
          WHERE id = $1
      RETURNING ${COLONNES_ADMIN}`,
        [
          id,
          c.nom ?? null,
          c.langue ?? null,
          c.telephone !== undefined,
          c.telephone ?? null,
          c.email !== undefined,
          c.email ?? null,
        ],
      );
      return rows[0] ? versAdmin(rows[0]) : null;
    } catch (e) {
      throw erreurContact(e);
    }
  }

  async statut(id: string) {
    const { rows } = await this.pool.query<{ statut: StatutCompte }>(
      'SELECT statut FROM utilisateurs WHERE id = $1',
      [id],
    );
    return rows[0]?.statut ?? null;
  }

  async lister(filtres: FiltresComptes, page: number, taillePage: number) {
    const conditions: string[] = [];
    const valeurs: unknown[] = [];
    if (filtres.role) {
      valeurs.push(filtres.role);
      conditions.push(`$${valeurs.length} = ANY (roles)`);
    }
    if (filtres.statut) {
      valeurs.push(filtres.statut);
      conditions.push(`statut = $${valeurs.length}`);
    }
    if (filtres.q) {
      // Les jokers saisis sont neutralisés : la recherche est littérale.
      valeurs.push(`%${filtres.q.replace(/[\\%_]/g, (c) => `\\${c}`)}%`);
      const n = valeurs.length;
      conditions.push(
        `(nom ILIKE $${n} OR coalesce(email, '') ILIKE $${n} OR coalesce(telephone, '') ILIKE $${n})`,
      );
    }
    const ou = conditions.length ? `WHERE ${conditions.join(' AND ')}` : '';
    const [{ rows }, compte] = await Promise.all([
      this.pool.query<LigneAdmin>(
        `SELECT ${COLONNES_ADMIN} FROM utilisateurs ${ou}
         ORDER BY cree_le DESC, id LIMIT $${valeurs.length + 1} OFFSET $${valeurs.length + 2}`,
        [...valeurs, taillePage, (page - 1) * taillePage],
      ),
      this.pool.query<{ total: string }>(
        `SELECT count(*) AS total FROM utilisateurs ${ou}`,
        valeurs,
      ),
    ]);
    return { elements: rows.map(versAdmin), total: Number(compte.rows[0]!.total) };
  }

  async changerStatut(id: string, statut: StatutCompte, motif?: string) {
    const { rows } = await this.pool.query<LigneAdmin>(
      `UPDATE utilisateurs
          SET statut = $2, motif_suspension = $3, statut_modifie_le = now(), modifie_le = now()
        WHERE id = $1
    RETURNING ${COLONNES_ADMIN}`,
      [id, statut, statut === 'suspendu' ? (motif ?? null) : null],
    );
    return rows[0] ? versAdmin(rows[0]) : null;
  }

  async ajouterRole(
    id: string,
    role: Role,
    evenement: (roles: Role[]) => Evenement<'comptes.utilisateur.roles_modifies'>,
  ) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const { rows } = await client.query<{ roles: Role[] }>(
        `UPDATE utilisateurs SET roles = array_append(roles, $2), modifie_le = now()
          WHERE id = $1 AND NOT ($2 = ANY (roles))
      RETURNING roles`,
        [id, role],
      );
      const roles = rows[0]?.roles ?? null;
      if (roles) {
        const e = evenement(roles);
        await client.query('INSERT INTO outbox (id, sujet, enveloppe) VALUES ($1, $2, $3)', [
          e.id,
          e.sujet,
          e,
        ]);
      }
      await client.query('COMMIT');
      return roles;
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  }

  async definirRoles(
    id: string,
    roles: Role[],
    evenement: (roles: Role[]) => Evenement<'comptes.utilisateur.roles_modifies'>,
  ) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const avant = await client.query<{ roles: Role[] }>(
        'SELECT roles FROM utilisateurs WHERE id = $1 FOR UPDATE',
        [id],
      );
      if (!avant.rows[0]) {
        await client.query('ROLLBACK');
        return null;
      }
      const memes =
        avant.rows[0].roles.length === roles.length &&
        roles.every((r) => avant.rows[0]!.roles.includes(r));
      const { rows } = await client.query<LigneAdmin>(
        `UPDATE utilisateurs SET roles = $2, modifie_le = now()
          WHERE id = $1
      RETURNING ${COLONNES_ADMIN}`,
        [id, roles],
      );
      if (!memes) {
        const e = evenement(roles);
        await client.query('INSERT INTO outbox (id, sujet, enveloppe) VALUES ($1, $2, $3)', [
          e.id,
          e.sujet,
          e,
        ]);
      }
      await client.query('COMMIT');
      return versAdmin(rows[0]!);
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  }
}
