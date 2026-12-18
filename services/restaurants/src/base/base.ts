import { readdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';
import pg from 'pg';

export const BASE = Symbol('BASE');

/** Racine du service (contient migrations/ et seed/), que le code tourne depuis dist/ ou .test-dist/. */
export const RACINE_SERVICE = join(
  __dirname,
  '..',
  '..',
  __dirname.includes('.test-dist') ? '..' : '',
);

export interface Executant {
  query<T extends pg.QueryResultRow = pg.QueryResultRow>(
    sql: string,
    params?: unknown[],
  ): Promise<pg.QueryResult<T>>;
}

export class Base {
  readonly pool: pg.Pool;

  constructor(urlConnexion: string) {
    this.pool = new pg.Pool({ connectionString: urlConnexion, max: 10 });
  }

  query<T extends pg.QueryResultRow = pg.QueryResultRow>(sql: string, params: unknown[] = []) {
    return this.pool.query<T>(sql, params);
  }

  async transaction<T>(travail: (client: pg.PoolClient) => Promise<T>): Promise<T> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const r = await travail(client);
      await client.query('COMMIT');
      return r;
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  }

  /** Applique dans l'ordre les fichiers migrations/NNN_*.sql pas encore passés. */
  async migrer(dossier = join(RACINE_SERVICE, 'migrations')): Promise<string[]> {
    const fichiers = (await readdir(dossier)).filter((f) => /^\d+_.+\.sql$/.test(f)).sort();
    const appliquees: string[] = [];
    await this.transaction(async (c) => {
      // Verrou : deux instances qui démarrent ensemble ne migrent pas en même temps.
      await c.query('SELECT pg_advisory_xact_lock(3002)');
      await c.query(
        'CREATE TABLE IF NOT EXISTS schema_migrations (version text PRIMARY KEY, appliquee_le timestamptz NOT NULL DEFAULT now())',
      );
      const { rows } = await c.query<{ version: string }>('SELECT version FROM schema_migrations');
      const faites = new Set(rows.map((r) => r.version));
      for (const f of fichiers) {
        if (faites.has(f)) continue;
        await c.query(await readFile(join(dossier, f), 'utf8'));
        await c.query('INSERT INTO schema_migrations (version) VALUES ($1)', [f]);
        appliquees.push(f);
      }
    });
    return appliquees;
  }

  /** Restaurants de démo (idempotent). */
  async chargerDemo(fichier = join(RACINE_SERVICE, 'seed', 'demo.sql')) {
    await this.transaction(async (c) => {
      await c.query(await readFile(fichier, 'utf8'));
    });
  }

  fermer() {
    return this.pool.end();
  }
}
