// Regroupe chaque service compilé en un seul fichier (dist/serveur.mjs) pour l'image en ligne.
// Node ouvre alors 9 fichiers au lieu de milliers : deux fois moins de processeur au démarrage. Sans cela, l'offre
// gratuite de Render (0,1 processeur) met plus de 2 minutes à démarrer, à chaque réveil.
// Usage, après `pnpm build` : node infra/serveur/regrouper.mjs
import { existsSync, readdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { build } from 'esbuild';

const services = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..', 'services');

// Laissés dans node_modules : pdfkit lit ses polices à côté de son code ; les autres sont des modules
// facultatifs de NestJS et du pilote MongoDB, absents et chargés seulement s'ils existent.
const external = [
  'pdfkit',
  '@nestjs/microservices',
  '@nestjs/microservices/*',
  '@nestjs/websockets',
  '@nestjs/websockets/*',
  'class-transformer',
  'class-transformer/*',
  'class-validator',
  '@aws-sdk/*',
  '@mongodb-js/zstd',
  'aws4',
  'gcp-metadata',
  'kerberos',
  'mongodb-client-encryption',
  'snappy',
  'socks',
];
// Les modules CommonJS regroupés attendent require, __filename et __dirname.
const banner = {
  js: [
    "import { createRequire as __creer } from 'node:module';",
    "import { fileURLToPath as __chemin } from 'node:url';",
    "import { dirname as __dossier } from 'node:path';",
    'const require = __creer(import.meta.url);',
    'const __filename = __chemin(import.meta.url);',
    'const __dirname = __dossier(__filename);',
  ].join('\n'),
};

await Promise.all(
  readdirSync(services).map(async (service) => {
    const dist = resolve(services, service, 'dist');
    const entree = ['main.js', 'src/main.js'].map((f) => resolve(dist, f)).find(existsSync);
    if (!entree) return;
    await build({
      entryPoints: [entree],
      outfile: resolve(dist, 'serveur.mjs'),
      bundle: true,
      platform: 'node',
      format: 'esm',
      target: 'node22',
      minify: true,
      keepNames: true, // NestJS se sert du nom des classes
      external,
      banner,
      logLevel: 'warning',
    });
    console.log(`Regroupé : ${service}`);
  }),
);
