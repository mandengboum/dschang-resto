import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { codeDepuis } from '../src/cuisines/cuisines.js';
import { lirePlage, TAILLE_MAX_VIDEO } from '../src/videos/videos.js';
import { ADMIN, AUTRE_RESTO, CLIENT, demarrer, DEMO, PROPRIO_DEMO, type Contexte } from './aide.js';

let ctx: Contexte;
const http = () => request(ctx.app.getHttpServer());

before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

type Qui = Record<string, string>;
const codes = async (qui: Qui = {}) =>
  (await http().get('/categories').set(qui)).body.cuisines.map((c: { code: string }) => c.code);

describe('quartier écrit à la main (option « Autre »)', () => {
  const quartiersVus = async (qui: Qui = {}) =>
    (await http().get('/categories').set(qui)).body.quartiers.map((q: { code: string }) => q.code);
  const inscrire = (quartier: string, services = {}) =>
    http()
      .post('/restaurants')
      .set(AUTRE_RESTO)
      .send({
        nom: 'Chez Nkong',
        adresse: 'Entrée du village',
        quartier,
        telephone: '+237690000777',
        cuisines: ['grillades'],
        position: { lat: 5.4521, lng: 10.0611 },
        horaires: [{ jour: 1, ouverture: '08:00', fermeture: '22:00' }],
        services,
      });

  test('gardé tel quel, public et filtrable une fois le restaurant validé', async () => {
    const r = await inscrire('  nkong   bas ', { livraison: true, zoneLivraison: ['nkong bas'] });
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.equal(r.body.quartier, 'Nkong bas');
    assert.deepEqual(r.body.services.zoneLivraison, ['Nkong bas']);
    assert.ok((await quartiersVus(AUTRE_RESTO)).includes('Nkong bas'));
    assert.ok(!(await quartiersVus()).includes('Nkong bas'), 'encore en attente');
    await http()
      .post(`/admin/restaurants/${r.body.id}/decision`)
      .set(ADMIN)
      .send({ decision: 'valide' })
      .expect(200);
    assert.equal((await quartiersVus()).filter((q: string) => q === 'Nkong bas').length, 1);
    const liste = await http().get('/restaurants').query({ quartier: 'Nkong bas' });
    assert.equal(liste.body.elements.length, 1);
    // Même quartier, autre graphie : l'existant est repris.
    assert.equal((await inscrire('NKONG BAS')).body.quartier, 'Nkong bas');
  });

  test('un quartier de la liste reprend son code ; un nom illisible est refusé', async () => {
    assert.equal((await inscrire('marché a')).body.quartier, 'marche-a');
    for (const q of ['!!', 'x', '<b>foto</b>', 'a'.repeat(41)]) {
      const r = await inscrire(q);
      assert.equal(r.status, 400);
      assert.equal(r.body.details.champs.quartier, 'FORMAT_INVALIDE');
    }
    const z = await inscrire('foto', { livraison: true, zoneLivraison: ['Atlantide'] });
    assert.equal(z.body.details.champs['services.zoneLivraison'], 'CODE_INCONNU');
  });
});

describe('types de cuisine ajoutés par le restaurateur', () => {
  const ajouter = (libelle: unknown, qui: Qui = AUTRE_RESTO) =>
    http().post('/categories/cuisines').set(qui).send({ libelle });

  test('privé tant qu’aucun restaurant validé ne le porte, puis filtre public', async () => {
    const r = await ajouter('  cuisine   sénégalaise ');
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.deepEqual(r.body, {
      code: 'cuisine-senegalaise',
      libelle: { fr: 'Cuisine sénégalaise', en: 'Cuisine sénégalaise' },
    });
    assert.ok((await codes(AUTRE_RESTO)).includes('cuisine-senegalaise'));
    assert.ok((await codes(ADMIN)).includes('cuisine-senegalaise'));
    assert.ok(!(await codes()).includes('cuisine-senegalaise'));
    assert.ok(!(await codes(CLIENT)).includes('cuisine-senegalaise'));

    const resto = await http()
      .post('/restaurants')
      .set(AUTRE_RESTO)
      .send({
        nom: 'Chez Awa',
        adresse: 'Rue de Foto',
        quartier: 'foto',
        telephone: '+237690000888',
        cuisines: ['cuisine-senegalaise', 'grillades'],
        position: { lat: 5.4521, lng: 10.0611 },
        horaires: [{ jour: 1, ouverture: '08:00', fermeture: '22:00' }],
      });
    assert.equal(resto.status, 201, JSON.stringify(resto.body));
    assert.ok(!(await codes()).includes('cuisine-senegalaise'), 'encore en attente');
    await http()
      .post(`/admin/restaurants/${resto.body.id}/decision`)
      .set(ADMIN)
      .send({ decision: 'valide' })
      .expect(200);
    assert.ok((await codes()).includes('cuisine-senegalaise'));
    const liste = await http().get('/restaurants?cuisine=cuisine-senegalaise');
    assert.deepEqual(
      liste.body.elements.map((x: { nom: string }) => x.nom),
      ['Chez Awa'],
    );
  });

  test('un nom déjà connu renvoie le type existant, même en anglais ou sans accent', async () => {
    assert.equal((await ajouter('CAMEROUNAISE')).body.code, 'camerounaise');
    assert.equal((await ajouter('cameroonian')).body.code, 'camerounaise');
    assert.equal((await ajouter('vegetarienne')).body.code, 'vegetarienne');
    // Même code, libellé différent : un nouveau code est créé.
    const cafe = await ajouter('Café');
    assert.match(cafe.body.code, /^cafe-[0-9a-f]{6}$/);
  });

  test('deux ajouts simultanés du même nom donnent un seul type', async () => {
    const r = await Promise.all([ajouter('Libanaise'), ajouter('libanaise', PROPRIO_DEMO)]);
    assert.deepEqual(
      r.map((x) => [x.status, x.body.code]),
      [
        [201, 'libanaise'],
        [201, 'libanaise'],
      ],
    );
  });

  test('refuse client, anonyme et noms invalides', async () => {
    assert.equal((await http().post('/categories/cuisines').send({ libelle: 'X y' })).status, 401);
    assert.equal((await ajouter('Thaïe', CLIENT)).status, 403);
    for (const [libelle, code] of [
      [undefined, 'REQUIS'],
      ['a', 'TROP_COURT'],
      ['x'.repeat(41), 'TROP_LONG'],
      ['<b>pizza</b>', 'FORMAT_INVALIDE'],
      ['1234', 'FORMAT_INVALIDE'],
    ]) {
      const r = await ajouter(libelle);
      assert.equal(r.status, 400);
      assert.equal(r.body.details.champs.libelle, code);
    }
  });

  test('plafond par compte', async () => {
    const qui = { ...AUTRE_RESTO, 'x-utilisateur-id': '00000000-0000-4000-8000-000000000909' };
    for (let i = 0; i < 20; i++) assert.equal((await ajouter(`Spécialité ${i}`, qui)).status, 201);
    const r = await ajouter('Spécialité de trop', qui);
    assert.equal(r.status, 409);
    assert.equal(r.body.code, 'TROP_DE_CUISINES');
    assert.equal((await ajouter('Spécialité 3', qui)).status, 201, 'existant : toujours permis');
  });

  test('code sans accents ni ponctuation', () => {
    assert.equal(codeDepuis('Pâtes & sauces (maison)'), 'pates-sauces-maison');
  });
});

describe('catégorie Grillades de la carte', () => {
  test('acceptée comme les autres', async () => {
    const r = await http()
      .post(`/restaurants/${DEMO.mamaNdole}/plats`)
      .set(PROPRIO_DEMO)
      .send({ nom: 'Porc braisé', prix: 2500, categorie: 'grillades' });
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.equal(r.body.categorie, 'grillades');
  });
});

describe('vidéo de présentation', () => {
  /** Faux MP4 : en-tête `ftyp` puis des octets tous différents d'un morceau à l'autre. */
  const mp4 = (taille = 1_300_000, marque = 'isom') => {
    const o = Buffer.alloc(taille);
    for (let i = 0; i < taille; i += 4) o.writeUInt32BE(i, Math.min(i, taille - 4));
    Buffer.from(`\0\0\0\x18ftyp${marque}`, 'latin1').copy(o);
    return o;
  };
  const envoyer = (o: Buffer, qui: Qui = PROPRIO_DEMO, type = 'video/mp4') =>
    http().post('/videos').set(qui).set('content-type', type).send(o);
  const fiche = (corps: object, qui: Qui = PROPRIO_DEMO) =>
    http().patch(`/restaurants/${DEMO.mamaNdole}`).set(qui).send(corps);
  const lire = (id: string, range?: string) => {
    const r = http().get(`/videos/${id}`).buffer(true);
    return range ? r.set('range', range) : r;
  };
  const chemin = (url: string) => url.replace('/api/v1', '');

  test('envoi, lecture entière et par plages', async () => {
    const o = mp4();
    const r = await envoyer(o);
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.equal(r.body.taille, o.length);
    const tout = await lire(r.body.id);
    assert.equal(tout.status, 200);
    assert.equal(tout.headers['content-type'], 'video/mp4');
    assert.equal(tout.headers['accept-ranges'], 'bytes');
    assert.ok(Buffer.from(tout.body).equals(o));
    const p = await lire(r.body.id, 'bytes=500000-1100000');
    assert.equal(p.status, 206);
    assert.equal(p.headers['content-range'], `bytes 500000-1100000/${o.length}`);
    assert.equal(p.headers['content-length'], '600001');
    assert.ok(Buffer.from(p.body).equals(o.subarray(500000, 1100001)));
    assert.equal((await lire(r.body.id, `bytes=${o.length}-`)).status, 416);
    assert.equal((await lire('pas-un-uuid')).status, 404);
  });

  test('.mov d’iPhone servi en MP4 ; type annoncé faux, photo HEIC et fichier trop lourd refusés', async () => {
    const mov = await envoyer(mp4(5000, 'qt  '), PROPRIO_DEMO, 'video/quicktime');
    assert.equal(mov.body.type, 'video/mp4');
    const faux = await envoyer(Buffer.alloc(5000, 1));
    assert.equal(faux.body.details.champs.contenu, 'VIDEO_INVALIDE');
    assert.equal((await envoyer(mp4(5000, 'heic'))).status, 400);
    const type = await envoyer(mp4(5000), PROPRIO_DEMO, 'video/x-msvideo');
    assert.equal(type.body.details.champs.type, 'VALEUR_NON_PERMISE');
    const lourd = await envoyer(mp4(TAILLE_MAX_VIDEO + 4));
    assert.equal(lourd.status, 413);
    assert.equal(lourd.body.code, 'FICHIER_TROP_LOURD');
    assert.equal((await envoyer(mp4(5000), CLIENT)).status, 403);
    assert.equal((await envoyer(mp4(5000), {})).status, 401);
  });

  test('mise sur la fiche, vue par les clients, remplacée puis retirée', async () => {
    const a = (await envoyer(mp4(5000))).body;
    const r = await fiche({ videoUrl: a.url });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    const vue = await http().get(`/restaurants/${DEMO.mamaNdole}`).set(CLIENT);
    assert.equal(vue.body.videoUrl, a.url);

    const b = (await envoyer(mp4(6000))).body;
    assert.equal((await lire(a.id)).status, 200, 'l’envoi suivant n’efface pas la vidéo en place');
    assert.equal((await fiche({ videoUrl: b.url })).body.videoUrl, b.url);
    await http().get(chemin(a.url)).expect(404);
    // Un autre champ modifié ne touche pas à la vidéo.
    assert.equal((await fiche({ description: 'Bon accueil' })).body.videoUrl, b.url);
    assert.equal((await fiche({ videoUrl: null })).body.videoUrl, undefined);
    await http().get(chemin(b.url)).expect(404);
  });

  test('un envoi jamais enregistré est effacé au suivant', async () => {
    const a = (await envoyer(mp4(5000))).body;
    await envoyer(mp4(5000));
    assert.equal((await lire(a.id)).status, 404);
  });

  test('refuse la vidéo d’un autre et les adresses extérieures', async () => {
    const autre = (await envoyer(mp4(5000), AUTRE_RESTO)).body;
    const r = await fiche({ videoUrl: autre.url });
    assert.equal(r.status, 400);
    assert.equal(r.body.details.champs.videoUrl, 'VIDEO_INCONNUE');
    const ext = await fiche({ videoUrl: 'https://example.org/v.mp4' });
    assert.equal(ext.body.details.champs.videoUrl, 'URL_ATTENDUE');
  });

  test('en-tête Range', () => {
    assert.equal(lirePlage(undefined, 100), undefined);
    assert.deepEqual(lirePlage('bytes=0-', 100), { debut: 0, fin: 99 });
    assert.deepEqual(lirePlage('bytes=10-500', 100), { debut: 10, fin: 99 });
    assert.deepEqual(lirePlage('bytes=-20', 100), { debut: 80, fin: 99 });
    assert.equal(lirePlage('bytes=100-', 100), null);
    assert.equal(lirePlage('bytes=20-10', 100), undefined);
    assert.equal(lirePlage('bytes=0-1,5-6', 100), undefined);
  });
});
