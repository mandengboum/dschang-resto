import { generateKeyPairSync } from 'node:crypto';

// Génère une paire Ed25519 pour les jetons, au format attendu dans .env :
//   pnpm --filter @resto/comptes build && pnpm --filter @resto/comptes cles:jwt >> .env
const { privateKey, publicKey } = generateKeyPairSync('ed25519');
const uneLigne = (pem: string) => pem.trim().replace(/\n/g, '\\n');
console.log(
  `JWT_CLE_PRIVEE="${uneLigne(privateKey.export({ type: 'pkcs8', format: 'pem' }).toString())}"`,
);
console.log(
  `JWT_CLE_PUBLIQUE="${uneLigne(publicKey.export({ type: 'spki', format: 'pem' }).toString())}"`,
);
