import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../app.module.js';
import { ComptesService } from '../domaine/comptes.service.js';
import { DEPOT_UTILISATEURS, type DepotUtilisateurs } from '../domaine/modele.js';
import bcrypt from 'bcryptjs';
import { randomUUID } from 'node:crypto';

// Crée le compte administrateur (aucune API publique ne donne le rôle admin).
//   ADMIN_EMAIL=... ADMIN_MOT_DE_PASSE=... ADMIN_NOM=... pnpm --filter @resto/comptes seed:admin
// Si l'e-mail existe déjà, ajoute seulement le rôle admin (le mot de passe n'est pas modifié).
async function principal() {
  const email = process.env.ADMIN_EMAIL?.trim().toLowerCase();
  const motDePasse = process.env.ADMIN_MOT_DE_PASSE;
  const nom = process.env.ADMIN_NOM?.trim() || 'Administrateur';
  if (!email || !motDePasse || motDePasse.length < 12) {
    console.error('ADMIN_EMAIL et ADMIN_MOT_DE_PASSE (12 caractères min.) sont requis.');
    process.exit(1);
  }
  const app = await NestFactory.createApplicationContext(AppModule, { logger: ['error', 'warn'] });
  try {
    const depot = app.get<DepotUtilisateurs>(DEPOT_UTILISATEURS);
    const existant = await depot.parEmail(email);
    if (existant) {
      await depot.ajouterRole(existant.id, 'admin', (roles) => ({
        id: randomUUID(),
        sujet: 'comptes.utilisateur.roles_modifies',
        version: 1,
        produitLe: new Date().toISOString(),
        donnees: { utilisateurId: existant.id, roles },
      }));
      console.log(`Rôle admin ajouté à ${email}.`);
    } else {
      await app
        .get(ComptesService)
        .creer(
          { nom, email, roles: ['admin'], hashMotDePasse: await bcrypt.hash(motDePasse, 12) },
          { langue: 'fr' },
        );
      console.log(`Compte admin ${email} créé.`);
    }
  } finally {
    await app.close();
  }
}

void principal();
