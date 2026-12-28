// Outils partagés par preparer-env.mjs (.env local) et env-railway.mjs (variables du serveur en ligne).
import { generateKeyPairSync, randomBytes } from 'node:crypto';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const racine = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');

const uneLigne = (pem) => pem.trim().replace(/\n/g, '\\n');
let paire;
const jwt = () => {
  paire ??= generateKeyPairSync('ed25519');
  return paire;
};

/** Secrets générables, sans guillemets. Les deux clés JWT d'une même exécution forment une paire. */
export const GENERATEURS = {
  JWT_CLE_PRIVEE: () =>
    uneLigne(jwt().privateKey.export({ type: 'pkcs8', format: 'pem' }).toString()),
  JWT_CLE_PUBLIQUE: () =>
    uneLigne(jwt().publicKey.export({ type: 'spki', format: 'pem' }).toString()),
  CODES_SMS_SECRET: () => randomBytes(32).toString('hex'),
  PAIEMENTS_SIMULATEUR_SECRET: () => randomBytes(32).toString('hex'),
  LIVRAISONS_CLE_CODE: () => randomBytes(32).toString('base64'),
  // Mot de passe du compte administrateur par défaut (ADMIN_EMAIL), affiché une seule fois.
  ADMIN_MOT_DE_PASSE: () => randomBytes(12).toString('base64url'),
};

/** Lignes CLE=valeur d'un fichier .env ; les valeurs gardent leurs guillemets éventuels. */
export const lire = (texte) => {
  const valeurs = new Map();
  for (const ligne of texte.split(/\r?\n/)) {
    const m = ligne.match(/^([A-Z0-9_]+)=(.*)$/);
    if (m) valeurs.set(m[1], m[2]);
  }
  return valeurs;
};
