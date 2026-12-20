import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module.js';
import { optionsCors } from './cors.js';

async function bootstrap() {
  const app = await NestFactory.create(AppModule, { bodyParser: false });
  app.enableCors(optionsCors());
  app.setGlobalPrefix('api/v1', { exclude: ['health'] });
  // Derrière le proxy de l'hébergeur : l'IP du client (limite de débit) vient de X-Forwarded-For.
  // TRUST_PROXY = nombre de proxys de confiance devant la passerelle (0 en accès direct).
  app
    .getHttpAdapter()
    .getInstance()
    .set('trust proxy', Number(process.env.TRUST_PROXY ?? 1));
  app.enableShutdownHooks();
  const port = Number(process.env.PORT ?? 3000);
  await app.listen(port, '0.0.0.0');
  console.log(`Passerelle API prête sur le port ${port}`);
}

void bootstrap();
