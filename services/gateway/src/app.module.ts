import { MiddlewareConsumer, Module, NestModule } from '@nestjs/common';
import { AuthModule } from './auth/auth.module.js';
import { HealthController } from './health/health.controller.js';
import { RelaisMiddleware } from './relais/relais.middleware.js';

// La passerelle ne possède aucune donnée : elle vérifie le jeton puis relaie
// /api/v1 vers le service propriétaire (voir src/relais/routes.ts).
@Module({ imports: [AuthModule], controllers: [HealthController] })
export class AppModule implements NestModule {
  configure(consumer: MiddlewareConsumer) {
    consumer.apply(RelaisMiddleware).forRoutes('*');
  }
}
