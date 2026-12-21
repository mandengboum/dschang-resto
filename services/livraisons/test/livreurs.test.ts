import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import {
  ADMIN,
  AUTRE_INDEPENDANT,
  AUTRE_PROPRIETAIRE,
  AUTRE_RESTAURANT,
  CLIENT,
  demarrer,
  en,
  INDEPENDANT,
  independantRattache,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

const INSCRIPTION = {
  nom: 'Paul Livreur',
  telephone: '+237670000001',
  pieceIdentiteUrl: 'https://exemple.cm/cni.jpg',
  moyen: 'moto',
};

describe('livreurs et collaborations', () => {
  let ctx: Contexte;
  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.vider();
    ctx.sources.rolesAjoutes = [];
  });

  const inscrire = (qui = INDEPENDANT, corps: Record<string, unknown> = INSCRIPTION) =>
    ctx.http().post('/livreurs').set(en(qui, 'client')).send(corps);
  const decider = (id: string, corps: Record<string, unknown>, qui = ADMIN, ...roles: string[]) =>
    ctx
      .http()
      .post(`/admin/livreurs/${id}/decision`)
      .set(en(qui, ...(roles.length ? roles : ['admin'])))
      .send(corps);

  describe('inscription d’un indépendant', () => {
    test('201 en_attente, rôle demandé à Comptes, événement inscrit', async () => {
      const res = await inscrire();
      assert.equal(res.status, 201, JSON.stringify(res.body));
      assert.deepEqual(res.body, {
        id: INDEPENDANT,
        nom: 'Paul Livreur',
        telephone: '+237670000001',
        type: 'independant',
        statut: 'en_attente',
        disponible: false,
        moyen: 'moto',
        pieceIdentiteUrl: 'https://exemple.cm/cni.jpg',
        restaurants: [],
      });
      assert.deepEqual(ctx.sources.rolesAjoutes, [{ utilisateurId: INDEPENDANT }]);
      const evts = await ctx.evenements();
      assert.deepEqual(
        evts.map((e) => [e.sujet, e.donnees]),
        [['livraisons.livreur.inscrit', { livreurId: INDEPENDANT, type: 'independant' }]],
      );
    });

    test('409 LIVREUR_DEJA_INSCRIT, 400 VALIDATION, 401 sans identité', async () => {
      await inscrire().expect(201);
      assert.equal((await inscrire()).body.code, 'LIVREUR_DEJA_INSCRIT');
      const r = await inscrire(AUTRE_INDEPENDANT, {
        nom: '',
        telephone: '690',
        pieceIdentiteUrl: 'ftp://x',
      });
      assert.equal(r.status, 400);
      assert.deepEqual(Object.keys(r.body.details.champs).sort(), [
        'nom',
        'pieceIdentiteUrl',
        'telephone',
      ]);
      assert.equal((await ctx.http().post('/livreurs').send(INSCRIPTION)).status, 401);
    });

    test('pièce d’identité facultative à l’inscription', async () => {
      const r = await inscrire(AUTRE_INDEPENDANT, { nom: 'Bob', telephone: '+237670000088' });
      assert.equal(r.status, 201, JSON.stringify(r.body));
      assert.equal(r.body.statut, 'en_attente');
    });

    test('message en anglais selon Accept-Language', async () => {
      const r = await ctx
        .http()
        .get('/livreurs/moi')
        .set(en(CLIENT, 'client'))
        .set('Accept-Language', 'en');
      assert.equal(r.status, 404);
      assert.deepEqual(r.body, { code: 'LIVREUR_INTROUVABLE', message: 'Courier not found.' });
    });
  });

  describe('décision de l’admin', () => {
    test('valider : livreur valide, pièce visible par l’admin et le livreur lui-même', async () => {
      await inscrire().expect(201);
      const liste = await ctx
        .http()
        .get('/admin/livreurs?statut=en_attente')
        .set(en(ADMIN, 'admin'))
        .expect(200);
      assert.equal(liste.body[0].pieceIdentiteUrl, INSCRIPTION.pieceIdentiteUrl);
      const res = await decider(INDEPENDANT, { decision: 'valide' }).expect(200);
      assert.equal(res.body.statut, 'valide');
      const moi = await ctx.http().get('/livreurs/moi').set(en(INDEPENDANT, 'livreur')).expect(200);
      assert.equal(moi.body.pieceIdentiteUrl, INSCRIPTION.pieceIdentiteUrl);
      const evts = await ctx.evenements();
      assert.deepEqual(evts.at(-1)!.donnees, {
        livreurId: INDEPENDANT,
        ancien: 'en_attente',
        nouveau: 'valide',
        parUtilisateurId: ADMIN,
      });
    });

    test('motif requis pour refuser, transitions interdites, admin seulement', async () => {
      await inscrire().expect(201);
      assert.equal((await decider(INDEPENDANT, { decision: 'refuse' })).body.code, 'MOTIF_REQUIS');
      assert.equal(
        (await decider(INDEPENDANT, { decision: 'suspendu', motif: 'x' })).body.code,
        'TRANSITION_INTERDITE',
      );
      assert.equal(
        (await decider(INDEPENDANT, { decision: 'valide' }, PROPRIETAIRE, 'restaurateur')).status,
        403,
      );
      assert.equal(
        (await ctx.http().get('/admin/livreurs').set(en(CLIENT, 'client'))).body.code,
        'ROLE_REQUIS',
      );
      await decider(INDEPENDANT, { decision: 'valide' }).expect(200);
      await ctx
        .http()
        .put('/livreurs/moi/disponibilite')
        .set(en(INDEPENDANT))
        .send({ disponible: true })
        .expect(200);
      const s = await decider(INDEPENDANT, { decision: 'suspendu', motif: 'plainte' }).expect(200);
      assert.equal(s.body.disponible, false, 'un livreur suspendu n’est plus disponible');
    });

    test('un livreur non validé ne peut pas se déclarer disponible', async () => {
      await inscrire().expect(201);
      const r = await ctx
        .http()
        .put('/livreurs/moi/disponibilite')
        .set(en(INDEPENDANT))
        .send({ disponible: true });
      assert.equal(r.status, 409);
      assert.equal(r.body.code, 'LIVREUR_NON_VALIDE');
    });
  });

  describe('livreur du restaurant', () => {
    test('ajouté par le propriétaire : compte créé par Comptes, valide d’office, rattaché', async () => {
      const res = await ctx
        .http()
        .post(`/restaurants/${RESTAURANT}/livreurs`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ nom: 'Jean Moto', telephone: '+237699000002' });
      assert.equal(res.status, 201, JSON.stringify(res.body));
      assert.equal(res.body.type, 'restaurant');
      assert.equal(res.body.statut, 'valide');
      assert.deepEqual(res.body.restaurants, [
        { restaurantId: RESTAURANT, restaurantNom: 'Chez Mama Dschang' },
      ]);
      assert.deepEqual(ctx.sources.rolesAjoutes, [
        { telephone: '+237699000002', nom: 'Jean Moto' },
      ]);
      const liste = await ctx
        .http()
        .get(`/restaurants/${RESTAURANT}/livreurs`)
        .set(en(PROPRIETAIRE, 'restaurateur'));
      assert.deepEqual(
        liste.body.map((l: { id: string }) => l.id),
        [res.body.id],
      );
      // Le même téléphone ne peut pas être ajouté une seconde fois (ici ou ailleurs).
      const encore = await ctx
        .http()
        .post(`/restaurants/${AUTRE_RESTAURANT}/livreurs`)
        .set(en(AUTRE_PROPRIETAIRE, 'restaurateur'))
        .send({ nom: 'Jean Moto', telephone: '+237699000002' });
      assert.equal(encore.body.code, 'LIVREUR_DEJA_INSCRIT');
    });

    test('droits : NON_PROPRIETAIRE pour un autre restaurateur, ROLE_REQUIS pour un client, admin permis', async () => {
      const corps = { nom: 'Jean', telephone: '+237699000003' };
      const url = `/restaurants/${RESTAURANT}/livreurs`;
      assert.equal(
        (await ctx.http().post(url).set(en(AUTRE_PROPRIETAIRE, 'restaurateur')).send(corps)).body
          .code,
        'NON_PROPRIETAIRE',
      );
      assert.equal(
        (await ctx.http().post(url).set(en(CLIENT, 'client')).send(corps)).body.code,
        'ROLE_REQUIS',
      );
      assert.equal(
        (await ctx.http().get(url).set(en(AUTRE_PROPRIETAIRE, 'restaurateur'))).status,
        403,
      );
      assert.equal((await ctx.http().post(url).set(en(ADMIN, 'admin')).send(corps)).status, 201);
    });
  });

  describe('collaborations', () => {
    test('parcours complet : demande, acceptation, rattachement, fin par le livreur', async () => {
      const colId = await independantRattache(ctx);
      const moi = await ctx.http().get('/livreurs/moi').set(en(INDEPENDANT, 'livreur')).expect(200);
      assert.deepEqual(moi.body.restaurants, [
        { restaurantId: RESTAURANT, restaurantNom: 'Chez Mama Dschang' },
      ]);
      const liste = await ctx
        .http()
        .get(`/restaurants/${RESTAURANT}/collaborations?statut=acceptee`)
        .set(en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(liste.body.length, 1);
      assert.equal(liste.body[0].livreurNom, 'Paul Livreur');
      assert.equal(liste.body[0].restaurantNom, 'Chez Mama Dschang');

      const fin = await ctx
        .http()
        .post(`/collaborations/${colId}/statut`)
        .set(en(INDEPENDANT, 'livreur'))
        .send({ statut: 'terminee' });
      assert.equal(fin.status, 200);
      assert.equal(fin.body.statut, 'terminee');
      const apres = await ctx
        .http()
        .get(`/restaurants/${RESTAURANT}/livreurs`)
        .set(en(PROPRIETAIRE, 'restaurateur'));
      assert.deepEqual(apres.body, []);
      const sujets = (await ctx.evenements())
        .map((e) => e.sujet)
        .filter((s) => s.includes('collaboration'));
      assert.deepEqual(sujets, [
        'livraisons.collaboration.demandee',
        'livraisons.collaboration.acceptee',
        'livraisons.collaboration.terminee',
      ]);
    });

    test('règles : livreur non validé, doublon, restaurant inconnu, livreur ne peut pas accepter', async () => {
      await inscrire().expect(201);
      const demander = (restaurantId = RESTAURANT) =>
        ctx
          .http()
          .post('/livreurs/moi/collaborations')
          .set(en(INDEPENDANT, 'livreur'))
          .send({ restaurantId });
      assert.equal((await demander()).body.code, 'LIVREUR_NON_VALIDE');
      await decider(INDEPENDANT, { decision: 'valide' }).expect(200);
      const d = await demander().expect(201);
      assert.equal(d.body.statut, 'demandee');
      assert.equal((await demander()).body.code, 'COLLABORATION_EXISTANTE');
      assert.equal(
        (await demander('99999999-9999-4999-8999-999999999999')).body.code,
        'RESTAURANT_INTROUVABLE',
      );
      const r = await ctx
        .http()
        .post(`/collaborations/${d.body.id}/statut`)
        .set(en(INDEPENDANT, 'livreur'))
        .send({ statut: 'acceptee' });
      assert.equal(r.body.code, 'ROLE_REQUIS');
      const autre = await ctx
        .http()
        .post(`/collaborations/${d.body.id}/statut`)
        .set(en(AUTRE_PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'acceptee' });
      assert.equal(autre.body.code, 'NON_PROPRIETAIRE');
      const refus = await ctx
        .http()
        .post(`/collaborations/${d.body.id}/statut`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'refusee' });
      assert.equal(refus.body.statut, 'refusee');
      const encore = await ctx
        .http()
        .post(`/collaborations/${d.body.id}/statut`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'acceptee' });
      assert.equal(encore.body.code, 'TRANSITION_INTERDITE');
      // Après un refus, une nouvelle demande est possible.
      assert.equal((await demander()).status, 201);
      const miennes = await ctx
        .http()
        .get('/livreurs/moi/collaborations')
        .set(en(INDEPENDANT, 'livreur'));
      assert.deepEqual(miennes.body.map((c: { statut: string }) => c.statut).sort(), [
        'demandee',
        'refusee',
      ]);
    });

    test('un livreur du restaurant ne demande pas de collaboration', async () => {
      const l = await ctx
        .http()
        .post(`/restaurants/${RESTAURANT}/livreurs`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ nom: 'Jean', telephone: '+237699000004' });
      const r = await ctx
        .http()
        .post('/livreurs/moi/collaborations')
        .set(en(l.body.id, 'livreur'))
        .send({ restaurantId: AUTRE_RESTAURANT });
      assert.equal(r.body.code, 'LIVREUR_NON_VALIDE');
    });
  });
});
