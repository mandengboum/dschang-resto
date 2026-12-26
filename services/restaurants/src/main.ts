import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule, configurerApp } from './app.module.js';
import { Base } from './base/base.js';

async function bootstrap() {
  const base = new Base(
    process.env.DATABASE_URL ?? 'postgres://resto:resto_dev@localhost:5432/restaurants',
  );
  const migrees = await base.migrer();
  if (migrees.length) console.log(`Migrations appliquées : ${migrees.join(', ')}`);
  if (process.env.SEED_DEMO === 'true') await base.chargerDemo();

  const app = configurerApp(
    await NestFactory.create<NestExpressApplication>(
      AppModule.avec({ base, natsUrl: process.env.NATS_URL }),
    ),
  );
  app.enableShutdownHooks();
  const port = Number(process.env.PORT ?? 3002);
  await app.listen(port, '0.0.0.0');
  console.log(`Service Restaurants prêt sur le port ${port}`);
}

void bootstrap();
