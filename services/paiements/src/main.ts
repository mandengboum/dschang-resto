import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { Redis } from 'ioredis';
import { join } from 'node:path';
import pg from 'pg';
import { AppModule } from './app.module.js';
import { lireConfig } from './config.js';
import { Simulateur } from './fournisseurs/simulateur.js';
import { DepotPostgres } from './infra/depot-postgres.js';
import { IdempotenceRedis } from './infra/idempotence-redis.js';
import { migrer } from './infra/migrations.js';
import { connecterNats, declarerFlux, publieur, SourceCommandesNats } from './infra/nats.js';
import { PaiementsService } from './paiements.service.js';

async function bootstrap() {
  const config = lireConfig();
  const logger = new Logger('Paiements');

  const pool = new pg.Pool({ connectionString: config.databaseUrl });
  // Une connexion inactive coupée par PostgreSQL ne doit pas arrêter le service.
  pool.on('error', (e) => logger.warn(`PostgreSQL : ${e.message}`));
  const appliquees = await migrer(pool, join(__dirname, '..', 'migrations'));
  if (appliquees.length) logger.log(`Migrations appliquées : ${appliquees.join(', ')}`);

  const nc = await connecterNats(config.natsUrl);
  await declarerFlux(nc);
  const publier = publieur(nc);

  // Outbox : publication immédiate après écriture, et toutes les 2 s en filet de sécurité.
  let enCours = false;
  const viderOutbox = async () => {
    if (enCours) return;
    enCours = true;
    try {
      while ((await depot.publierEnAttente(publier)) > 0);
    } catch (e) {
      logger.warn(`Outbox : ${(e as Error).message}`);
    } finally {
      enCours = false;
    }
  };
  const depot = new DepotPostgres(pool, () => void viderOutbox());

  const simulateur = new Simulateur({
    secret: config.secretSimulateur,
    urlNotification: `${config.urlPublique}/paiements/notifications/simulateur`,
  });
  const service = new PaiementsService(
    depot,
    new SourceCommandesNats(nc),
    new Map([[simulateur.nom, simulateur]]),
    config.fournisseur,
  );
  const redis = new Redis(config.redisUrl, { maxRetriesPerRequest: 2 });

  const app = await NestFactory.create(
    AppModule.avec({ service, idempotence: new IdempotenceRedis(redis) }),
    { rawBody: true },
  );
  app.enableShutdownHooks();

  const minuteurs = [
    setInterval(() => void viderOutbox(), 2000),
    setInterval(() => void service.rattraper(), 30_000),
  ];
  process.once('SIGTERM', async () => {
    minuteurs.forEach(clearInterval);
    simulateur.arreter();
    await app.close();
    await nc.drain();
    redis.disconnect();
    await pool.end();
  });

  await app.listen(config.port, '0.0.0.0');
  void viderOutbox();
  logger.log(
    `Service Paiements prêt sur le port ${config.port} (fournisseur : ${config.fournisseur})`,
  );
}

void bootstrap();
