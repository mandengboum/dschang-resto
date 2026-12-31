import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import {
  AUTRE_CLIENT,
  AUTRE_RESTAURANT,
  carte,
  CLIENT,
  commandes,
  demarrer,
  en,
  NDOLE,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

describe('espèces : une fois tous les 2 achats en ligne', () => {
  let ctx: Contexte;
  const http = () => request(ctx.app.getHttpServer());

  before(async () => {
    process.env.ACHATS_EN_LIGNE_AVANT_ESPECES = '2';
    ctx = await demarrer();
  });
  after(async () => {
    delete process.env.ACHATS_EN_LIGNE_AVANT_ESPECES;
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.vider();
    ctx.restaurants.cartes.set(RESTAURANT, carte());
    ctx.restaurants.cartes.set(AUTRE_RESTAURANT, carte());
  });

  const commander = (modePaiement: string, restaurantId = RESTAURANT, qui = CLIENT) =>
    http()
      .post('/commandes')
      .set(en(qui, 'client'))
      .set('Idempotency-Key', randomUUID())
      .send({
        restaurantId,
        mode: 'emporter',
        modePaiement,
        lignes: [{ platId: NDOLE, quantite: 1 }],
      });
  const etat = async () => (await http().get('/commandes/especes').set(en(CLIENT, 'client'))).body;
  const statut = (id: string, s: string, motif?: string) =>
    http()
      .post(`/commandes/${id}/statut`)
      .set(en(PROPRIETAIRE, 'restaurateur'))
      .send({ statut: s, ...(motif ? { motif } : {}) });
  /** Commande payée par Mobile Money, puis retirée par le client. */
  const acheter = async () => {
    const { id } = (await commander('mobile_money')).body as { id: string };
    await commandes(ctx).modifier({ _id: id }, { $set: { statut_paiement: 'reussi' } });
    for (const s of ['acceptee', 'en_preparation', 'prete', 'servie']) {
      assert.equal((await statut(id, s)).status, 200);
    }
    return id;
  };

  test('refusées avant 2 achats en ligne reçus, puis permises une seule fois', async () => {
    assert.deepEqual(await etat(), {
      disponible: false,
      achatsRequis: 2,
      achatsManquants: 2,
      raison: 'achats',
    });
    await acheter();
    // Commandée en ligne mais pas payée : ne compte pas.
    await commander('mobile_money');
    const refus = await commander('especes');
    assert.equal(refus.status, 403);
    assert.equal(refus.body.code, 'ESPECES_APRES_ACHATS');
    assert.equal(refus.body.details.achatsManquants, 1);

    await acheter();
    await acheter();
    assert.deepEqual(await etat(), { disponible: true, achatsRequis: 2, achatsManquants: 0 });
    assert.equal((await commander('especes')).status, 201);
    // Le troisième achat ne se garde pas pour la fois suivante.
    assert.equal((await etat()).achatsManquants, 2);
    assert.equal((await commander('especes')).status, 403);
    await acheter();
    await acheter();
    assert.equal((await commander('especes')).status, 201);
  });

  test('une commande en espèces refusée rend le droit ; un achat remboursé ne compte plus', async () => {
    const achat = await acheter();
    await acheter();
    const { id } = (await commander('especes')).body as { id: string };
    assert.equal((await etat()).disponible, false);
    assert.equal((await statut(id, 'refusee', 'rupture')).status, 200);
    assert.equal((await etat()).disponible, true);
    await commandes(ctx).modifier({ _id: achat }, { $set: { statut_paiement: 'rembourse' } });
    assert.equal((await etat()).achatsManquants, 1);
  });

  test('deux commandes en espèces en même temps : une seule passe', async () => {
    await acheter();
    await acheter();
    const reponses = await Promise.all([
      commander('especes'),
      commander('especes', AUTRE_RESTAURANT),
    ]);
    assert.deepEqual(reponses.map((r) => r.status).sort(), [201, 403]);
  });

  test('les achats d’un client ne servent pas à un autre', async () => {
    await acheter();
    await acheter();
    assert.equal((await commander('especes', RESTAURANT, AUTRE_CLIENT)).status, 403);
  });
});
