import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { ADMIN, demarrer, DEMO, type Contexte } from './aide.js';

let ctx: Contexte;
const http = () => request(ctx.app.getHttpServer());
const noms = (r: { body: { elements: { nom: string }[] } }) => r.body.elements.map((e) => e.nom);

before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

test('GET /health', async () => {
  const r = await http().get('/health');
  assert.equal(r.status, 200);
  assert.equal(r.body.service, 'restaurants');
});

test('GET /categories : quartiers et cuisines bilingues', async () => {
  const r = await http().get('/categories');
  assert.equal(r.status, 200);
  assert.ok(r.body.quartiers.length >= 10);
  assert.deepEqual(r.body.cuisines[0], {
    code: 'camerounaise',
    libelle: { fr: 'Camerounaise', en: 'Cameroonian' },
  });
});

describe('GET /restaurants : filtres', () => {
  test('sans filtre : les 5 restaurants de démo, pagination', async () => {
    const r = await http().get('/restaurants');
    assert.equal(r.status, 200);
    assert.equal(r.body.total, 5);
    assert.equal(r.body.page, 1);
    assert.equal(r.body.taillePage, 20);
    const mama = r.body.elements.find((e: { id: string }) => e.id === DEMO.mamaNdole);
    assert.deepEqual(mama.cuisines, ['africaine', 'camerounaise']);
    assert.equal(mama.prixMoyen, 2250); // (2500 + 2000 + 2000 + 2500) / 4
    assert.equal(mama.services.delaiPreparationMinutes, 25);
    assert.equal(mama.ouvertMaintenant, true);
    assert.deepEqual(mama.position, { lat: 5.4469, lng: 10.0533 }, 'pour la carte de l’app');
    const p2 = await http().get('/restaurants?taillePage=2&page=3');
    assert.equal(p2.body.elements.length, 1);
    assert.equal(p2.body.total, 5);
    const vide = await http().get('/restaurants?taillePage=2&page=9');
    assert.equal(vide.body.elements.length, 0);
    assert.equal(vide.body.total, 5);
  });

  test('quartier, cuisine, livraison, prixMax', async () => {
    assert.deepEqual(noms(await http().get('/restaurants?quartier=foto')), ['Le Braisé de Foto']);
    assert.deepEqual(noms(await http().get('/restaurants?cuisine=camerounaise')), [
      'Chez Mama Ndolé',
      'Le Braisé de Foto',
    ]);
    assert.deepEqual(noms(await http().get('/restaurants?livraison=false')), [
      'Boulangerie du Centre',
      'La Terrasse de Keleng',
    ]);
    assert.deepEqual(noms(await http().get('/restaurants?prixMax=1000')), [
      'Boulangerie du Centre',
    ]);
    assert.deepEqual(noms(await http().get('/restaurants?livraison=true&cuisine=pizza')), [
      'Campus Express',
    ]);
  });

  test('ouvertMaintenant suit les horaires à Dschang, y compris après minuit', async () => {
    ctx.horloge.date = new Date('2026-12-15T23:30:00Z'); // mercredi 00:30 à Dschang
    try {
      assert.deepEqual(noms(await http().get('/restaurants?ouvertMaintenant=true')), [
        'Campus Express',
      ]);
      const fermes = await http().get('/restaurants?ouvertMaintenant=false');
      assert.equal(fermes.body.total, 4);
      assert.ok(
        fermes.body.elements.every((e: { ouvertMaintenant: boolean }) => !e.ouvertMaintenant),
      );
    } finally {
      ctx.horloge.date = new Date('2026-12-16T11:00:00Z');
    }
    // 12:00 : tout est ouvert sauf Campus Express (18:00 – 02:00).
    assert.equal((await http().get('/restaurants?ouvertMaintenant=true')).body.total, 4);
  });

  test('paramètres invalides : 400 VALIDATION', async () => {
    for (const q of ['livraison=oui', 'prixMax=abc', 'taillePage=51', 'page=0']) {
      const r = await http().get(`/restaurants?${q}`);
      assert.equal(r.status, 400, q);
      assert.equal(r.body.code, 'VALIDATION');
    }
  });
});

describe('GET /restaurants/{id}', () => {
  test('fiche avec la carte, plats indisponibles inclus, triée par catégorie', async () => {
    const r = await http().get(`/restaurants/${DEMO.braiseFoto}`);
    assert.equal(r.status, 200);
    assert.equal(r.body.statut, 'valide');
    assert.equal(r.body.horaires.length, 7);
    assert.equal(r.body.carte[0].categorie, 'entree');
    assert.equal(r.body.carte.at(-1).categorie, 'boisson');
    assert.ok(r.body.carte.some((p: { disponible: boolean }) => !p.disponible));
  });

  test('identifiant inconnu ou mal formé : 404 avec message selon la langue', async () => {
    const r = await http().get('/restaurants/pas-un-uuid').set('Accept-Language', 'en-US,en');
    assert.equal(r.status, 404);
    assert.deepEqual(r.body, { code: 'RESTAURANT_INTROUVABLE', message: 'Restaurant not found.' });
    const fr = await http().get('/restaurants/10000000-0000-4000-8000-00000000ffff');
    assert.equal(fr.body.message, 'Restaurant introuvable.');
  });
});

describe('GET /recherche/plats', () => {
  test('« ndole » trouve « Ndolé », sans les plats indisponibles', async () => {
    const r = await http().get('/recherche/plats?q=ndole');
    assert.equal(r.status, 200);
    const plats = r.body.elements.map((e: { plat: { nom: string } }) => e.plat.nom).sort();
    assert.deepEqual(plats, ['Ndolé crevettes', 'Ndolé du dimanche', 'Ndolé viande']);
    assert.equal(r.body.total, 3);
    assert.equal(r.body.elements[0].restaurant.nom.length > 0, true);
    assert.equal(typeof r.body.elements[0].restaurant.ouvertMaintenant, 'boolean');
  });

  test('insensible à la casse et aux accents dans les deux sens', async () => {
    for (const q of ['NDOLÉ', 'Ndolè', 'ndolé crevettes', 'POULET']) {
      const r = await http().get(`/recherche/plats?q=${encodeURIComponent(q)}`);
      assert.ok(r.body.total >= 1, q);
    }
    const pate = await http().get(`/recherche/plats?q=${encodeURIComponent('cafe')}`);
    assert.deepEqual(
      pate.body.elements.map((e: { plat: { nom: string } }) => e.plat.nom),
      ['Café au lait'],
    );
  });

  test('tolère une petite faute de frappe', async () => {
    const r = await http().get('/recherche/plats?q=shawarma%20poulett');
    assert.equal(r.body.elements[0]?.plat.nom, 'Shawarma poulet');
  });

  test('filtres quartier, livraison, prixMax', async () => {
    const q = (s: string) => http().get(`/recherche/plats?q=ndole&${s}`);
    assert.equal((await q('quartier=keleng')).body.total, 1);
    assert.equal((await q('livraison=true')).body.total, 2);
    assert.equal((await q('prixMax=2000')).body.total, 1);
  });

  test('les caractères spéciaux ne servent pas de jokers', async () => {
    const r = await http().get('/recherche/plats?q=%25%25');
    assert.equal(r.body.total, 0);
  });

  test('q absent ou trop court : 400', async () => {
    assert.equal((await http().get('/recherche/plats')).status, 400);
    assert.equal((await http().get('/recherche/plats?q=n')).status, 400);
  });

  test('un restaurant suspendu disparaît de la recherche et de la liste', async () => {
    const d = await http()
      .post(`/admin/restaurants/${DEMO.terrasse}/decision`)
      .set(ADMIN)
      .send({ decision: 'suspendu', motif: 'Contrôle sanitaire' });
    assert.equal(d.status, 200);
    assert.equal((await http().get('/recherche/plats?q=ndole')).body.total, 2);
    assert.equal((await http().get('/restaurants')).body.total, 4);
    assert.equal((await http().get(`/restaurants/${DEMO.terrasse}`)).status, 404);
    assert.equal((await http().get(`/restaurants/${DEMO.terrasse}`).set(ADMIN)).status, 200);
  });
});
