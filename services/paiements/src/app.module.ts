import { Module, type DynamicModule } from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import { FiltreErreurs } from './erreurs.js';
import { HealthController } from './health.controller.js';
import { MAGASIN_IDEMPOTENCE, SERVICE_PAIEMENTS } from './http/jetons.js';
import { PaiementsController } from './http/paiements.controller.js';
import type { PaiementsService } from './paiements.service.js';
import type { MagasinIdempotence } from './ports.js';

export interface Adaptateurs {
  service: PaiementsService;
  idempotence: MagasinIdempotence;
}

/** Module HTTP ; les adaptateurs (PostgreSQL, Redis, NATS ou doubles de test) sont injectés. */
@Module({})
export class AppModule {
  static avec(a: Adaptateurs): DynamicModule {
    return {
      module: AppModule,
      controllers: [HealthController, PaiementsController],
      providers: [
        { provide: SERVICE_PAIEMENTS, useValue: a.service },
        { provide: MAGASIN_IDEMPOTENCE, useValue: a.idempotence },
        { provide: APP_FILTER, useClass: FiltreErreurs },
      ],
    };
  }
}
