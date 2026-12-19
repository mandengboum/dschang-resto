import { MiddlewareConsumer, Module, NestModule } from '@nestjs/common';
import { AuthModule } from './auth/auth.module.js';
import { FluxController } from './flux/flux.controller.js';
import { SOURCE_COMMANDES } from './flux/source-commandes.js';
import { HealthController } from './health/health.controller.js';
import { LIMITEUR, LimiteurRedis } from './limite/limiteur.js';
import { SourceCommandesNats } from './nats/source-commandes-nats.js';
import { RelaisMiddleware } from './relais/relais.middleware.js';

// La passerelle ne possède aucune donnée : elle vérifie le jeton puis relaie
// /api/v1 vers le service propriétaire (voir src/relais/routes.ts). Elle sert
// elle-même les flux SSE des commandes, à partir de NATS.
@Module({
  imports: [AuthModule],
  controllers: [HealthController, FluxController],
  providers: [
    { provide: SOURCE_COMMANDES, useClass: SourceCommandesNats },
    { provide: LIMITEUR, useClass: LimiteurRedis },
  ],
})
export class AppModule implements NestModule {
  configure(consumer: MiddlewareConsumer) {
    consumer.apply(RelaisMiddleware).forRoutes('*');
  }
}
