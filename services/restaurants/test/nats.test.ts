import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { connect, type NatsConnection } from '@nats-io/transport-node';
import { jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux } from '@resto/contracts';
import { demarrer, DEMO, type Contexte } from './aide.js';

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
});
after(async () => {
  await ctx?.fermer();
  await nc.drain();
});

test('le flux RESTAURANTS est créé au démarrage, sur ses sujets exacts', async () => {
  ctx = await demarrer({ natsUrl: URL_NATS });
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
