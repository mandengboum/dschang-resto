import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule, configurerApp } from './app.module.js';
import { Base } from './base/base.js';
import { Cloudinary, lireCompte } from './medias/cloudinary.js';

/** Une clé mal copiée ne doit pas empêcher la plateforme de démarrer. */
function cloudinaryConfigure() {
  try {
    const compte = lireCompte(process.env.CLOUDINARY_URL);
    console.log(`Photos et vidéos : ${compte ? 'Cloudinary' : 'PostgreSQL (CLOUDINARY_URL vide)'}`);
    return compte && new Cloudinary(compte);
  } catch (e) {
    console.error(`${(e as Error).message}. Photos et vidéos : PostgreSQL`);
    return undefined;
  }
}

async function bootstrap() {
  const base = new Base(
    process.env.DATABASE_URL ?? 'postgres://resto:resto_dev@localhost:5432/restaurants',
  );
  const migrees = await base.migrer();
  if (migrees.length) console.log(`Migrations appliquées : ${migrees.join(', ')}`);
  if (process.env.SEED_DEMO === 'true') await base.chargerDemo();

  const app = configurerApp(
    await NestFactory.create<NestExpressApplication>(
      AppModule.avec({
        base,
        natsUrl: process.env.NATS_URL,
        cloudinary: cloudinaryConfigure(),
      }),
    ),
  );
  app.enableShutdownHooks();
  const port = Number(process.env.PORT ?? 3002);
  await app.listen(port, '0.0.0.0');
  console.log(`Service Restaurants prêt sur le port ${port}`);
}

void bootstrap();
