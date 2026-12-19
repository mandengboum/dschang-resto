import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import pg from 'pg';
import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';

// Les colonnes `date` restent des chaînes AAAA-MM-JJ (heure locale de Dschang), sans conversion en Date JS.
pg.types.setTypeParser(pg.types.builtins.DATE, (v) => v);

export const URL_BASE_PAR_DEFAUT = 'postgres://resto:resto_dev@localhost:5432/avis_rapports';

/** Dossier `migrations/` du service, depuis `dist/` comme depuis `.test-dist/`. */
export async function dossierMigrations(): Promise<string> {
  let dossier = __dirname;
  for (let i = 0; i < 5; i++) {
    const candidat = path.join(dossier, 'migrations');
    try {
      await readdir(candidat);
      return candidat;
    } catch {
      dossier = path.dirname(dossier);
    }
  }
  throw new Error('Dossier migrations/ introuvable');
}

@Injectable()
export class Base implements OnModuleDestroy {
  private readonly logger = new Logger('Base');
  readonly pool: pg.Pool;

  constructor(url: string = process.env.DATABASE_URL ?? URL_BASE_PAR_DEFAUT) {
    this.pool = new pg.Pool({ connectionString: url, max: Number(process.env.PG_POOL_MAX ?? 10) });
  }

  /** Exécute `travail` dans une transaction ; annule tout en cas d'erreur. */
  async transaction<T>(travail: (client: pg.PoolClient) => Promise<T>): Promise<T> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const resultat = await travail(client);
      await client.query('COMMIT');
      return resultat;
    } catch (e) {
      await client.query('ROLLBACK').catch(() => undefined);
      throw e;
    } finally {
      client.release();
    }
  }

  /** Applique, dans l'ordre, les fichiers `migrations/NNN_*.sql` pas encore appliqués. */
  async migrer(): Promise<void> {
    const dossier = await dossierMigrations();
    const fichiers = (await readdir(dossier)).filter((f) => /^\d+_.+\.sql$/.test(f)).sort();
    await this.transaction(async (c) => {
      // Un seul migrateur à la fois, même avec plusieurs instances du service.
      await c.query('SELECT pg_advisory_xact_lock(424242)');
      await c.query(
        'CREATE TABLE IF NOT EXISTS schema_migrations (version text PRIMARY KEY, applique_le timestamptz NOT NULL DEFAULT now())',
      );
      const { rows } = await c.query<{ version: string }>('SELECT version FROM schema_migrations');
      const faites = new Set(rows.map((r) => r.version));
      for (const f of fichiers) {
        if (faites.has(f)) continue;
        await c.query(await readFile(path.join(dossier, f), 'utf8'));
        await c.query('INSERT INTO schema_migrations (version) VALUES ($1)', [f]);
        this.logger.log(`Migration appliquée : ${f}`);
      }
    });
  }

  async onModuleDestroy() {
    await this.pool.end();
  }
}
