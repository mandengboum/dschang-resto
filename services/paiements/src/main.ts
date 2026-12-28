import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { join } from 'node:path';
import pg from 'pg';
import { AppModule } from './app.module.js';
import { lireConfig } from './config.js';
import { creerFournisseurs } from './fournisseurs/registre.js';
import { DepotPostgres } from './infra/depot-postgres.js';
import { creerClientRedis, IdempotenceRedis } from './infra/idempotence-redis.js';
import { migrer } from './infra/migrations.js';
import {
  connecterNats,
  declarerFlux,
  ecouterCommandesCloses,
  publieur,
  SourceCommandesNats,
} from './infra/nats.js';
import { ecouterReservationsARembourser, SourceReservationsNats } from './infra/reservations.js';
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

  const { fournisseurs, simulateur } = creerFournisseurs(config);
  const service = new PaiementsService(
    depot,
    new SourceCommandesNats(nc),
    fournisseurs,
    config.fournisseur,
    new SourceReservationsNats(nc),
  );
  const redis = creerClientRedis(config.redisUrl);

  const app = await NestFactory.create(
    AppModule.avec({ service, idempotence: new IdempotenceRedis(redis) }),
    { rawBody: true },
  );
  app.enableShutdownHooks();

  const minuteurs = [
    setInterval(() => void viderOutbox(), 2000),
    setInterval(() => void service.rattraper(), 30_000),
    setInterval(
      () =>
        void service
          .traiterRemboursements()
          .catch((e: Error) => logger.warn(`Remboursements : ${e.message}`)),
      30_000,
    ),
  ];
  // Le flux de Commandes peut ne pas exister encore : nouvel essai toutes les 5 s.
  let arret = false;
  const ecouter = async (): Promise<void> => {
    try {
      await ecouterCommandesCloses(nc, (id) => service.commandeClose(id));
    } catch (e) {
      if (arret) return;
      logger.warn(`Commandes closes : ${(e as Error).message} ; nouvel essai dans 5 s`);
      setTimeout(() => void ecouter(), 5_000).unref();
    }
  };
  void ecouter();
  const ecouterReservations = async (): Promise<void> => {
    try {
      await ecouterReservationsARembourser(nc, (id) => service.commandeClose(id));
    } catch (e) {
      if (arret) return;
      logger.warn(`Réservations : ${(e as Error).message} ; nouvel essai dans 5 s`);
      setTimeout(() => void ecouterReservations(), 5_000).unref();
    }
  };
  void ecouterReservations();
  process.once('SIGTERM', async () => {
    arret = true;
    minuteurs.forEach(clearInterval);
    simulateur?.arreter();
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
