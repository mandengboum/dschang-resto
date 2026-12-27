import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { CLIENT, CONFIG, CONTACT, demarrer, en, RESTAURANT, type Contexte } from './outils.js';

let ctx: Contexte;
before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

const tenter = (personnes: number, client = randomUUID()) =>
  request(ctx.app.getHttpServer())
    .post('/reservations')
    .set(en(client, 'client'))
    .set('Idempotency-Key', randomUUID())
    .send({ restaurantId: RESTAURANT, date: '2026-12-18', heure: '20:00', personnes, ...CONTACT });

test('40 demandes simultanées de 3 personnes sur 10 places : 3 acceptées, aucune surréservation', async () => {
  const reponses = await Promise.all(Array.from({ length: 40 }, () => tenter(3)));
  const acceptees = reponses.filter((r) => r.status === 201);
  const refusees = reponses.filter((r) => r.status === 409);
  assert.equal(acceptees.length, 3);
  assert.equal(refusees.length, 37);
  assert.ok(refusees.every((r) => r.body.code === 'CRENEAU_COMPLET'));

  const { rows } = await ctx.base.pool.query(
    `SELECT coalesce(sum(personnes), 0)::int AS placees FROM reservations
     WHERE restaurant_id = $1 AND date = '2026-12-18' AND heure = '20:00' AND statut IN ('demandee', 'confirmee')`,
    [RESTAURANT],
  );
  assert.equal(rows[0].placees, 9);
  assert.ok(rows[0].placees <= CONFIG.placesParCreneau);
});

test('annulations et réservations simultanées : l’occupation reste égale à la somme des réservations actives', async () => {
  await ctx.base.pool.query(
    'TRUNCATE reservations, occupation_creneaux, historique_statuts, outbox CASCADE',
  );
  const premieres = await Promise.all(Array.from({ length: 5 }, () => tenter(2, CLIENT)));
  assert.ok(
    premieres.every((r) => r.status === 201),
    'le créneau est plein (10/10)',
  );

  // On annule 3 réservations pendant que 20 autres demandes de 2 personnes arrivent.
  const melange = await Promise.all([
    ...premieres
      .slice(0, 3)
      .map((r) =>
        request(ctx.app.getHttpServer())
          .post(`/reservations/${r.body.id}/statut`)
          .set(en(CLIENT, 'client'))
          .send({ statut: 'annulee' }),
      ),
    ...Array.from({ length: 20 }, () => tenter(2)),
  ]);
  assert.ok(melange.slice(0, 3).every((r) => r.status === 200));

  const { rows } = await ctx.base.pool.query(
    `SELECT
       (SELECT coalesce(sum(personnes), 0)::int FROM reservations
         WHERE heure = '20:00' AND statut IN ('demandee', 'confirmee')) AS actives,
       (SELECT places_prises FROM occupation_creneaux WHERE heure = '20:00') AS occupation`,
  );
  assert.equal(rows[0].actives, rows[0].occupation);
  assert.ok(rows[0].actives <= 10);
});
