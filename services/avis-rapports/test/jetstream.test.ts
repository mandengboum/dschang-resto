import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { connect } from '@nats-io/transport-node';
import { jetstream, jetstreamManager } from '@nats-io/jetstream';
import { FLUX, sujetsDuFlux, type Evenement } from '@resto/contracts';
import { PublicateurJetStream } from '../src/evenements/publicateur-jetstream.js';
import { ConnexionNats } from '../src/nats/connexion.js';
import { ConsommateursVentes } from '../src/ventes/consommateurs.js';
import { SUJETS_COMMANDES, SUJETS_RESERVATIONS } from '../src/ventes/projection.js';
import { ventes, ventesReservations, CLIENT, demarrer, evenement, RESTAURANT } from './outils.js';

const URL_NATS = process.env.NATS_URL ?? 'nats://localhost:4222';

async function attendre(condition: () => Promise<boolean>, ms = 5000) {
  const fin = Date.now() + ms;
  while (Date.now() < fin) {
    // Une condition qui lève (consommateur pas encore recréé après la reconstruction) vaut « pas encore ».
    if (await condition().catch(() => false)) return;
    await new Promise((r) => setTimeout(r, 50));
  }
  assert.fail('condition non atteinte à temps');
}

/** Avec un vrai NATS JetStream (CI, ou `pnpm infra:up`) ; ignoré s'il n'est pas joignable. */
test('JetStream : flux AVIS aux sujets exacts ; consommateurs durables ; reconstruction', async (t) => {
  const nc = await connect({ servers: URL_NATS, timeout: 1000, reconnect: false }).catch(
    () => null,
  );
  if (!nc) return t.skip(`NATS injoignable (${URL_NATS})`);
  const jsm = await jetstreamManager(nc);
  const js = jetstream(nc);
  await jsm.streams.delete(FLUX.AVIS).catch(() => undefined);
  // Flux temporaires (sujets préfixés) : les tests des autres services, lancés en parallèle par
  // `pnpm -r test`, gardent leurs flux COMMANDES et RESERVATIONS intacts.
  const suffixe = randomUUID().slice(0, 8);
  const prefixe = `test${suffixe}`;
  const fluxCommandes = `TEST_AR_COMMANDES_${suffixe}`;
  const fluxReservations = `TEST_AR_RESERVATIONS_${suffixe}`;
  const sujet = (s: string) => `${prefixe}.${s}`;
  await jsm.streams.add({ name: fluxCommandes, subjects: SUJETS_COMMANDES.map(sujet) });
  await jsm.streams.add({ name: fluxReservations, subjects: SUJETS_RESERVATIONS.map(sujet) });
  const configs = [
    { flux: fluxCommandes, nom: 'avis-rapports-commandes', sujets: SUJETS_COMMANDES.map(sujet) },
    {
      flux: fluxReservations,
      nom: 'avis-rapports-reservations',
      sujets: SUJETS_RESERVATIONS.map(sujet),
    },
  ];

  const ctx = await demarrer();
  const connexion = new ConnexionNats();
  const nouveaux = () => {
    const c = new ConsommateursVentes(connexion, ctx.projection);
    c.consommateurs = configs;
    return c;
  };
  let consommateurs = nouveaux();
  try {
    // Flux AVIS : créé avec ses sujets exacts, puis remis en ordre s'il a un joker.
    const publicateur = new PublicateurJetStream(connexion);
    await publicateur.publier(
      evenement('avis.reponse.publiee', {
        avisId: randomUUID(),
        restaurantId: RESTAURANT,
        clientId: CLIENT,
      }),
    );
    const sujets = (await jsm.streams.info(FLUX.AVIS)).config.subjects ?? [];
    assert.deepEqual([...sujets].sort(), [...sujetsDuFlux(FLUX.AVIS)].sort());
    await jsm.streams.update(FLUX.AVIS, { subjects: ['avis.>'] });
    await new PublicateurJetStream(connexion).publier(
      evenement('avis.reponse.publiee', {
        avisId: randomUUID(),
        restaurantId: RESTAURANT,
        clientId: CLIENT,
      }),
    );
    assert.deepEqual(
      [...((await jsm.streams.info(FLUX.AVIS)).config.subjects ?? [])].sort(),
      [...sujetsDuFlux(FLUX.AVIS)].sort(),
    );

    // Événements de Commandes publiés sur le flux, dont un doublon (même Nats-Msg-Id ignoré par JetStream,
    // et une copie avec un autre Msg-Id ignorée par la projection).
    const commandeId = randomUUID();
    const creee: Evenement = evenement('commandes.commande.creee', {
      commandeId,
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'emporter',
      modePaiement: 'especes',
      sousTotal: 3000,
      fraisLivraison: 0,
      total: 3000,
      commission: 150,
    });
    await js.publish(sujet(creee.sujet), JSON.stringify(creee), { msgID: creee.id });
    await js.publish(sujet(creee.sujet), JSON.stringify(creee), { msgID: randomUUID() });
    const resa = evenement('reservations.reservation.creee', {
      reservationId: randomUUID(),
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      date: '2026-12-20',
      heure: '12:00',
      personnes: 2,
    });
    await js.publish(sujet(resa.sujet), JSON.stringify(resa), { msgID: resa.id });

    consommateurs.onApplicationBootstrap();
    const compter = async () => ({
      c: await ventes(ctx).compter({}),
      r: await ventesReservations(ctx).compter({}),
    });
    await attendre(async () => {
      const n = await compter();
      return n.c === 1 && n.r === 1;
    });
    const info = await jsm.consumers.info(fluxCommandes, 'avis-rapports-commandes');
    assert.deepEqual(
      [...(info.config.filter_subjects ?? [])].sort(),
      SUJETS_COMMANDES.map(sujet).sort(),
    );
    await attendre(
      async () =>
        (await jsm.consumers.info(fluxCommandes, 'avis-rapports-commandes')).num_ack_pending === 0,
    );

    // Reconstruction au démarrage : vue vidée, flux relus depuis le début.
    await consommateurs.onApplicationShutdown();
    // Ligne absente du flux : la reconstruction doit la faire disparaître.
    await ventes(ctx).inserer({
      _id: randomUUID(),
      restaurant_id: RESTAURANT,
      client_id: CLIENT,
      mode: 'emporter',
      mode_paiement: null,
      statut: 'servie',
      statut_paiement: null,
      reduction: 0,
      reduction_restaurant_id: null,
      sous_total: null,
      frais_livraison: null,
      total: null,
      commission: null,
      annulee_par_client: false,
      lignes: [],
      lignes_chargees: false,
      essais_lignes: 0,
      cree_le: new Date(),
    });
    assert.equal((await compter()).c, 2);
    process.env.VENTES_RECONSTRUIRE = '1';
    consommateurs = nouveaux();
    consommateurs.onApplicationBootstrap();
    await attendre(
      async () =>
        (await jsm.consumers.info(fluxCommandes, 'avis-rapports-commandes')).num_ack_pending ===
          0 && (await compter()).c === 1,
    );
    assert.equal((await ventes(ctx).un({}))!.total, 3000);
    assert.equal((await compter()).r, 1);
  } finally {
    delete process.env.VENTES_RECONSTRUIRE;
    await consommateurs.onApplicationShutdown();
    await ctx.fermer();
    for (const f of [fluxCommandes, fluxReservations])
      await jsm.streams.delete(f).catch(() => undefined);
    await connexion.onModuleDestroy();
    await nc.drain();
  }
});
