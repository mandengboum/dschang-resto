import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import request from 'supertest';
import type { DocMorceau, DocRestaurant } from '../src/db/collections.js';
import { repondre } from '../src/nats/requetes-internes.js';
import { demarrer, DEMO, PROPRIO_DEMO, type Contexte } from './aide.js';

let ctx: Contexte;
const restaurants = () => ctx.base.acces.col<DocRestaurant>('restaurants');
before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

// PNG 1 × 1.
const IMAGE =
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

test('propriétaire supprimé : restaurants retirés, images et papiers effacés', async () => {
  const http = () => request(ctx.app.getHttpServer());
  const image = await http()
    .post('/images')
    .set(PROPRIO_DEMO)
    .send({ type: 'image/png', contenu: IMAGE })
    .expect(201);
  const video = await http()
    .post('/videos')
    .set(PROPRIO_DEMO)
    .set('content-type', 'video/mp4')
    .send(Buffer.from('\0\0\0\x18ftypisom\0\0\0\0', 'latin1'))
    .expect(201);
  await http()
    .patch(`/restaurants/${DEMO.mamaNdole}`)
    .set(PROPRIO_DEMO)
    .send({ videoUrl: video.body.url })
    .expect(200);
  await restaurants().modifier(
    { _id: DEMO.mamaNdole },
    { $set: { responsable_cni: '123', momo_numero: '+237690000001' } },
  );
  const avant = await repondre(ctx.service, 'restaurants.utilisateur.restaurants', {
    utilisateurId: DEMO.proprietaire,
  });
  assert.ok('restaurantIds' in avant && avant.restaurantIds.includes(DEMO.mamaNdole));
  const invalide = await repondre(ctx.service, 'restaurants.utilisateur.restaurants', {});
  assert.deepEqual(invalide, { erreur: { code: 'VALIDATION' } });

  const e: Evenement<'comptes.utilisateur.supprime'> = {
    id: randomUUID(),
    sujet: 'comptes.utilisateur.supprime',
    version: 1,
    produitLe: new Date().toISOString(),
    donnees: { utilisateurId: DEMO.proprietaire, restaurantIds: avant.restaurantIds },
  };
  assert.equal(await ctx.service.surCompteSupprime(e), 'applique');
  assert.equal(await ctx.service.surCompteSupprime(e), 'doublon');
  assert.equal((await http().get(`/images/${image.body.id}`)).status, 404);
  assert.equal((await http().get(`/videos/${video.body.id}`)).status, 404);
  assert.equal((await http().get('/restaurants')).body.elements.length, 0);
  const r = (await restaurants().un({ _id: DEMO.mamaNdole }))!;
  assert.ok(r.nom);
  assert.equal(r.statut, 'refuse');
  assert.equal(r.video_id, null);
  assert.equal(await ctx.base.acces.col<DocMorceau>('videos_morceaux').compter({}), 0);
  assert.deepEqual([r.telephone, r.responsable_cni, r.momo_numero], ['', null, null]);
});
