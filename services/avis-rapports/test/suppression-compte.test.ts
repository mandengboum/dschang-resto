import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import {
  avis,
  AUTRE_CLIENT,
  CLIENT,
  demarrer,
  en,
  evenement,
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

test('compte supprimé : la note reste, le nom et le commentaire sont effacés', async () => {
  const http = () => request(ctx.app.getHttpServer());
  for (const qui of [CLIENT, AUTRE_CLIENT])
    await http()
      .post(`/restaurants/${RESTAURANT}/avis`)
      .set(en(qui, 'client'))
      .send({ note: 4, commentaire: 'Très bon' })
      .expect(201);
  const e = evenement('comptes.utilisateur.supprime', { utilisateurId: CLIENT, restaurantIds: [] });
  assert.equal(await ctx.projection.appliquer(e), 'applique');
  assert.equal(await ctx.projection.appliquer(e), 'doublon');
  const restants = await avis(ctx).trouver(
    {},
    {
      projection: { _id: 0, client_id: 1, client_nom: 1, commentaire: 1, note: 1 },
      sort: { client_id: 1 },
    },
  );
  assert.deepEqual(restants, [
    { client_id: CLIENT, client_nom: null, commentaire: null, note: 4 },
    { client_id: AUTRE_CLIENT, client_nom: 'Paul F.', commentaire: 'Très bon', note: 4 },
  ]);
});
