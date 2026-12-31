import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import {
  avis,
  ADMIN,
  AUTRE_CLIENT,
  AUTRE_PROPRIETAIRE,
  AUTRE_RESTAURANT,
  CLIENT,
  demarrer,
  en,
  PROPRIETAIRE,
  RESTAURANT,
  NDOLE,
  venteTerminee,
  type Contexte,
} from './outils.js';

describe('avis', () => {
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
    ctx.sources.indisponible = false;
  });

  const noter = (note: number, qui = CLIENT, commentaire?: string, resto = RESTAURANT) =>
    http()
      .post(`/restaurants/${resto}/avis`)
      .set(en(qui, 'client'))
      .send({ note, ...(commentaire ? { commentaire } : {}) });

  describe('règle d’éligibilité', () => {
    test('201 avec une commande livrée ou servie ; nom affiché = prénom et initiale', async () => {
      const res = await noter(4, CLIENT, 'Très bon ndolé');
      assert.equal(res.status, 201, JSON.stringify(res.body));
      assert.equal(res.body.note, 4);
      assert.equal(res.body.clientNom, 'Amina N.');
      assert.equal(res.body.commentaire, 'Très bon ndolé');
      assert.equal(res.body.statut, 'publie');
    });

    test('403 COMMANDE_REQUISE sans commande terminée dans ce restaurant', async () => {
      const res = await noter(5, CLIENT, undefined, AUTRE_RESTAURANT);
      assert.equal(res.status, 403);
      assert.equal(res.body.code, 'COMMANDE_REQUISE');
      assert.equal((await ctx.evenements()).length, 0);
    });

    test('403 ROLE_REQUIS pour un restaurateur, 401 sans identité', async () => {
      const r1 = await http()
        .post(`/restaurants/${RESTAURANT}/avis`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ note: 5 });
      assert.equal(r1.status, 403);
      assert.equal(r1.body.code, 'ROLE_REQUIS');
      const r2 = await http().post(`/restaurants/${RESTAURANT}/avis`).send({ note: 5 });
      assert.equal(r2.status, 401);
    });

    test('400 VALIDATION : note hors 1..5, commentaire trop long', async () => {
      assert.equal((await noter(6)).status, 400);
      assert.equal((await noter(0)).status, 400);
      const long = await noter(3, CLIENT, 'x'.repeat(1001));
      assert.equal(long.status, 400);
      assert.ok(long.body.details.champs.commentaire);
    });

    test('503 si Commandes ne répond pas', async () => {
      ctx.sources.indisponible = true;
      const res = await noter(4);
      assert.equal(res.status, 503);
      assert.equal(res.body.code, 'SERVICE_INDISPONIBLE');
    });
  });

  describe('moyenne et événements', () => {
    test('un avis par client : la modification remplace la note et republie la moyenne', async () => {
      await noter(4);
      await noter(2, AUTRE_CLIENT);
      const modif = await noter(5, CLIENT, 'Encore mieux');
      assert.equal(modif.status, 201);

      assert.equal(await avis(ctx).compter({}), 2);

      const publies = (await ctx.evenements()).filter((e) => e.sujet === 'avis.avis.publie');
      assert.equal(publies.length, 3);
      assert.deepEqual(
        publies.map((e) => [
          (e.donnees as { noteMoyenne: number }).noteMoyenne,
          (e.donnees as { nombreAvis: number }).nombreAvis,
        ]),
        [
          [4, 1],
          [3, 2],
          [3.5, 2],
        ],
      );

      const liste = await http().get(`/restaurants/${RESTAURANT}/avis`);
      assert.equal(liste.status, 200);
      assert.equal(liste.body.total, 2);
      assert.equal(liste.body.noteMoyenne, 3.5);
      assert.deepEqual(liste.body.repartition, { 1: 0, 2: 1, 3: 0, 4: 0, 5: 1 });
    });

    test('masquer exige un motif, retire l’avis de la moyenne et publie avis.avis.masque', async () => {
      const a = (await noter(1)).body;
      await noter(5, AUTRE_CLIENT);
      const sansMotif = await http()
        .post(`/admin/avis/${a.id}/moderation`)
        .set(en(ADMIN, 'admin'))
        .send({ statut: 'masque' });
      assert.equal(sansMotif.status, 400);
      assert.equal(sansMotif.body.code, 'MOTIF_REQUIS');

      const res = await http()
        .post(`/admin/avis/${a.id}/moderation`)
        .set(en(ADMIN, 'admin'))
        .send({ statut: 'masque', motif: 'Propos injurieux' });
      assert.equal(res.status, 200);
      assert.equal(res.body.statut, 'masque');
      const masque = (await ctx.evenements()).find((e) => e.sujet === 'avis.avis.masque');
      assert.deepEqual(masque?.donnees, {
        avisId: a.id,
        restaurantId: RESTAURANT,
        adminId: ADMIN,
        motif: 'Propos injurieux',
        noteMoyenne: 5,
        nombreAvis: 1,
      });

      const liste = await http().get(`/restaurants/${RESTAURANT}/avis`);
      assert.equal(liste.body.total, 1);
      assert.equal(liste.body.noteMoyenne, 5);

      // Le client modifie son avis masqué : il reste masqué, rien n'est publié.
      const avant = (await ctx.evenements()).length;
      const modif = await noter(2);
      assert.equal(modif.body.statut, 'masque');
      assert.equal((await ctx.evenements()).length, avant);

      // Republier l'avis recalcule la moyenne.
      const re = await http()
        .post(`/admin/avis/${a.id}/moderation`)
        .set(en(ADMIN, 'admin'))
        .send({ statut: 'publie' });
      assert.equal(re.status, 200);
      const dernier = (await ctx.evenements()).at(-1)!;
      assert.equal(dernier.sujet, 'avis.avis.publie');
      assert.deepEqual(
        [
          (dernier.donnees as { noteMoyenne: number }).noteMoyenne,
          (dernier.donnees as { nombreAvis: number }).nombreAvis,
        ],
        [3.5, 2],
      );
    });

    test('modération réservée à l’admin ; liste admin filtrable', async () => {
      const a = (await noter(3)).body;
      const refuse = await http()
        .post(`/admin/avis/${a.id}/moderation`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'masque', motif: 'x' });
      assert.equal(refuse.status, 403);

      await http()
        .post(`/admin/avis/${a.id}/moderation`)
        .set(en(ADMIN, 'admin'))
        .send({ statut: 'masque', motif: 'spam' });
      await noter(5, AUTRE_CLIENT);
      const masques = await http().get('/admin/avis?statut=masque').set(en(ADMIN, 'admin'));
      assert.equal(masques.status, 200);
      assert.deepEqual(
        masques.body.map((x: { id: string }) => x.id),
        [a.id],
      );
      const tous = await http()
        .get(`/admin/avis?restaurantId=${RESTAURANT}`)
        .set(en(ADMIN, 'admin'));
      assert.equal(tous.body.length, 2);
      const introuvable = await http()
        .post('/admin/avis/99999999-9999-4999-8999-999999999999/moderation')
        .set(en(ADMIN, 'admin'))
        .send({ statut: 'publie' });
      assert.equal(introuvable.status, 404);
      assert.equal(introuvable.body.code, 'AVIS_INTROUVABLE');
    });
  });

  test('lecteur connecté : son avis et le droit de noter ; pas d’avis sur son propre restaurant', async () => {
    await venteTerminee(ctx, CLIENT, { id: NDOLE, nom: 'Ndolé' });
    await noter(4);
    const url = `/restaurants/${RESTAURANT}/avis`;
    const lu = await http().get(url).set(en(CLIENT, 'client'));
    assert.equal(lu.body.monAvis.note, 4);
    assert.equal(lu.body.peutNoter, true);
    const anonyme = await http().get(url);
    assert.equal(anonyme.body.monAvis, undefined);
    assert.equal(anonyme.body.peutNoter, false);

    ctx.sources.commandesTerminees.add(`${PROPRIETAIRE}:${RESTAURANT}`);
    const res = await http()
      .post(url)
      .set(en(PROPRIETAIRE, 'client', 'restaurateur'))
      .send({ note: 5 });
    assert.equal(res.body.code, 'PROPRE_RESTAURANT');
  });

  describe('réponse du restaurateur', () => {
    test('le propriétaire répond (modifiable) ; avis.reponse.publiee', async () => {
      const a = (await noter(4)).body;
      const r1 = await http()
        .put(`/avis/${a.id}/reponse`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ texte: 'Merci !' });
      assert.equal(r1.status, 200, JSON.stringify(r1.body));
      assert.equal(r1.body.reponse.texte, 'Merci !');
      const r2 = await http()
        .put(`/avis/${a.id}/reponse`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ texte: 'Merci beaucoup !' });
      assert.equal(r2.body.reponse.texte, 'Merci beaucoup !');
      const reponses = (await ctx.evenements()).filter((e) => e.sujet === 'avis.reponse.publiee');
      assert.equal(reponses.length, 2);
      assert.deepEqual(reponses[0]!.donnees, {
        avisId: a.id,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
      });

      const liste = await http().get(`/restaurants/${RESTAURANT}/avis`);
      assert.equal(liste.body.elements[0].reponse.texte, 'Merci beaucoup !');
    });

    test('403 NON_PROPRIETAIRE pour un autre restaurateur, 404 pour un avis inconnu', async () => {
      const a = (await noter(4)).body;
      const res = await http()
        .put(`/avis/${a.id}/reponse`)
        .set(en(AUTRE_PROPRIETAIRE, 'restaurateur'))
        .send({ texte: 'Hum' });
      assert.equal(res.status, 403);
      assert.equal(res.body.code, 'NON_PROPRIETAIRE');
      const inconnu = await http()
        .put('/avis/99999999-9999-4999-8999-999999999999/reponse')
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ texte: 'Hum' });
      assert.equal(inconnu.status, 404);
    });
  });

  test('liste publique paginée, plus récents d’abord, messages en anglais', async () => {
    await noter(3);
    await noter(5, AUTRE_CLIENT);
    const p1 = await http().get(`/restaurants/${RESTAURANT}/avis?page=1&taillePage=1`);
    assert.equal(p1.body.elements.length, 1);
    assert.equal(p1.body.total, 2);
    assert.equal(p1.body.elements[0].clientNom, 'Paul F.');
    const mauvaise = await http()
      .get(`/restaurants/${RESTAURANT}/avis?taillePage=51`)
      .set('Accept-Language', 'en');
    assert.equal(mauvaise.status, 400);
    assert.equal(mauvaise.body.message, 'Invalid data.');
  });

  test('l’outbox publie les événements sur le flux', async () => {
    await noter(4);
    ctx.publicateur.publies = [];
    assert.equal(await ctx.outbox.vider(), 1);
    assert.equal(ctx.publicateur.publies[0]!.sujet, 'avis.avis.publie');
  });
});
