import {
  Module,
  type DynamicModule,
  type MiddlewareConsumer,
  type NestModule,
} from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import { BASE, Base } from './base/base.js';
import { middlewareContexte } from './commun/contexte.js';
import { FiltreErreurs } from './commun/erreurs.js';
import { HealthController } from './health/health.controller.js';
import { BusNats, NATS_URL, REESSAI_AVIS_MS } from './nats/bus.js';
import { RestaurantsController } from './restaurants/restaurants.controller.js';
import { HORLOGE, RestaurantsService, type Horloge } from './restaurants/restaurants.service.js';

export interface OptionsApp {
  base: Base;
  horloge?: Horloge;
  /** Sans URL : ni requêtes internes ni publication des événements (tests). */
  natsUrl?: string;
  /** Délai entre deux tentatives d'abonnement au flux AVIS (5 s par défaut). */
  reessaiAvisMs?: number;
}

@Module({})
export class AppModule implements NestModule {
  static avec({ base, horloge, natsUrl, reessaiAvisMs }: OptionsApp): DynamicModule {
    return {
      module: AppModule,
      controllers: [HealthController, RestaurantsController],
      providers: [
        { provide: BASE, useValue: base },
        { provide: HORLOGE, useValue: horloge ?? { maintenant: () => new Date() } },
        { provide: APP_FILTER, useClass: FiltreErreurs },
        { provide: NATS_URL, useValue: natsUrl },
        { provide: REESSAI_AVIS_MS, useValue: reessaiAvisMs ?? 5000 },
        RestaurantsService,
        BusNats,
      ],
    };
  }

  configure(consumer: MiddlewareConsumer) {
    consumer.apply(middlewareContexte).forRoutes('*path');
  }
}
