import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux } from '@resto/contracts';
import { jetstream } from '@nats-io/jetstream';
import { demarrer, DEMO, evenementAvis, type Contexte } from './aide.js';

/**
 * Sur le NATS JetStream de Docker Compose ou de la CI (`NATS_URL`).
 * Le flux RESTAURANTS doit exister dès le démarrage, avant toute publication,
 * pour que les consommateurs des autres services puissent s'y abonner.
 */
const URL_NATS = process.env.NATS_URL ?? 'nats://localhost:4222';
let nc: NatsConnection;
let ctx: Contexte | undefined;

before(async () => {
  nc = await connect({ servers: URL_NATS });
  const jsm = await jetstreamManager(nc);
  await jsm.streams.delete(FLUX.RESTAURANTS).catch(() => undefined);
  // Flux AVIS absent au démarrage : le consommateur doit réessayer jusqu'à sa création.
  await jsm.streams.delete(FLUX.AVIS).catch(() => undefined);
});
after(async () => {
  await ctx?.fermer();
  await nc.drain();
});

test('le flux RESTAURANTS est créé au démarrage, sur ses sujets exacts', async () => {
  ctx = await demarrer({ natsUrl: URL_NATS, reessaiAvisMs: 100 });
  const jsm = await jetstreamManager(nc);
  const info = await jsm.streams.info(FLUX.RESTAURANTS);
  assert.deepEqual(
    [...(info.config.subjects ?? [])].sort(),
    [...sujetsDuFlux(FLUX.RESTAURANTS)].sort(),
  );
  assert.ok(!info.config.subjects?.some((s) => s.includes('>') || s.includes('*')));
  assert.equal(info.state.messages, 0);
});

test('répond aux requêtes internes sur NATS', async () => {
  const r = await nc.request(
    'restaurants.restaurant.proprietaire',
    JSON.stringify({ restaurantId: DEMO.mamaNdole, utilisateurId: DEMO.proprietaire }),
    { timeout: 2000 },
  );
  assert.deepEqual(r.json(), { proprietaire: true });
});

async function attendre(condition: () => Promise<boolean>, ms = 5000) {
  const fin = Date.now() + ms;
  while (Date.now() < fin) {
    if (await condition()) return;
    await new Promise((ok) => setTimeout(ok, 50));
  }
  assert.fail('délai dépassé');
}

test('flux AVIS créé après le démarrage : le consommateur durable s’y abonne et applique les notes', async () => {
  const jsm = await jetstreamManager(nc);
  await new Promise((ok) => setTimeout(ok, 300)); // quelques essais ratés d'abord
  await jsm.streams.add({ name: FLUX.AVIS, subjects: sujetsDuFlux(FLUX.AVIS) });
  const js = jetstream(nc);
  const e = evenementAvis(DEMO.campus, 4.5, 2, new Date().toISOString());
  await js.publish(e.sujet, JSON.stringify(e), { msgID: e.id });
  const noteCampus = async () =>
    (
      await ctx!.base.query<{ note_moyenne: number | null; nombre_avis: number }>(
        'SELECT note_moyenne, nombre_avis FROM restaurants WHERE id = $1',
        [DEMO.campus],
      )
    ).rows[0]!;
  await attendre(async () => (await noteCampus()).nombre_avis === 2);
  assert.equal((await noteCampus()).note_moyenne, 4.5);

  // Même enveloppe republiée sous un autre Nats-Msg-Id (pas de dédoublonnage JetStream) : ignorée.
  const plusRecent = evenementAvis(DEMO.campus, 3, 3, new Date(Date.now() + 1000).toISOString());
  await js.publish(e.sujet, JSON.stringify(e), { msgID: randomUUID() });
  await js.publish(plusRecent.sujet, JSON.stringify(plusRecent), { msgID: plusRecent.id });
  await attendre(async () => (await noteCampus()).nombre_avis === 3);
  await attendre(
    async () => (await jsm.consumers.info(FLUX.AVIS, 'restaurants-notes')).num_ack_pending === 0,
  );
  assert.equal((await noteCampus()).note_moyenne, 3);
  const traites = await ctx!.base.query('SELECT 1 FROM evenements_traites WHERE id = $1', [e.id]);
  assert.equal(traites.rowCount, 1);
});
