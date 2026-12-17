import { test } from 'node:test';
import assert from 'node:assert/strict';
import { connect } from '@nats-io/transport-node';
import { jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { RelaisOutbox } from '../src/evenements/outbox.js';
import { PublicateurJetStream } from '../src/evenements/publicateur-jetstream.js';
import { ConnexionNats } from '../src/restaurants/nats.js';
import { demarrer, FauxPublicateur } from './outils.js';

test('le flux est préparé dès le démarrage, avant toute réservation', async () => {
  const ctx = await demarrer();
  try {
    assert.equal(ctx.publicateur.preparations, 1);
    assert.equal(ctx.outbox.fluxPret, true);
    assert.equal(ctx.publicateur.publies.length, 0);
  } finally {
    await ctx.fermer();
  }
});

test('NATS injoignable au démarrage : la préparation du flux est réessayée', async () => {
  const publicateur = new FauxPublicateur();
  publicateur.echecsAvantPret = 2;
  const relais = new RelaisOutbox({} as never, publicateur);
  await relais.preparerFlux(5);
  assert.equal(relais.fluxPret, false);
  await new Promise((r) => setTimeout(r, 100));
  assert.equal(publicateur.preparations, 3);
  assert.equal(relais.fluxPret, true);
  relais.onApplicationShutdown();
});

/** Avec un vrai NATS JetStream (CI, ou `pnpm infra:up`) ; ignoré s'il n'est pas joignable. */
test('JetStream : flux RESERVATIONS créé avec ses sujets exacts, publication dédoublonnée', async (t) => {
  const url = process.env.NATS_URL ?? 'nats://localhost:4222';
  const nc = await connect({ servers: url, timeout: 1000, reconnect: false }).catch(() => null);
  if (!nc) return t.skip(`NATS injoignable (${url})`);
  const jsm = await jetstreamManager(nc);
  await jsm.streams.delete(FLUX.RESERVATIONS).catch(() => undefined);

  const connexion = new ConnexionNats();
  const publicateur = new PublicateurJetStream(connexion);
  try {
    await publicateur.preparer();
    const info = await jsm.streams.info(FLUX.RESERVATIONS);
    assert.deepEqual(
      [...(info.config.subjects ?? [])].sort(),
      [...sujetsDuFlux(FLUX.RESERVATIONS)].sort(),
    );
    assert.equal(info.state.messages, 0, 'flux vide mais présent');

    const evenement: Evenement<'reservations.reservation.statut_change'> = {
      id: randomUUID(),
      sujet: 'reservations.reservation.statut_change',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: {
        reservationId: randomUUID(),
        restaurantId: randomUUID(),
        clientId: randomUUID(),
        ancien: 'demandee',
        nouveau: 'confirmee',
        parUtilisateurId: randomUUID(),
      },
    };
    await publicateur.publier(evenement);
    await publicateur.publier(evenement); // même Nats-Msg-Id : ignoré par JetStream
    assert.equal((await jsm.streams.info(FLUX.RESERVATIONS)).state.messages, 1);

    // Un flux existant avec un joker est remis aux sujets exacts.
    await jsm.streams.update(FLUX.RESERVATIONS, { subjects: ['reservations.>'] });
    await new PublicateurJetStream(connexion).preparer();
    assert.deepEqual(
      [...((await jsm.streams.info(FLUX.RESERVATIONS)).config.subjects ?? [])].sort(),
      [...sujetsDuFlux(FLUX.RESERVATIONS)].sort(),
    );
  } finally {
    await connexion.onModuleDestroy();
    await nc.drain();
  }
});
