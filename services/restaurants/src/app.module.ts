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
import { BusNats, NATS_URL } from './nats/bus.js';
import { RestaurantsController } from './restaurants/restaurants.controller.js';
import { HORLOGE, RestaurantsService, type Horloge } from './restaurants/restaurants.service.js';

export interface OptionsApp {
  base: Base;
  horloge?: Horloge;
  /** Sans URL : ni requêtes internes ni publication des événements (tests). */
  natsUrl?: string;
}

@Module({})
export class AppModule implements NestModule {
  static avec({ base, horloge, natsUrl }: OptionsApp): DynamicModule {
    return {
      module: AppModule,
      controllers: [HealthController, RestaurantsController],
      providers: [
        { provide: BASE, useValue: base },
        { provide: HORLOGE, useValue: horloge ?? { maintenant: () => new Date() } },
        { provide: APP_FILTER, useClass: FiltreErreurs },
        { provide: NATS_URL, useValue: natsUrl },
        RestaurantsService,
        BusNats,
      ],
    };
  }

  configure(consumer: MiddlewareConsumer) {
    consumer.apply(middlewareContexte).forRoutes('*path');
  }
}
