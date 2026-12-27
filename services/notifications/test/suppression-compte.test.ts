import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { CLIENT, demarrer, en, evt, PROPRIETAIRE, RESTAURANT, type Contexte } from './outils.js';

let ctx: Contexte;
before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

test('compte supprimé : appareils, boîte, rôles et rappels effacés, sans toucher aux autres', async () => {
  const reservationId = randomUUID();
  const base = { reservationId, restaurantId: RESTAURANT, clientId: CLIENT };
  await ctx.traitement.traiter(
    evt('comptes.utilisateur.cree', { utilisateurId: CLIENT, roles: ['client'], langue: 'fr' }),
  );
  for (const [qui, jeton] of [
    [CLIENT, 'jeton-client'],
    [PROPRIETAIRE, 'jeton-resto'],
  ])
    await request(ctx.app.getHttpServer())
      .post('/appareils')
      .set(en(qui!, 'client'))
      .send({ jetonFcm: jeton, plateforme: 'android' })
      .expect((r) => assert.ok(r.status < 300, JSON.stringify(r.body)));
  await ctx.traitement.traiter(
    evt('reservations.reservation.creee', {
      ...base,
      date: '2099-01-15',
      heure: '19:00',
      personnes: 2,
    }),
  );
  await ctx.traitement.traiter(
    evt('reservations.reservation.statut_change', {
      ...base,
      ancien: 'demandee',
      nouveau: 'confirmee',
      parUtilisateurId: PROPRIETAIRE,
    }),
  );
  await ctx.traitement.traiter(
    evt('comptes.utilisateur.supprime', { utilisateurId: CLIENT, restaurantIds: [] }),
  );
  const compter = async (table: string, colonne: string, id: string) =>
    (await ctx.base.pool.query(`SELECT 1 FROM ${table} WHERE ${colonne} = $1`, [id])).rowCount;
  assert.equal(await compter('appareils', 'utilisateur_id', CLIENT), 0);
  assert.equal(await compter('notifications', 'utilisateur_id', CLIENT), 0);
  assert.equal(await compter('utilisateurs', 'id', CLIENT), 0);
  assert.equal(await compter('rappels', 'reservation_id', reservationId), 0);
  assert.equal(await compter('appareils', 'utilisateur_id', PROPRIETAIRE), 1);
  assert.equal(await compter('notifications', 'utilisateur_id', PROPRIETAIRE), 1);
});
