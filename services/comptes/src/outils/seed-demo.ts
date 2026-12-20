import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../app.module.js';
import { creerComptesDemo } from './amorcage.js';

// Crée les comptes de démo à ids fixes (voir README). Idempotent : un compte déjà présent est laissé tel quel.
//   pnpm --filter @resto/comptes seed:demo
// Le service le fait aussi au démarrage quand SEED_DEMO=true.
// Mots de passe publics : ne jamais lancer sur un serveur ouvert à de vrais utilisateurs.
async function principal() {
  const app = await NestFactory.createApplicationContext(AppModule, { logger: ['error', 'warn'] });
  try {
    await creerComptesDemo(app);
  } finally {
    await app.close();
  }
}

void principal();
