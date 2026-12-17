import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import bcrypt from 'bcryptjs';
import { AppModule } from '../app.module.js';
import { ComptesService } from '../domaine/comptes.service.js';
import { DEPOT_UTILISATEURS, type DepotUtilisateurs } from '../domaine/modele.js';
import { COMPTES_DEMO } from './comptes-demo.js';

// Crée les comptes de démo à ids fixes (voir README). Idempotent : un compte déjà présent est laissé tel quel.
//   pnpm --filter @resto/comptes seed:demo
// Mots de passe publics : ne jamais lancer sur un serveur ouvert à de vrais utilisateurs.
async function principal() {
  const app = await NestFactory.createApplicationContext(AppModule, { logger: ['error', 'warn'] });
  try {
    const depot = app.get<DepotUtilisateurs>(DEPOT_UTILISATEURS);
    const comptes = app.get(ComptesService);
    for (const c of COMPTES_DEMO) {
      if (await depot.parId(c.id)) {
        console.log(`Déjà présent : ${c.email} (${c.id})`);
        continue;
      }
      await comptes.creer(
        {
          id: c.id,
          nom: c.nom,
          email: c.email,
          telephone: c.telephone,
          roles: c.roles,
          hashMotDePasse: await bcrypt.hash(c.motDePasse, 10),
        },
        { langue: 'fr' },
      );
      console.log(`Créé : ${c.email} (${c.roles.join(', ')}, ${c.id})`);
    }
  } finally {
    await app.close();
  }
}

void principal();
