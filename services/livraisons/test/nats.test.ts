import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { connect } from '@nats-io/transport-node';
import { jetstream, jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { PublicateurJetStream } from '../src/evenements/publicateur-jetstream.js';
import { AbonnementsNats } from '../src/nats/abonnements.js';
import { ConnexionNats } from '../src/nats/connexion.js';
import { RepondeurRequetes } from '../src/nats/repondeur.js';
import { demarrer, evenementCommandeCreee, RESTAURANT } from './outils.js';

const URL_NATS = process.env.NATS_URL ?? 'nats://localhost:4222';
const natsJoignable = () =>
  connect({ servers: URL_NATS, timeout: 1000, reconnect: false }).catch(() => null);
const attendre = async (condition: () => Promise<boolean>, ms = 5000) => {
  const fin = Date.now() + ms;
  while (Date.now() < fin) {
    if (await condition()) return true;
    await new Promise((r) => setTimeout(r, 100));
  }
  return false;
};

/** Avec un vrai NATS JetStream (CI, ou `pnpm infra:up`) ; ignoré s'il n'est pas joignable. */
test('JetStream : flux LIVRAISONS aux sujets exacts, publication dédoublonnée, joker corrigé', async (t) => {
  const nc = await natsJoignable();
  if (!nc) return t.skip(`NATS injoignable (${URL_NATS})`);
  const jsm = await jetstreamManager(nc);
  await jsm.streams.delete(FLUX.LIVRAISONS).catch(() => undefined);
  const connexion = new ConnexionNats();
  try {
    const evenement: Evenement<'livraisons.livreur.inscrit'> = {
      id: randomUUID(),
      sujet: 'livraisons.livreur.inscrit',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: { livreurId: randomUUID(), type: 'independant' },
    };
    const publicateur = new PublicateurJetStream(connexion);
    await publicateur.publier(evenement);
    await publicateur.publier(evenement);
    const info = await jsm.streams.info(FLUX.LIVRAISONS);
    assert.deepEqual(
      [...(info.config.subjects ?? [])].sort(),
      [...sujetsDuFlux(FLUX.LIVRAISONS)].sort(),
    );
    assert.equal(info.state.messages, 1);

    await jsm.streams.update(FLUX.LIVRAISONS, { subjects: ['livraisons.>'] });
    await new PublicateurJetStream(connexion).publier({ ...evenement, id: randomUUID() });
    assert.deepEqual(
      [...((await jsm.streams.info(FLUX.LIVRAISONS)).config.subjects ?? [])].sort(),
      [...sujetsDuFlux(FLUX.LIVRAISONS)].sort(),
    );
  } finally {
    await connexion.onModuleDestroy();
    await nc.close();
  }
});

test('NATS : consommation de commandes.commande.creee et requêtes internes servies', async (t) => {
  const nc = await natsJoignable();
  if (!nc) return t.skip(`NATS injoignable (${URL_NATS})`);
  const ctx = await demarrer();
  const connexion = new ConnexionNats();
  const jsm = await jetstreamManager(nc);
  await jsm.streams.delete(FLUX.COMMANDES).catch(() => undefined);
  await jsm.streams.add({ name: FLUX.COMMANDES, subjects: sujetsDuFlux(FLUX.COMMANDES) });
  const abonnements = new AbonnementsNats(connexion, ctx.app.get(RepondeurRequetes), ctx.courses);
  try {
    abonnements.onApplicationBootstrap();
    const commandeId = randomUUID();
    ctx.sources.commande(commandeId);
    const e = evenementCommandeCreee(commandeId);
    await jetstream(nc).publish(e.sujet, JSON.stringify(e), { msgID: e.id });
    const lue = async () =>
      (await ctx.base.pool.query('SELECT id FROM courses WHERE commande_id = $1', [commandeId]))
        .rows[0]?.id as string | undefined;
    assert.ok(
      await attendre(async () => Boolean(await lue())),
      'course créée depuis le flux COMMANDES',
    );
    const courseId = (await lue())!;

    const r = await nc.request('livraisons.course.lire', JSON.stringify({ courseId }), {
      timeout: 2000,
    });
    const course = r.json<{ id: string; statut: string; codeRemise?: string }>();
    assert.equal(course.id, courseId);
    assert.equal(course.statut, 'a_attribuer');
    assert.equal(course.codeRemise, undefined);
    const l = await nc.request(
      'livraisons.restaurant.livreurs',
      JSON.stringify({ restaurantId: RESTAURANT }),
      {
        timeout: 2000,
      },
    );
    assert.deepEqual(l.json(), { livreurs: [] });
  } finally {
    await abonnements.onApplicationShutdown();
    await jsm.consumers.delete(FLUX.COMMANDES, 'livraisons-commandes').catch(() => undefined);
    await jsm.streams.delete(FLUX.COMMANDES).catch(() => undefined);
    await connexion.onModuleDestroy();
    await nc.close();
    await ctx.fermer();
  }
});
