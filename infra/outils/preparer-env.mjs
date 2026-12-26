// Prépare le fichier .env à la racine du dépôt :
//   - le crée depuis .env.example s'il n'existe pas ;
//   - remplit les secrets générables restés vides (clés JWT, HMAC, clé des codes de remise) ;
//   - ajoute les clés apparues dans .env.example depuis la dernière fois ;
//   - ne modifie jamais une valeur déjà saisie.
// Usage : pnpm env:preparer
import { generateKeyPairSync, randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const racine = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
const cheminExemple = resolve(racine, '.env.example');
const cheminEnv = resolve(racine, process.argv[2] ?? '.env');

const uneLigne = (pem) => pem.trim().replace(/\n/g, '\\n');
let paire;
const jwt = () => {
  paire ??= generateKeyPairSync('ed25519');
  return paire;
};

const GENERATEURS = {
  JWT_CLE_PRIVEE: () =>
    `"${uneLigne(jwt().privateKey.export({ type: 'pkcs8', format: 'pem' }).toString())}"`,
  JWT_CLE_PUBLIQUE: () =>
    `"${uneLigne(jwt().publicKey.export({ type: 'spki', format: 'pem' }).toString())}"`,
  CODES_SMS_SECRET: () => randomBytes(32).toString('hex'),
  PAIEMENTS_SIMULATEUR_SECRET: () => randomBytes(32).toString('hex'),
  LIVRAISONS_CLE_CODE: () => randomBytes(32).toString('base64'),
  // Mot de passe du compte administrateur par défaut (ADMIN_EMAIL), affiché une seule fois ci-dessous.
  ADMIN_MOT_DE_PASSE: () => randomBytes(12).toString('base64url'),
};

const lire = (texte) => {
  const valeurs = new Map();
  for (const ligne of texte.split('\n')) {
    const m = ligne.match(/^([A-Z0-9_]+)=(.*)$/);
    if (m) valeurs.set(m[1], m[2]);
  }
  return valeurs;
};

const exemple = readFileSync(cheminExemple, 'utf8');
const existant = existsSync(cheminEnv) ? lire(readFileSync(cheminEnv, 'utf8')) : new Map();

// Les deux clés JWT vont par paire : on n'en régénère une que si les deux sont vides.
const jwtVides = !existant.get('JWT_CLE_PRIVEE') && !existant.get('JWT_CLE_PUBLIQUE');
const generees = [];
const ajoutees = [];
const sortie = exemple.split('\n').map((ligne) => {
  const m = ligne.match(/^([A-Z0-9_]+)=(.*)$/);
  if (!m) return ligne;
  const [, cle, defaut] = m;
  const actuelle = existant.get(cle);
  if (actuelle !== undefined && actuelle !== '') return `${cle}=${actuelle}`;
  const estJwt = cle.startsWith('JWT_CLE_');
  if (GENERATEURS[cle] && (!estJwt || jwtVides)) {
    generees.push(cle);
    return `${cle}=${GENERATEURS[cle]()}`;
  }
  if (actuelle === undefined && existant.size) ajoutees.push(cle);
  return `${cle}=${actuelle ?? defaut}`;
});

// Clés présentes dans .env mais absentes de l'exemple : conservées à la fin.
const connues = new Set(lire(exemple).keys());
const enPlus = [...existant].filter(([cle]) => !connues.has(cle));
if (enPlus.length)
  sortie.push(
    '',
    '# --- Autres clés (absentes de .env.example) ---',
    ...enPlus.map(([c, v]) => `${c}=${v}`),
  );

writeFileSync(cheminEnv, sortie.join('\n'), { mode: 0o600 });
console.log(`${existant.size ? 'Mis à jour' : 'Créé'} : ${cheminEnv}`);
if (generees.length) console.log(`Secrets générés : ${generees.join(', ')}`);
if (generees.includes('ADMIN_MOT_DE_PASSE')) {
  const v = lire(sortie.join('\n'));
  console.log(
    `Compte administrateur : ${v.get('ADMIN_EMAIL') || 'admin@gmail.com'} / mot de passe : ${v.get('ADMIN_MOT_DE_PASSE')}`,
  );
  console.log('(gardé dans .env, à changer si vous le souhaitez avant le premier démarrage)');
}
if (ajoutees.length) console.log(`Nouvelles clés ajoutées : ${ajoutees.join(', ')}`);
console.log('Clés de services externes : voir docs/configuration.md.');
