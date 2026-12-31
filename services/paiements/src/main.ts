import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { ReveilOutbox } from '@resto/base-mongo';
import { AppModule } from './app.module.js';
import { lireConfig } from './config.js';
import { Base } from './db/base.js';
import { creerFournisseurs } from './fournisseurs/registre.js';
import { DepotMongo } from './infra/depot-mongo.js';
import { DepotVersements } from './infra/depot-versements.js';
import { creerClientRedis, IdempotenceRedis } from './infra/idempotence-redis.js';
import {
  connecterNats,
  declarerFlux,
  ecouterCommandesCloses,
  ecouterGains,
  ecouterPrimes,
  ecouterReclamations,
  publieur,
  SourceCommandesNats,
  SourceComptesLivreursNats,
} from './infra/nats.js';
import { ecouterReservationsARembourser, SourceReservationsNats } from './infra/reservations.js';
import { PaiementsService } from './paiements.service.js';
import { VersementsService } from './versements.service.js';

async function bootstrap() {
  const config = lireConfig();
  const logger = new Logger('Paiements');

  const base = new Base();
  await base.migrer();

  const nc = await connecterNats(config.natsUrl);
  await declarerFlux(nc);

  // Outbox : publication dès qu'une transaction ajoute un événement, et à intervalle régulier.
  const outbox = new ReveilOutbox(
    base,
    publieur(nc),
    (e, erreur) => logger.warn(`Publication reportée (${e.sujet}) : ${erreur.message}`),
    (erreur) => logger.warn(`Outbox illisible : ${erreur.message}`),
  );
  const depot = new DepotMongo(base);

  const { fournisseurs, simulateur } = creerFournisseurs(config);
  const service = new PaiementsService(
    depot,
    new SourceCommandesNats(nc),
    fournisseurs,
    config.fournisseur,
    new SourceReservationsNats(nc),
  );
  const versements = new VersementsService(
    new DepotVersements(base),
    new SourceComptesLivreursNats(nc),
    fournisseurs,
    config.fournisseur,
  );
  const redis = creerClientRedis(config.redisUrl);

  const app = await NestFactory.create(
    AppModule.avec({ service, idempotence: new IdempotenceRedis(redis) }),
    { rawBody: true },
  );
  app.enableShutdownHooks();

  const minuteurs = [
    setInterval(() => void service.rattraper(), 30_000),
    setInterval(
      () =>
        void service
          .traiterRemboursements()
          .catch((e: Error) => logger.warn(`Remboursements : ${e.message}`)),
      30_000,
    ),
    setInterval(
      () =>
        void versements
          .traiter()
          .catch((e: Error) => logger.warn(`Versements aux livreurs : ${e.message}`)),
      30_000,
    ),
  ];
  // Les flux de Commandes, de Réservations et de Livraisons peuvent ne pas exister encore : nouvel essai toutes les 5 s.
  let arret = false;
  const ecouter = async (nom: string, demarrer: () => Promise<unknown>): Promise<void> => {
    try {
      await demarrer();
    } catch (e) {
      if (arret) return;
      logger.warn(`${nom} : ${(e as Error).message} ; nouvel essai dans 5 s`);
      setTimeout(() => void ecouter(nom, demarrer), 5_000).unref();
    }
  };
  const rembourser = (id: string) => service.commandeClose(id);
  void ecouter('Commandes closes', () => ecouterCommandesCloses(nc, rembourser));
  void ecouter('Réclamations', () => ecouterReclamations(nc, rembourser));
  void ecouter('Gains des livreurs', () => ecouterGains(nc, (d) => versements.surGain(d)));
  void ecouter('Primes des livreurs', () => ecouterPrimes(nc, (d) => versements.surPrime(d)));
  void ecouter('Réservations à rembourser', () => ecouterReservationsARembourser(nc, rembourser));
  process.once('SIGTERM', async () => {
    arret = true;
    minuteurs.forEach(clearInterval);
    simulateur?.arreter();
    await app.close();
    await outbox.arreter();
    await nc.drain();
    redis.disconnect();
    await base.fermer();
  });

  await app.listen(config.port, '0.0.0.0');
  outbox.demarrer();
  logger.log(
    `Service Paiements prêt sur le port ${config.port} (fournisseur : ${config.fournisseur})`,
  );
}

void bootstrap();
