import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module.js';
import { Base } from './db/base.js';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  app.enableShutdownHooks();
  await app.get(Base).migrer();
  const port = Number(process.env.PORT ?? 3008);
  await app.listen(port, '0.0.0.0');
  console.log(`Service Avis et rapports prêt sur le port ${port}`);
}

void bootstrap();
