// Prépare .env.railway : le bloc de variables à coller dans Railway (Variables > RAW Editor).
//   - génère des secrets propres au serveur en ligne (différents de ceux de votre PC) ;
//   - reprend de .env les clés externes déjà remplies (Atlas, Cloudinary, e-mails, Google, paiement…) ;
//   - garde les valeurs d'un .env.railway existant : relancer la commande ne change aucun secret.
// Le fichier contient des secrets : il n'est jamais commité.
// Usage : pnpm env:railway
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { GENERATEURS, lire, racine } from './env-commun.mjs';

const fichier = (nom) => {
  const chemin = resolve(racine, nom);
  return existsSync(chemin) ? lire(readFileSync(chemin, 'utf8')) : new Map();
};
// Railway ne documente pas les guillemets : on écrit toutes les valeurs sans.
const nue = (v = '') => v.trim().replace(/^(["'])(.*)\1$/, '$2');

const cheminSortie = resolve(racine, '.env.railway');
const exemple = lire(readFileSync(resolve(racine, '.env.example'), 'utf8'));
const local = fichier('.env');
const precedent = fichier('.env.railway');

/** Valeurs propres au serveur en ligne, quelle que soit celle du PC. */
const EN_LIGNE = {
  RAILWAY_DOCKERFILE_PATH: 'infra/serveur/Dockerfile',
  PORT: '3000',
  SEED_DEMO: 'false', // les comptes de démo ont des mots de passe publics
  CORS_ORIGINES: 'https://mandengboum.github.io',
};
const horsLigne = (cle) => cle.endsWith('_PORT') && cle !== 'SMTP_PORT';
const baseLocale = (url) =>
  /@?(localhost|127\.0\.0\.1|mongo)[:/]/.test(url.replace(/^\w+:\/\//, ''));

const sortie = new Map(Object.entries(EN_LIGNE));
const jwtGardees = nue(precedent.get('JWT_CLE_PRIVEE')) && nue(precedent.get('JWT_CLE_PUBLIQUE'));
for (const [cle, defaut] of exemple) {
  if (horsLigne(cle)) continue;
  let valeur = nue(precedent.get(cle));
  if (cle.startsWith('JWT_CLE_') && !jwtGardees) valeur = '';
  if (!valeur && cle in EN_LIGNE) continue;
  if (!valeur && GENERATEURS[cle]) valeur = GENERATEURS[cle]();
  if (!valeur) valeur = nue(local.get(cle)) || nue(defaut);
  if (cle === 'MONGODB_URL' && baseLocale(valeur)) valeur = '';
  if (valeur || cle === 'MONGODB_URL') sortie.set(cle, valeur);
}
// Clés ajoutées à la main dans .env.railway.
for (const [cle, valeur] of precedent)
  if (!sortie.has(cle) && nue(valeur)) sortie.set(cle, nue(valeur));

writeFileSync(cheminSortie, [...sortie].map(([c, v]) => `${c}=${v}`).join('\n') + '\n', {
  mode: 0o600,
});

console.log(`Prêt : ${cheminSortie}`);
console.log('Ouvrez ce fichier, copiez tout, et collez-le dans Railway : Variables > RAW Editor.');
console.log("Il contient des secrets : ne l'envoyez à personne et ne le mettez pas sur GitHub.\n");
console.log(
  `Compte administrateur en ligne : ${sortie.get('ADMIN_EMAIL')} / ${sortie.get('ADMIN_MOT_DE_PASSE')}\n`,
);
const manques = [];
if (!sortie.get('MONGODB_URL'))
  manques.push("MONGODB_URL est vide : collez l'adresse MongoDB Atlas. Obligatoire.");
if (sortie.get('EMAIL_FOURNISSEUR') === 'console')
  manques.push(
    "EMAIL_FOURNISSEUR=console : les codes de connexion restent dans le journal, vos clients ne les reçoivent pas. Prenez brevo ou resend avant d'ouvrir.",
  );
if (sortie.get('EMAIL_FOURNISSEUR') === 'smtp')
  manques.push('Railway bloque SMTP hors offre Pro : remplacez smtp (Gmail) par brevo ou resend.');
if (!sortie.get('CLOUDINARY_URL'))
  manques.push('CLOUDINARY_URL est vide : les photos rempliront les 0,5 Go gratuits de MongoDB.');
if (sortie.get('PAIEMENTS_FOURNISSEUR') === 'simulateur')
  manques.push('PAIEMENTS_FOURNISSEUR=simulateur : les paiements réussissent sans argent réel.');
if (manques.length) console.log(`À compléter :\n- ${manques.join('\n- ')}`);
