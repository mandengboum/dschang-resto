// Lance toute la plateforme dans UN conteneur (offre gratuite de Render : 512 Mo, 0,1 processeur) :
// nats-server et redis-server en processus enfants, puis chaque service NestJS dans son propre worker thread,
// avec son propre process.env (PORT…). Les services se parlent en localhost.
// Si un service, NATS ou Redis s'arrête, tout le conteneur s'arrête et l'hébergeur le redémarre.
import { spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import { createRequire } from 'node:module';
import { connect } from 'node:net';
import { resolve } from 'node:path';
import { createInterface } from 'node:readline';
import { Worker } from 'node:worker_threads';
import { expliquerMongo, verifierConfiguration } from './configuration.mjs';

const RACINE = process.env.RACINE ?? '/app';
const PORTS = {
  comptes: 3001,
  restaurants: 3002,
  commandes: 3003,
  reservations: 3004,
  paiements: 3005,
  livraisons: 3006,
  notifications: 3007,
  'avis-rapports': 3008,
};
// Nom de variable d'un service : avis-rapports → AVIS_RAPPORTS.
const variable = (service) => service.toUpperCase().replace('-', '_');
// Large : avec 0,1 processeur, les services mettent une minute à démarrer, parfois plus.
const DELAI_DEMARRAGE_MS = 5 * 60_000;
const NATS_URL = 'nats://127.0.0.1:4222';

function arreter(raison) {
  console.error(`[lanceur] arrêt : ${raison}`);
  process.exit(1);
}

function attendrePort(port, delaiMs = DELAI_DEMARRAGE_MS) {
  const fin = Date.now() + delaiMs;
  return new Promise((ok, ko) => {
    const essayer = () => {
      const s = connect(port, '127.0.0.1', () => {
        s.end();
        ok();
      });
      s.on('error', () =>
        Date.now() > fin ? ko(new Error(`port ${port} fermé`)) : setTimeout(essayer, 200),
      );
    };
    essayer();
  });
}

// Render cherche le port public en envoyant des requêtes HTTP partout : NATS et Redis s'en plaignent chaque seconde.
const BRUIT = /Client parser ERROR.*HTTP|Possible SECURITY ATTACK/;
function lancer(commande, options) {
  const p = spawn(commande, options, { stdio: ['ignore', 'pipe', 'pipe'] });
  for (const flux of [p.stdout, p.stderr])
    createInterface({ input: flux }).on('line', (l) => BRUIT.test(l) || console.log(l));
  return p;
}

// 0. Variables et base : tout ce qui manque est dit en une fois, avant de démarrer quoi que ce soit.
const { env, problemes, avis } = verifierConfiguration(process.env);
for (const a of avis) console.warn(`[lanceur] attention : ${a}`);
if (problemes.length)
  arreter(`variables à corriger dans Environment\n${problemes.map((p) => `  - ${p}`).join('\n')}`);

const { MongoClient } = createRequire(resolve(RACINE, 'packages/base-mongo/package.json'))(
  'mongodb',
);
try {
  const mongo = new MongoClient(env.MONGODB_URL, { serverSelectionTimeoutMS: 20_000 });
  await mongo.db('admin').command({ ping: 1 });
  await mongo.close();
  console.log('[lanceur] MongoDB répond');
} catch (e) {
  arreter(expliquerMongo(e));
}

// 1. NATS JetStream (stockage éphémère : seuls les événements en transit sont perdus au redémarrage).
const nats = lancer('nats-server', ['-js', '-sd', '/tmp/nats', '-a', '127.0.0.1', '-p', '4222']);
nats.on('exit', (code) => arreter(`nats-server terminé (${code})`));

// Redis : celui de REDIS_URL s'il est donné, sinon un petit Redis en mémoire dans le conteneur
// (codes de connexion en cours, clés d'idempotence : vidés au redémarrage).
let redis;
if (!env.REDIS_URL) {
  const options = '--bind 127.0.0.1 --port 6379 --appendonly no --maxmemory 32mb';
  redis = lancer('redis-server', [
    '--save',
    '',
    ...options.split(' '),
    '--maxmemory-policy',
    'allkeys-lru',
  ]);
  redis.on('exit', (code) => arreter(`redis-server terminé (${code})`));
}
await Promise.all([attendrePort(4222), redis && attendrePort(6379)]);

// 2. Services métier, puis la passerelle sur le port public (PORT).
const commun = {
  NODE_ENV: 'production',
  NATS_URL,
  REDIS_URL: env.REDIS_URL || 'redis://127.0.0.1:6379',
  ...Object.fromEntries(
    Object.entries(PORTS).map(([s, p]) => [`${variable(s)}_URL`, `http://127.0.0.1:${p}`]),
  ),
};
// Point d'entrée d'un service : fichier regroupé (regrouper.mjs), sinon dist/main.js ou dist/src/main.js.
const entree = (service) =>
  ['dist/serveur.mjs', 'dist/main.js', 'dist/src/main.js']
    .map((f) => resolve(RACINE, 'services', service, f))
    .find((f) => existsSync(f));
const services = Object.keys(PORTS).filter((s) => entree(s));

function demarrer(service, port) {
  const w = new Worker(entree(service), {
    env: { ...env, ...commun, PORT: String(port) },
    resourceLimits: { maxOldGenerationSizeMb: Number(env.MEMOIRE_SERVICE_MO || 64) },
  });
  w.on('error', (e) => arreter(`${service} : ${e.stack ?? e}`));
  w.on('exit', (code) => arreter(`${service} terminé (${code})`));
}

for (const s of services) demarrer(s, PORTS[s]);
await Promise.all(services.map((s) => attendrePort(PORTS[s])));
demarrer('gateway', Number(env.PORT || 3000));
console.log(
  `[lanceur] démarré : NATS, ${redis ? 'Redis, ' : ''}${services.join(', ') || 'aucun service'}, passerelle`,
);

for (const sig of ['SIGTERM', 'SIGINT']) {
  process.on(sig, () => {
    nats.removeAllListeners('exit');
    nats.kill('SIGTERM');
    redis?.removeAllListeners('exit');
    redis?.kill('SIGTERM');
    process.exit(0);
  });
}
