import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { connect } from '@nats-io/transport-node';
import { jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { PublicateurJetStream } from '../src/evenements/publicateur-jetstream.js';
import { SUJETS_ECOUTES } from '../src/evenements/routage.js';
import type { TraitementEvenements } from '../src/evenements/traitement.js';
import { ConnexionNats } from '../src/nats/connexion.js';
import { ConsommateursNats, nomConsommateur, sujetsParFlux } from '../src/nats/consommateurs.js';
import { evt } from './outils.js';

test('un consommateur par flux, chacun filtré sur ses sujets', () => {
  const parFlux = sujetsParFlux();
  assert.deepEqual([...parFlux.keys()].sort(), [
    'AVIS',
    'COMMANDES',
    'COMPTES',
    'LIVRAISONS',
    'NOTIFICATIONS',
    'PAIEMENTS',
    'RESERVATIONS',
    'RESTAURANTS',
  ]);
  assert.equal([...parFlux.values()].flat().length, SUJETS_ECOUTES.length);
  for (const [flux, sujets] of parFlux) {
    for (const s of sujets)
      assert.ok(sujetsDuFlux(flux as never).includes(s as never), `${s} dans ${flux}`);
  }
});

/** Avec un vrai NATS JetStream (CI, ou `pnpm infra:up`) ; ignoré s'il n'est pas joignable. */
test('JetStream : flux NOTIFICATIONS créé, consommateur durable qui reçoit et acquitte', async (t) => {
  const url = process.env.NATS_URL ?? 'nats://localhost:4222';
  const nc = await connect({ servers: url, timeout: 1000, reconnect: false }).catch(() => null);
  if (!nc) return t.skip(`NATS injoignable (${url})`);
  const jsm = await jetstreamManager(nc);
  await jsm.streams.delete(FLUX.NOTIFICATIONS).catch(() => undefined);

  const connexion = new ConnexionNats();
  const recus: Evenement[] = [];
  let echouer = true;
  let finirPush!: () => void;
  const pushEnCours = new Promise<void>((r) => (finirPush = r));
  const traitement = {
    async enregistrer(e: Evenement) {
      // Premier essai en échec : le message doit revenir (nak), puis être acquitté.
      if (echouer) {
        echouer = false;
        throw new Error('panne passagère');
      }
      recus.push(e);
      return { resultat: { statut: 'traite', notifications: 1 }, pousser: () => pushEnCours };
    },
  } as unknown as TraitementEvenements;
  const consommateurs = new ConsommateursNats(connexion, traitement);
  try {
    const e = evt('notifications.annonce.publiee', {
      annonceId: randomUUID(),
      adminId: randomUUID(),
      cible: 'tous',
      titre: { fr: 'Bonjour', en: 'Hello' },
    });
    await new PublicateurJetStream(connexion).publier(e);
    const info = await jsm.streams.info(FLUX.NOTIFICATIONS);
    assert.deepEqual(info.config.subjects, sujetsDuFlux(FLUX.NOTIFICATIONS));

    await consommateurs.consommer(FLUX.NOTIFICATIONS, sujetsParFlux().get(FLUX.NOTIFICATIONS)!);
    const fin = Date.now() + 15_000;
    while (recus.length === 0 && Date.now() < fin) await new Promise((r) => setTimeout(r, 100));
    assert.equal(recus[0]?.id, e.id, 'reçu après un renvoi');
    const c = await jsm.consumers.info(FLUX.NOTIFICATIONS, nomConsommateur(FLUX.NOTIFICATIONS));
    assert.equal(c.config.durable_name, 'notifications-notifications');
    // Acquitté dès l'enregistrement, pendant que le push est encore en cours.
    await new Promise((r) => setTimeout(r, 200));
    assert.equal((await jsm.consumers.info(FLUX.NOTIFICATIONS, c.name)).num_ack_pending, 0);
    finirPush();
  } finally {
    await consommateurs.onApplicationShutdown();
    await connexion.onModuleDestroy();
    await jsm.streams.delete(FLUX.NOTIFICATIONS).catch(() => undefined);
    await nc.drain();
  }
});
