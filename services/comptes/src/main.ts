import 'reflect-metadata';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module.js';
import { amorcer } from './outils/amorcage.js';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  app.enableShutdownHooks();
  const logger = new Logger('Comptes');
  // Comptes de démo (SEED_DEMO=true) et admin (ADMIN_EMAIL) : un échec n'empêche pas le démarrage.
  await amorcer(app, process.env).catch((e: Error) => logger.error(`Amorçage : ${e.message}`));
  const port = Number(process.env.PORT ?? 3001);
  await app.listen(port, '0.0.0.0');
  console.log(`Service Comptes prêt sur le port ${port}`);
}

void bootstrap();
