import {
  Module,
  type DynamicModule,
  type MiddlewareConsumer,
  type NestModule,
} from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { BASE, Base } from './base/base.js';
import { middlewareContexte } from './commun/contexte.js';
import { FiltreErreurs } from './commun/erreurs.js';
import { HealthController } from './health/health.controller.js';
import { ImagesController, ImagesService } from './images/images.js';
import { BusNats, CONFIG_NATS, type ConfigNats } from './nats/bus.js';
import { RestaurantsController } from './restaurants/restaurants.controller.js';
import { HORLOGE, RestaurantsService, type Horloge } from './restaurants/restaurants.service.js';

export interface OptionsApp {
  base: Base;
  horloge?: Horloge;
  /** Sans URL : ni requêtes internes ni publication des événements (tests). */
  natsUrl?: string;
  /** Délai entre deux tentatives d'abonnement au flux AVIS (5 s par défaut). */
  reessaiAvisMs?: number;
  /** Tests : isole sujets, flux et consommateur (voir ConfigNats). */
  espaceNats?: string;
}

/** Corps JSON jusqu'à 4 Mo : une photo de 2 Mo pèse environ 2,7 Mo en base64. */
export function configurerApp(app: NestExpressApplication) {
  app.useBodyParser('json', { limit: '4mb' });
  return app;
}

@Module({})
export class AppModule implements NestModule {
  static avec({ base, horloge, natsUrl, reessaiAvisMs, espaceNats }: OptionsApp): DynamicModule {
    return {
      module: AppModule,
      controllers: [HealthController, RestaurantsController, ImagesController],
      providers: [
        { provide: BASE, useValue: base },
        { provide: HORLOGE, useValue: horloge ?? { maintenant: () => new Date() } },
        { provide: APP_FILTER, useClass: FiltreErreurs },
        {
          provide: CONFIG_NATS,
          useValue: {
            url: natsUrl,
            espace: espaceNats,
            reessaiAvisMs: reessaiAvisMs ?? 5000,
          } satisfies ConfigNats,
        },
        RestaurantsService,
        ImagesService,
        BusNats,
      ],
    };
  }

  configure(consumer: MiddlewareConsumer) {
    consumer.apply(middlewareContexte).forRoutes('*path');
  }
}
