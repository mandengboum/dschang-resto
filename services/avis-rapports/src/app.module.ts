import { Module } from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import { AvisController } from './avis/avis.controller.js';
import { AvisService } from './avis/avis.service.js';
import { DepotAvis } from './avis/depot.js';
import { Base } from './db/base.js';
import { RelaisOutbox } from './evenements/outbox.js';
import { PUBLICATEUR } from './evenements/publicateur.js';
import { PublicateurJetStream } from './evenements/publicateur-jetstream.js';
import { HealthController } from './health/health.controller.js';
import { FiltreErreurs } from './http/filtre-erreurs.js';
import { ConnexionNats } from './nats/connexion.js';
import { RapportsController } from './rapports/rapports.controller.js';
import { CalculStatistiques } from './rapports/statistiques.js';
import { SOURCES } from './sources/sources.js';
import { SourcesNats } from './sources/sources-nats.js';
import { ConsommateursVentes } from './ventes/consommateurs.js';
import { ProjectionVentes } from './ventes/projection.js';

@Module({
  controllers: [HealthController, AvisController, RapportsController],
  providers: [
    { provide: Base, useFactory: () => new Base() },
    ConnexionNats,
    { provide: SOURCES, useClass: SourcesNats },
    { provide: PUBLICATEUR, useClass: PublicateurJetStream },
    { provide: APP_FILTER, useClass: FiltreErreurs },
    DepotAvis,
    AvisService,
    CalculStatistiques,
    RelaisOutbox,
    ProjectionVentes,
    ConsommateursVentes,
  ],
})
export class AppModule {}
