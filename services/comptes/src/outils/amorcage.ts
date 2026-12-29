import type { INestApplicationContext } from '@nestjs/common';
import { VERSION_CONDITIONS } from '@resto/contracts';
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
        // Personnes fictives : rien à leur demander.
        conditions: { version: VERSION_CONDITIONS, le: new Date() },
      },
      { langue: 'fr' },
    );
    journal(`Compte de démo créé : ${c.email} (${c.roles.join(', ')})`);
  }
}

/**
 * Crée le compte administrateur, ou, si l'e-mail existe déjà, lui ajoute le rôle admin et lui donne
 * ce mot de passe : l'app n'a pas d'écran pour le changer, il se règle seulement ici. Idempotent.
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
    if (!(await bcrypt.compare(a.motDePasse, existant.hashMotDePasse ?? ''))) {
      await depot.definirMotDePasse(existant.id, await bcrypt.hash(a.motDePasse, 12));
      journal(`Mot de passe du compte admin ${email} mis à jour.`);
    }
    return;
  }
  await app.get(ComptesService).creer(
    {
      nom: a.nom?.trim() || 'Administrateur',
      email,
      roles: ['client', 'admin'],
      hashMotDePasse: await bcrypt.hash(a.motDePasse, 12),
    },
    { langue: 'fr' },
  );
  journal(`Compte admin ${email} créé.`);
}

/** Adresse du compte administrateur par défaut, si ADMIN_EMAIL n'est pas renseignée. */
export const ADMIN_EMAIL_DEFAUT = 'admin@gmail.com';

/**
 * Au démarrage : comptes de démo si SEED_DEMO=true ; compte administrateur ADMIN_EMAIL
 * (admin@gmail.com par défaut) dès que ADMIN_MOT_DE_PASSE est renseigné. Le mot de passe
 * n'est jamais écrit dans le code : il vient de .env (`pnpm env:preparer` en génère un).
 */
export async function amorcer(
  app: INestApplicationContext,
  env = process.env,
  journal: (m: string) => void = console.log,
) {
  if (env.SEED_DEMO === 'true') await creerComptesDemo(app, journal);
  const email = env.ADMIN_EMAIL?.trim() || ADMIN_EMAIL_DEFAUT;
  if (!env.ADMIN_MOT_DE_PASSE) {
    journal(`ADMIN_MOT_DE_PASSE vide : le compte administrateur ${email} n'est pas créé.`);
    return;
  }
  await creerAdmin(
    app,
    {
      email,
      motDePasse: env.ADMIN_MOT_DE_PASSE,
      ...(env.ADMIN_NOM ? { nom: env.ADMIN_NOM } : {}),
    },
    journal,
  );
}
