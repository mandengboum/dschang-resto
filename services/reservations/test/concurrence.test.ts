import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import {
  CLIENT,
  CONFIG,
  CONTACT,
  demarrer,
  en,
  occupations,
  reservations,
  RESTAURANT,
  type Contexte,
} from './outils.js';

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

/** Total des personnes des réservations qui occupent le créneau. */
const personnesActives = async () =>
  (
    await reservations(ctx).trouver({
      date: '2026-12-18',
      heure: '20:00',
      statut: { $in: ['demandee', 'confirmee'] },
    })
  ).reduce((total, r) => total + r.personnes, 0);

test('40 demandes simultanées de 3 personnes sur 10 places : 3 acceptées, aucune surréservation', async () => {
  const reponses = await Promise.all(Array.from({ length: 40 }, () => tenter(3)));
  const acceptees = reponses.filter((r) => r.status === 201);
  const refusees = reponses.filter((r) => r.status === 409);
  assert.equal(acceptees.length, 3);
  assert.equal(refusees.length, 37);
  assert.ok(refusees.every((r) => r.body.code === 'CRENEAU_COMPLET'));

  const placees = await personnesActives();
  assert.equal(placees, 9);
  assert.ok(placees <= CONFIG.placesParCreneau);
});

test('annulations et réservations simultanées : l’occupation reste égale à la somme des réservations actives', async () => {
  await ctx.base.vider();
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

  const actives = await personnesActives();
  const [occupation] = await occupations(ctx).trouver({ heure: '20:00' });
  assert.equal(actives, occupation!.places_prises);
  assert.ok(actives <= 10);
});
