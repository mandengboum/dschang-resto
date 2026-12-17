import { Logger } from '@nestjs/common';
import pg from 'pg';
import { MIGRATIONS } from './migrations/index.js';

export const POOL_PG = Symbol('POOL_PG');

export function creerPool(url = process.env.DATABASE_URL): pg.Pool {
  return new pg.Pool({
    connectionString: url ?? 'postgres://resto:resto_dev@localhost:5432/comptes',
    max: 10,
  });
}

/** Applique les migrations manquantes ; un verrou consultatif évite deux instances en parallèle. */
export async function migrer(pool: pg.Pool): Promise<string[]> {
  const client = await pool.connect();
  const appliquees: string[] = [];
  try {
    await client.query('SELECT pg_advisory_lock(4201)');
    await client.query(
      'CREATE TABLE IF NOT EXISTS schema_migrations (version text PRIMARY KEY, appliquee_le timestamptz NOT NULL DEFAULT now())',
    );
    const { rows } = await client.query<{ version: string }>(
      'SELECT version FROM schema_migrations',
    );
    const faites = new Set(rows.map((r) => r.version));
    for (const m of MIGRATIONS) {
      if (faites.has(m.version)) continue;
      await client.query('BEGIN');
      try {
        await client.query(m.sql);
        await client.query('INSERT INTO schema_migrations (version) VALUES ($1)', [m.version]);
        await client.query('COMMIT');
        appliquees.push(m.version);
      } catch (e) {
        await client.query('ROLLBACK');
        throw e;
      }
    }
  } finally {
    await client.query('SELECT pg_advisory_unlock(4201)').catch(() => undefined);
    client.release();
  }
  if (appliquees.length) new Logger('Migrations').log(`Appliquées : ${appliquees.join(', ')}`);
  return appliquees;
}
