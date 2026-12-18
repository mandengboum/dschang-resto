import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { jetstream, jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux } from '@resto/contracts';
import { nommage } from '../src/nats/bus.js';
import { demarrer, DEMO, evenementAvis, type Contexte } from './aide.js';

/**
 * Sur le NATS JetStream de Docker Compose ou de la CI (`NATS_URL`), partagé avec les tests des
 * autres services : tout passe par un espace unique (sujets préfixés, flux et consommateur
 * suffixés), et seuls ces flux temporaires sont supprimés à la fin. Les flux réels ne sont
 * jamais touchés.
 */
const URL_NATS = process.env.NATS_URL ?? 'nats://localhost:4222';
const espace = `t${randomBytes(4).toString('hex')}`;
const noms = nommage(espace);
let nc: NatsConnection;
let ctx: Contexte | undefined;

before(async () => {
  nc = await connect({ servers: URL_NATS });
});
after(async () => {
  await ctx?.fermer();
  const jsm = await jetstreamManager(nc);
  for (const flux of [noms.fluxRestaurants, noms.fluxAvis])
    await jsm.streams.delete(flux).catch(() => undefined);
  await nc.drain();
});

async function attendre(condition: () => Promise<boolean>, ms = 5000) {
  const fin = Date.now() + ms;
  while (Date.now() < fin) {
    if (await condition()) return;
    await new Promise((ok) => setTimeout(ok, 50));
  }
  assert.fail('délai dépassé');
}

test('le flux RESTAURANTS est créé au démarrage, sur ses sujets exacts', async () => {
  ctx = await demarrer({ natsUrl: URL_NATS, reessaiAvisMs: 100, espaceNats: espace });
  const jsm = await jetstreamManager(nc);
  const info = await jsm.streams.info(noms.fluxRestaurants);
  assert.deepEqual(
    [...(info.config.subjects ?? [])].sort(),
    sujetsDuFlux(FLUX.RESTAURANTS).map(noms.sujet).sort(),
  );
  assert.ok(!info.config.subjects?.some((s) => s.includes('>') || s.includes('*')));
  assert.equal(info.state.messages, 0);
});

test('répond aux requêtes internes sur NATS', async () => {
  const r = await nc.request(
    noms.sujet('restaurants.restaurant.proprietaire'),
    JSON.stringify({ restaurantId: DEMO.mamaNdole, utilisateurId: DEMO.proprietaire }),
    { timeout: 2000 },
  );
  assert.deepEqual(r.json(), { proprietaire: true });
});

test('flux AVIS créé après le démarrage : le consommateur durable s’y abonne et applique les notes', async () => {
  const jsm = await jetstreamManager(nc);
  await new Promise((ok) => setTimeout(ok, 300)); // quelques essais ratés d'abord
  await jsm.streams.add({ name: noms.fluxAvis, subjects: sujetsDuFlux(FLUX.AVIS).map(noms.sujet) });
  const js = jetstream(nc);
  const publier = (e: ReturnType<typeof evenementAvis>, msgID: string) =>
    js.publish(noms.sujet(e.sujet), JSON.stringify(e), { msgID });
  const noteCampus = async () =>
    (
      await ctx!.base.query<{ note_moyenne: number | null; nombre_avis: number }>(
        'SELECT note_moyenne, nombre_avis FROM restaurants WHERE id = $1',
        [DEMO.campus],
      )
    ).rows[0]!;

  const e = evenementAvis(DEMO.campus, 4.5, 2, new Date().toISOString());
  await publier(e, e.id);
  await attendre(async () => (await noteCampus()).nombre_avis === 2);
  assert.equal((await noteCampus()).note_moyenne, 4.5);

  // Même enveloppe republiée sous un autre Nats-Msg-Id (pas de dédoublonnage JetStream) : ignorée.
  const plusRecent = evenementAvis(DEMO.campus, 3, 3, new Date(Date.now() + 1000).toISOString());
  await publier(e, randomUUID());
  await publier(plusRecent, plusRecent.id);
  await attendre(async () => (await noteCampus()).nombre_avis === 3);
  await attendre(
    async () =>
      (await jsm.consumers.info(noms.fluxAvis, noms.consommateurAvis)).num_ack_pending === 0,
  );
  assert.equal((await noteCampus()).note_moyenne, 3);
  const traites = await ctx!.base.query('SELECT 1 FROM evenements_traites WHERE id = $1', [e.id]);
  assert.equal(traites.rowCount, 1);
});
