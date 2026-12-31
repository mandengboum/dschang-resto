import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import {
  ADMIN,
  AUTRE_PROPRIETAIRE,
  CLIENT,
  demarrer,
  en,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

const LIVREUR = 'f0f0f0f0-f0f0-4f0f-8f0f-f0f0f0f0f0f0';
const COURSE = '0b000000-0000-4000-8000-000000000001';
const COURSE_2 = '0b000000-0000-4000-8000-000000000002';

describe('notes des livreurs', () => {
  let ctx: Contexte;
  const http = () => request(ctx.app.getHttpServer());

  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.vider();
    for (const id of [COURSE, COURSE_2]) course(id, 'livree');
  });

  const course = (id: string, statut: 'livree' | 'recuperee', livreurId = LIVREUR) =>
    ctx.sources.courses.set(id, {
      id,
      commandeId: id,
      restaurantId: RESTAURANT,
      restaurantNom: 'Chez Mama Dschang',
      livreurId,
      livreurNom: 'Boris K.',
      statut,
    });
  const noter = (corps: object, id = COURSE, qui = PROPRIETAIRE) =>
    http().put(`/courses/${id}/note`).set(en(qui, 'restaurateur')).send(corps);
  const miennes = () => http().get('/livreurs/moi/notes').set(en(LIVREUR, 'livreur'));

  test('une note par course, modifiable ; moyenne visible du livreur et des restaurants', async () => {
    const res = await noter({ note: 5 });
    assert.equal(res.status, 200, JSON.stringify(res.body));
    await noter({ note: 4, commentaire: 'À l’heure' });
    await noter({ note: 5 }, COURSE_2);
    const { body } = await miennes();
    assert.deepEqual([body.noteMoyenne, body.nombreNotes], [4.5, 2]);
    assert.equal(body.elements[0].restaurantNom, 'Chez Mama Dschang');
    const moyennes = await http()
      .get(`/notes-livreurs?ids=${LIVREUR},${CLIENT}`)
      .set(en(AUTRE_PROPRIETAIRE, 'restaurateur'));
    assert.deepEqual(moyennes.body, [{ livreurId: LIVREUR, noteMoyenne: 4.5, nombreNotes: 2 }]);
    const donnees = await http()
      .get(`/restaurants/${RESTAURANT}/notes-livreurs`)
      .set(en(PROPRIETAIRE, 'restaurateur'));
    assert.equal(donnees.body.length, 2);
  });

  test('note basse : explication obligatoire', async () => {
    const res = await noter({ note: 2 });
    assert.equal(res.status, 400);
    assert.ok(res.body.details.champs.commentaire);
    assert.equal((await noter({ note: 2, commentaire: 'Repas renversé' })).status, 200);
  });

  test('refus : autre restaurant, course en cours, inconnue, ou livrée par soi-même', async () => {
    assert.equal(
      (await noter({ note: 5 }, COURSE, AUTRE_PROPRIETAIRE)).body.code,
      'NON_PROPRIETAIRE',
    );
    course(COURSE, 'recuperee');
    assert.equal((await noter({ note: 5 })).body.code, 'COURSE_NON_TERMINEE');
    course(COURSE, 'livree', PROPRIETAIRE);
    assert.equal((await noter({ note: 5 })).body.code, 'PROPRE_RESTAURANT');
    const inconnue = '0b000000-0000-4000-8000-000000000009';
    assert.equal((await noter({ note: 5 }, inconnue)).body.code, 'COURSE_INTROUVABLE');
    const lecture = await http()
      .get(`/restaurants/${RESTAURANT}/notes-livreurs`)
      .set(en(AUTRE_PROPRIETAIRE, 'restaurateur'));
    assert.equal(lecture.status, 403);
  });

  test('le livreur conteste ; l’admin retire la note, qui ne compte plus', async () => {
    const { id } = (await noter({ note: 1, commentaire: 'Nul' })).body;
    await noter({ note: 5 }, COURSE_2);
    const contester = (qui: string) =>
      http()
        .post('/signalements')
        .set(en(qui, 'livreur'))
        .send({ type: 'note_livreur', contenuId: id, motif: 'mensonge' });
    assert.equal((await contester(CLIENT)).status, 404);
    assert.equal((await contester(LIVREUR)).status, 204);
    const liste = await http().get('/admin/notes-livreurs?signales=true').set(en(ADMIN, 'admin'));
    assert.deepEqual(liste.body[0].signalements, ['mensonge']);
    await http()
      .post(`/admin/notes-livreurs/${id}/moderation`)
      .set(en(ADMIN, 'admin'))
      .send({ statut: 'masque', motif: 'Note injuste' })
      .expect(200);
    const { body } = await miennes();
    assert.deepEqual([body.noteMoyenne, body.nombreNotes], [5, 1]);
    // Une note retirée ne revient pas quand le restaurant la modifie.
    assert.equal((await noter({ note: 1, commentaire: 'Encore' })).body.statut, 'masque');
    assert.equal((await miennes()).body.nombreNotes, 1);
  });
});
