// Intégration NATS : le flux PAIEMENTS est déclaré au démarrage avec ses sujets exacts.
// Lancé quand NATS_URL est défini (CI et Docker Compose local), par ex. nats://localhost:4222
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { jetstreamManager } from '@nats-io/jetstream';
import type { NatsConnection } from '@nats-io/transport-node';
import { FLUX, sujetsDuFlux } from '@resto/contracts';
import { connecterNats, declarerFlux } from '../src/infra/nats.js';

const URL_NATS = process.env.TEST_NATS_URL ?? process.env.NATS_URL;

describe('declarerFlux', { skip: URL_NATS ? false : 'ni TEST_NATS_URL ni NATS_URL' }, () => {
  let nc: NatsConnection;
  const temporaires: string[] = [];

  before(async () => {
    nc = await connecterNats(URL_NATS!);
  });
  after(async () => {
    const jsm = await jetstreamManager(nc);
    for (const nom of temporaires) await jsm.streams.delete(nom).catch(() => {});
    await nc.drain();
  });

  test('crée un flux absent, ne change rien au second appel, corrige des sujets incomplets', async () => {
    // Flux temporaire, sujets propres au test : le flux PAIEMENTS partagé n'est pas supprimé.
    const id = randomUUID().slice(0, 8);
    const nom = `TEST_PAIEMENTS_${id}`;
    const sujets = [`t${id}.paiement.initie`, `t${id}.paiement.reussi`];
    temporaires.push(nom);
    const jsm = await jetstreamManager(nc);

    assert.equal(await declarerFlux(nc, nom, sujets), 'cree');
    assert.deepEqual((await jsm.streams.info(nom)).config.subjects, sujets);
    assert.equal(await declarerFlux(nc, nom, sujets), 'inchange');

    const complets = [...sujets, `t${id}.paiement.echoue`];
    assert.equal(await declarerFlux(nc, nom, complets), 'mis_a_jour');
    assert.deepEqual((await jsm.streams.info(nom)).config.subjects, complets);
  });

  test('flux PAIEMENTS réel : présent après la déclaration, avec les trois sujets exacts', async () => {
    await declarerFlux(nc);
    const info = await (await jetstreamManager(nc)).streams.info(FLUX.PAIEMENTS);
    assert.deepEqual(
      [...(info.config.subjects ?? [])].sort(),
      [...sujetsDuFlux(FLUX.PAIEMENTS)].sort(),
    );
    assert.ok(
      !info.config.subjects?.some((s) => s.includes('>') || s.includes('*')),
      'aucun joker',
    );
  });
});
