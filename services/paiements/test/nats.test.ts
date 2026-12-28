// Intégration NATS : le flux PAIEMENTS est déclaré au démarrage avec ses sujets exacts.
// Lancé quand NATS_URL est défini (CI et Docker Compose local), par ex. nats://localhost:4222
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { jetstreamManager } from '@nats-io/jetstream';
import type { NatsConnection } from '@nats-io/transport-node';
import { FLUX, sujetsDuFlux } from '@resto/contracts';
import { connecterNats, declarerFlux, ecouterReclamations, publieur } from '../src/infra/nats.js';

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

  test('flux PAIEMENTS réel : présent après la déclaration, avec ses sujets exacts', async () => {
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

  test('réclamation tranchée : remboursement seulement si l’admin l’a décidé', async () => {
    const jsm = await jetstreamManager(nc);
    // Flux d'un autre service : créé s'il manque, jamais supprimé ici.
    await jsm.streams
      .info(FLUX.LIVRAISONS)
      .catch(() =>
        jsm.streams.add({ name: FLUX.LIVRAISONS, subjects: sujetsDuFlux(FLUX.LIVRAISONS) }),
      );
    const durable = `test-reclamations-${randomUUID().slice(0, 8)}`;
    const recus: string[] = [];
    const [avec, sans] = [randomUUID(), randomUUID()];
    const messages = await ecouterReclamations(nc, async (id) => void recus.push(id), durable);
    try {
      for (const [commandeId, rembourser] of [
        [sans, false],
        [avec, true],
      ] as const) {
        await publieur(nc)({
          id: randomUUID(),
          sujet: 'livraisons.reclamation.tranchee',
          version: 1,
          produitLe: new Date().toISOString(),
          donnees: {
            reclamationId: randomUUID(),
            courseId: randomUUID(),
            commandeId,
            restaurantId: randomUUID(),
            clientId: randomUUID(),
            adminId: randomUUID(),
            decision: 'acceptee',
            annulerSignalement: false,
            rembourser,
          },
        });
      }
      for (let i = 0; i < 50 && !recus.includes(avec); i++) {
        await new Promise((r) => setTimeout(r, 100));
      }
      assert.ok(recus.includes(avec));
      assert.ok(!recus.includes(sans));
    } finally {
      await messages.close();
      await jsm.consumers.delete(FLUX.LIVRAISONS, durable);
    }
  });
});
