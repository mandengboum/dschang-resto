import { readdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Pool } from 'pg';

/** Applique dans l'ordre les fichiers `migrations/NNN_*.sql` pas encore appliqués. */
export async function migrer(pool: Pool, dossier: string): Promise<string[]> {
  const client = await pool.connect();
  const appliquees: string[] = [];
  try {
    await client.query('SELECT pg_advisory_lock(hashtext($1))', ['paiements-migrations']);
    await client.query(
      'CREATE TABLE IF NOT EXISTS schema_migrations (version text PRIMARY KEY, appliquee_le timestamptz NOT NULL DEFAULT now())',
    );
    const deja = new Set(
      (await client.query<{ version: string }>('SELECT version FROM schema_migrations')).rows.map(
        (r) => r.version,
      ),
    );
    const fichiers = (await readdir(dossier)).filter((f) => /^\d+_.+\.sql$/.test(f)).sort();
    for (const f of fichiers) {
      if (deja.has(f)) continue;
      const sql = await readFile(join(dossier, f), 'utf8');
      await client.query('BEGIN');
      try {
        await client.query(sql);
        await client.query('INSERT INTO schema_migrations (version) VALUES ($1)', [f]);
        await client.query('COMMIT');
        appliquees.push(f);
      } catch (e) {
        await client.query('ROLLBACK');
        throw e;
      }
    }
  } finally {
    await client
      .query('SELECT pg_advisory_unlock(hashtext($1))', ['paiements-migrations'])
      .catch(() => {});
    client.release();
  }
  return appliquees;
}
