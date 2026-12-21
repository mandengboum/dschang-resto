import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../app.module.js';
import { ADMIN_EMAIL_DEFAUT, creerAdmin } from './amorcage.js';

// Crée le compte administrateur (aucune API publique ne donne le rôle admin).
//   ADMIN_EMAIL=... ADMIN_MOT_DE_PASSE=... ADMIN_NOM=... pnpm --filter @resto/comptes seed:admin
// Le service le fait aussi au démarrage quand ADMIN_EMAIL et ADMIN_MOT_DE_PASSE sont définis.
// Si l'e-mail existe déjà, ajoute seulement le rôle admin (le mot de passe n'est pas modifié).
async function principal() {
  const email = process.env.ADMIN_EMAIL?.trim() || ADMIN_EMAIL_DEFAUT;
  const motDePasse = process.env.ADMIN_MOT_DE_PASSE;
  if (!motDePasse || motDePasse.length < 12) {
    console.error('ADMIN_MOT_DE_PASSE (12 caractères min.) est requis.');
    process.exit(1);
  }
  const app = await NestFactory.createApplicationContext(AppModule, { logger: ['error', 'warn'] });
  try {
    await creerAdmin(app, {
      email,
      motDePasse,
      ...(process.env.ADMIN_NOM ? { nom: process.env.ADMIN_NOM } : {}),
    });
  } finally {
    await app.close();
  }
}

void principal();
