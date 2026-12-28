import { Module } from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import { AbonnementsNats } from './nats/abonnements.js';
import { PlanificateurClotures } from './reservations/planificateur.js';
import { Base } from './db/base.js';
import { RelaisOutbox } from './evenements/outbox.js';
import { PUBLICATEUR } from './evenements/publicateur.js';
import { PublicateurJetStream } from './evenements/publicateur-jetstream.js';
import { HealthController } from './health/health.controller.js';
import { FiltreErreurs } from './http/filtre-erreurs.js';
import { Idempotence } from './idempotence/idempotence.js';
import { MAGASIN_IDEMPOTENCE } from './idempotence/magasin.js';
import { MagasinIdempotenceRedis } from './idempotence/magasin-redis.js';
import { DepotReservations } from './reservations/depot.js';
import { ReservationsController } from './reservations/reservations.controller.js';
import { HORLOGE, ReservationsService } from './reservations/reservations.service.js';
import { ConnexionNats } from './restaurants/nats.js';
import { SOURCE_RESTAURANTS } from './restaurants/source-restaurants.js';
import { SourceRestaurantsNats } from './restaurants/source-restaurants-nats.js';

@Module({
  controllers: [HealthController, ReservationsController],
  providers: [
    { provide: Base, useFactory: () => new Base() },
    ConnexionNats,
    { provide: SOURCE_RESTAURANTS, useClass: SourceRestaurantsNats },
    { provide: PUBLICATEUR, useClass: PublicateurJetStream },
    { provide: MAGASIN_IDEMPOTENCE, useClass: MagasinIdempotenceRedis },
    { provide: HORLOGE, useValue: () => new Date() },
    { provide: APP_FILTER, useClass: FiltreErreurs },
    DepotReservations,
    ReservationsService,
    Idempotence,
    RelaisOutbox,
    AbonnementsNats,
    PlanificateurClotures,
  ],
})
export class AppModule {}
