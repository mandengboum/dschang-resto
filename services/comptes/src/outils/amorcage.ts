import type { INestApplicationContext } from '@nestjs/common';
import bcrypt from 'bcryptjs';
import { randomUUID } from 'node:crypto';
import { ComptesService } from '../domaine/comptes.service.js';
import { DEPOT_UTILISATEURS, type DepotUtilisateurs } from '../domaine/modele.js';
import { COMPTES_DEMO } from './comptes-demo.js';

/** Crée les comptes de démo à ids fixes. Idempotent : un compte présent est laissé tel quel. */
export async function creerComptesDemo(app: INestApplicationContext, journal = console.log) {
  const depot = app.get<DepotUtilisateurs>(DEPOT_UTILISATEURS);
  const comptes = app.get(ComptesService);
  for (const c of COMPTES_DEMO) {
    if (await depot.parId(c.id)) continue;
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
    journal(`Compte de démo créé : ${c.email} (${c.roles.join(', ')})`);
  }
}

/**
 * Crée le compte administrateur, ou ajoute le rôle admin si l'e-mail existe déjà
 * (le mot de passe n'est alors pas modifié). Idempotent.
 */
export async function creerAdmin(
  app: INestApplicationContext,
  a: { email: string; motDePasse: string; nom?: string },
  journal = console.log,
) {
  const email = a.email.trim().toLowerCase();
  if (a.motDePasse.length < 12) throw new Error('ADMIN_MOT_DE_PASSE : 12 caractères minimum');
  const depot = app.get<DepotUtilisateurs>(DEPOT_UTILISATEURS);
  const existant = await depot.parEmail(email);
  if (existant) {
    const roles = await depot.ajouterRole(existant.id, 'admin', (roles) => ({
      id: randomUUID(),
      sujet: 'comptes.utilisateur.roles_modifies',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: { utilisateurId: existant.id, roles },
    }));
    if (roles) journal(`Rôle admin ajouté à ${email}.`);
    return;
  }
  await app.get(ComptesService).creer(
    {
      nom: a.nom?.trim() || 'Administrateur',
      email,
      roles: ['admin'],
      hashMotDePasse: await bcrypt.hash(a.motDePasse, 12),
    },
    { langue: 'fr' },
  );
  journal(`Compte admin ${email} créé.`);
}

/** Au démarrage : comptes de démo si SEED_DEMO=true, admin si ADMIN_EMAIL et ADMIN_MOT_DE_PASSE. */
export async function amorcer(app: INestApplicationContext, env = process.env) {
  if (env.SEED_DEMO === 'true') await creerComptesDemo(app);
  if (env.ADMIN_EMAIL && env.ADMIN_MOT_DE_PASSE)
    await creerAdmin(app, {
      email: env.ADMIN_EMAIL,
      motDePasse: env.ADMIN_MOT_DE_PASSE,
      ...(env.ADMIN_NOM ? { nom: env.ADMIN_NOM } : {}),
    });
}
