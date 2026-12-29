import { Module } from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import { CommandesController } from './commandes/commandes.controller.js';
import { CommandesService } from './commandes/commandes.service.js';
import { DepotCommandes } from './commandes/depot.js';
import { SurveillanceRetards } from './commandes/surveillance-retards.js';
import { Base } from './db/base.js';
import { RelaisOutbox } from './evenements/outbox.js';
import { PUBLICATEUR } from './evenements/publicateur.js';
import { PublicateurJetStream } from './evenements/publicateur-jetstream.js';
import { HealthController } from './health/health.controller.js';
import { FiltreErreurs } from './http/filtre-erreurs.js';
import { Idempotence } from './idempotence/idempotence.js';
import { MAGASIN_IDEMPOTENCE } from './idempotence/magasin.js';
import { MagasinIdempotenceRedis } from './idempotence/magasin-redis.js';
import { TraitementCourses } from './livraisons/traitement-courses.js';
import { TraitementSuppressions } from './comptes/traitement-suppressions.js';
import { AbonnementsNats } from './nats/abonnements.js';
import { ConnexionNats } from './nats/connexion.js';
import { RepondeurRequetes } from './nats/repondeur.js';
import { TraitementPaiements } from './paiements/traitement-paiements.js';
import { SOURCE_RESTAURANTS } from './restaurants/source-restaurants.js';
import { SourceRestaurantsNats } from './restaurants/source-restaurants-nats.js';

@Module({
  controllers: [HealthController, CommandesController],
  providers: [
    { provide: Base, useFactory: () => new Base() },
    ConnexionNats,
    { provide: SOURCE_RESTAURANTS, useClass: SourceRestaurantsNats },
    { provide: PUBLICATEUR, useClass: PublicateurJetStream },
    { provide: MAGASIN_IDEMPOTENCE, useClass: MagasinIdempotenceRedis },
    { provide: APP_FILTER, useClass: FiltreErreurs },
    DepotCommandes,
    SurveillanceRetards,
    CommandesService,
    Idempotence,
    RelaisOutbox,
    RepondeurRequetes,
    TraitementPaiements,
    TraitementCourses,
    TraitementSuppressions,
    AbonnementsNats,
  ],
})
export class AppModule {}
