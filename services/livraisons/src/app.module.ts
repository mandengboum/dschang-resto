import { Module } from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import { Base } from './db/base.js';
import { Depot } from './depot.js';
import { RelaisOutbox } from './evenements/outbox.js';
import { PUBLICATEUR } from './evenements/publicateur.js';
import { PublicateurJetStream } from './evenements/publicateur-jetstream.js';
import { SOURCES } from './externe/sources.js';
import { SourcesNats } from './externe/sources-nats.js';
import { HealthController } from './health/health.controller.js';
import { CoursesController, LivreursController } from './http/controleurs.js';
import { FiltreErreurs } from './http/filtre-erreurs.js';
import { CoursesService } from './metier/courses.service.js';
import { Droits } from './metier/droits.js';
import { LivreursService } from './metier/livreurs.service.js';
import { AbonnementsNats } from './nats/abonnements.js';
import { ConnexionNats } from './nats/connexion.js';
import { RepondeurRequetes } from './nats/repondeur.js';

@Module({
  controllers: [HealthController, LivreursController, CoursesController],
  providers: [
    { provide: Base, useFactory: () => new Base() },
    ConnexionNats,
    { provide: SOURCES, useClass: SourcesNats },
    { provide: PUBLICATEUR, useClass: PublicateurJetStream },
    { provide: APP_FILTER, useClass: FiltreErreurs },
    Depot,
    Droits,
    LivreursService,
    CoursesService,
    RelaisOutbox,
    RepondeurRequetes,
    AbonnementsNats,
  ],
})
export class AppModule {}
