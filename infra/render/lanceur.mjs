// Lance toute la plateforme dans UN conteneur (hébergement gratuit Render, 512 Mo) :
// nats-server en processus enfant, puis chaque service NestJS dans son propre worker thread,
// avec son propre process.env (PORT, DATABASE_URL…). Les services se parlent en localhost.
// Si un service ou NATS s'arrête, tout le conteneur s'arrête et Render le redémarre.
import { spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import { connect } from 'node:net';
import { resolve } from 'node:path';
import { Worker } from 'node:worker_threads';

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
// Nom de variable et de base d'un service : avis-rapports → AVIS_RAPPORTS / avis_rapports.
const variable = (service) => service.toUpperCase().replace('-', '_');
const nomBase = (service) => service.replace('-', '_');
const NATS_URL = 'nats://127.0.0.1:4222';

function arreter(raison) {
  console.error(`[lanceur] arrêt : ${raison}`);
  process.exit(1);
}

function attendrePort(port, delaiMs = 30_000) {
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

/** URL de la base d'un service : DATABASE_URL_<SERVICE>, sinon DATABASE_URL_BASE avec le nom du service. */
function urlBase(service) {
  const propre = process.env[`DATABASE_URL_${variable(service)}`];
  if (propre) return propre;
  const base = process.env.DATABASE_URL_BASE;
  if (!base) return undefined;
  const u = new URL(base);
  u.pathname = `/${nomBase(service)}`;
  return u.toString();
}

// 1. NATS JetStream (stockage éphémère : seuls les événements en transit sont perdus au redémarrage).
const nats = spawn('nats-server', ['-js', '-sd', '/tmp/nats', '-a', '127.0.0.1', '-p', '4222'], {
  stdio: 'inherit',
});
nats.on('exit', (code) => arreter(`nats-server terminé (${code})`));
await attendrePort(4222);

// 2. Services métier, puis la passerelle sur le port public fourni par Render.
const commun = {
  NODE_ENV: 'production',
  NATS_URL,
  ...Object.fromEntries(
    Object.entries(PORTS).map(([s, p]) => [`${variable(s)}_URL`, `http://127.0.0.1:${p}`]),
  ),
};
// Point d'entrée compilé d'un service : dist/main.js ou dist/src/main.js selon son tsconfig.
const entree = (service) =>
  ['dist/main.js', 'dist/src/main.js']
    .map((f) => resolve(RACINE, 'services', service, f))
    .find((f) => existsSync(f));
const services = Object.keys(PORTS).filter((s) => entree(s));

function demarrer(service, port, env) {
  const w = new Worker(entree(service), {
    env: { ...process.env, ...commun, ...env, PORT: String(port) },
    resourceLimits: { maxOldGenerationSizeMb: Number(process.env.MEMOIRE_SERVICE_MO ?? 64) },
  });
  w.on('error', (e) => arreter(`${service} : ${e.stack ?? e}`));
  w.on('exit', (code) => arreter(`${service} terminé (${code})`));
}

for (const s of services) {
  demarrer(s, PORTS[s], { DATABASE_URL: urlBase(s) });
}
await Promise.all(services.map((s) => attendrePort(PORTS[s], 60_000)));
demarrer('gateway', Number(process.env.PORT ?? 10000), {});
console.log(`[lanceur] démarré : NATS, ${services.join(', ') || 'aucun service'}, passerelle`);

for (const sig of ['SIGTERM', 'SIGINT']) {
  process.on(sig, () => {
    nats.removeAllListeners('exit');
    nats.kill('SIGTERM');
    process.exit(0);
  });
}
