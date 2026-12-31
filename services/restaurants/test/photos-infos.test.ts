import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { ADMIN, AUTRE_RESTO, CLIENT, demarrer, DEMO, PROPRIO_DEMO, type Contexte } from './aide.js';

let ctx: Contexte;
const http = () => request(ctx.app.getHttpServer());

before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

// Plus petit PNG valide (1×1 pixel transparent).
const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  'base64',
);
const JPEG = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(64, 1)]);

describe('images (photos de restaurants et de plats)', () => {
  test('envoi puis lecture publique avec cache long', async () => {
    const r = await http()
      .post('/images')
      .set(PROPRIO_DEMO)
      .send({ type: 'image/png', contenu: PNG.toString('base64') });
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.match(r.body.url, /^\/api\/v1\/images\/[0-9a-f-]{36}$/);
    const g = await http().get(`/images/${r.body.id}`).buffer(true);
    assert.equal(g.status, 200);
    assert.equal(g.headers['content-type'], 'image/png');
    assert.match(g.headers['cache-control'], /immutable/);
    assert.deepEqual(Buffer.from(g.body), PNG);
  });

  test('accepte le préfixe data: ; refuse anonyme, type faux, contenu non image, trop lourd', async () => {
    const ok = await http()
      .post('/images')
      .set(CLIENT)
      .send({ type: 'image/jpeg', contenu: `data:image/jpeg;base64,${JPEG.toString('base64')}` });
    assert.equal(ok.status, 201);
    assert.equal(
      (await http().post('/images').send({ type: 'image/png', contenu: 'x' })).status,
      401,
    );
    const type = await http()
      .post('/images')
      .set(CLIENT)
      .send({ type: 'image/gif', contenu: 'R0lG' });
    assert.equal(type.body.details.champs.type, 'VALEUR_NON_PERMISE');
    const menteur = await http()
      .post('/images')
      .set(CLIENT)
      .send({ type: 'image/jpeg', contenu: PNG.toString('base64') });
    assert.equal(menteur.body.details.champs.contenu, 'IMAGE_INVALIDE');
    const lourd = Buffer.concat([JPEG, Buffer.alloc(2 * 1024 * 1024)]);
    const t = await http()
      .post('/images')
      .set(CLIENT)
      .send({ type: 'image/jpeg', contenu: lourd.toString('base64') });
    assert.equal(t.status, 400);
    assert.equal(t.body.details.champs.contenu, 'TROP_LOURD');
  });

  test('image privée : visible du propriétaire et de l’admin seulement', async () => {
    const r = await http()
      .post('/images')
      .set(CLIENT)
      .send({ type: 'image/png', contenu: PNG.toString('base64'), privee: true });
    assert.equal((await http().get(`/images/${r.body.id}`)).status, 404);
    assert.equal((await http().get(`/images/${r.body.id}`).set(AUTRE_RESTO)).status, 404);
    const proprio = await http().get(`/images/${r.body.id}`).set(CLIENT);
    assert.equal(proprio.status, 200);
    assert.match(proprio.headers['cache-control'], /no-store/);
    assert.equal((await http().get(`/images/${r.body.id}`).set(ADMIN)).status, 200);
    assert.equal((await http().get('/images/pas-un-uuid')).status, 404);
  });

  test('photo plateforme acceptée pour le restaurant, le logo et un plat', async () => {
    const img = await http()
      .post('/images')
      .set(PROPRIO_DEMO)
      .send({ type: 'image/png', contenu: PNG.toString('base64') });
    const r = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(PROPRIO_DEMO)
      .send({ photos: [img.body.url, 'https://example.org/b.jpg'], logoUrl: img.body.url });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    assert.deepEqual(r.body.photos, [img.body.url, 'https://example.org/b.jpg']);
    assert.equal(r.body.photoUrl, img.body.url, 'la première photo sert de couverture');
    assert.equal(r.body.logoUrl, img.body.url);
    const p = await http()
      .post(`/restaurants/${DEMO.mamaNdole}/plats`)
      .set(PROPRIO_DEMO)
      .send({ nom: 'Koki', prix: 1000, photoUrl: img.body.url });
    assert.equal(p.status, 201, JSON.stringify(p.body));
    assert.equal(p.body.photoUrl, img.body.url);
    const k = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(PROPRIO_DEMO)
      .send({ logoUrl: '/api/v1/images/../../etc' });
    assert.equal(k.body.details.champs.logoUrl, 'URL_ATTENDUE');
  });
});

describe('informations du restaurant (responsable, papiers, encaissement)', () => {
  const infos = {
    whatsapp: '+237690112244',
    email: 'Contact@Mama.cm',
    responsable: { nom: 'Mama Ngo', fonction: 'proprietaire', numeroCni: '123456789' },
    infosLegales: { niu: 'm 0123 4567 8901 a', rccm: 'RC/DSC/2024/A/123' },
    encaissement: { operateur: 'mtn', numero: '+237670000001', titulaire: 'Mama Ngo' },
  };

  test('enregistrées par le propriétaire, visibles de lui et de l’admin', async () => {
    const r = await http().patch(`/restaurants/${DEMO.mamaNdole}`).set(PROPRIO_DEMO).send(infos);
    assert.equal(r.status, 200, JSON.stringify(r.body));
    assert.equal(r.body.email, 'contact@mama.cm');
    assert.equal(r.body.infosLegales.niu, 'M012345678901A');
    assert.deepEqual(r.body.encaissement, infos.encaissement);
    assert.equal(r.body.responsable.fonction, 'proprietaire');
    const admin = await http().get(`/restaurants/${DEMO.mamaNdole}`).set(ADMIN);
    assert.equal(admin.body.responsable.numeroCni, '123456789');
    const mes = await http().get('/restaurants/mes-restaurants').set(PROPRIO_DEMO);
    assert.ok(mes.body.find((x: { id: string }) => x.id === DEMO.mamaNdole).encaissement);
  });

  test('jamais montrées aux clients ni aux anonymes ; contact public visible', async () => {
    for (const qui of [{}, CLIENT, AUTRE_RESTO]) {
      const r = await http().get(`/restaurants/${DEMO.mamaNdole}`).set(qui);
      assert.equal(r.status, 200);
      assert.equal(r.body.whatsapp, '+237690112244');
      assert.equal(r.body.encaissement, undefined);
      assert.equal(r.body.responsable, undefined);
      assert.equal(r.body.infosLegales, undefined);
    }
  });

  test('formats vérifiés ; null efface', async () => {
    const r = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(PROPRIO_DEMO)
      .send({
        whatsapp: '690',
        encaissement: { operateur: 'wave', numero: '+237670000001', titulaire: 'X' },
        responsable: { fonction: 'chef' },
      });
    assert.equal(r.status, 400);
    assert.equal(r.body.details.champs.whatsapp, 'FORMAT_TELEPHONE');
    assert.equal(r.body.details.champs['encaissement.operateur'], 'VALEUR_NON_PERMISE');
    assert.equal(r.body.details.champs['responsable.fonction'], 'VALEUR_NON_PERMISE');
    const e = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(PROPRIO_DEMO)
      .send({ encaissement: null, infosLegales: { rccm: null }, whatsapp: null });
    assert.equal(e.status, 200);
    assert.equal(e.body.encaissement, undefined);
    assert.equal(e.body.infosLegales.rccm, undefined);
    assert.equal(e.body.infosLegales.niu, 'M012345678901A', 'champ non envoyé : inchangé');
    assert.equal(e.body.whatsapp, undefined);
  });

  test('« NA » quand le restaurant n’a pas de registre du commerce', async () => {
    for (const saisi of ['NA', 'na', 'N/A', 'N', ' non ', 'Néant']) {
      const r = await http()
        .patch(`/restaurants/${DEMO.mamaNdole}`)
        .set(PROPRIO_DEMO)
        .send({ infosLegales: { rccm: saisi } });
      assert.equal(r.status, 200, JSON.stringify(r.body));
      assert.equal(r.body.infosLegales.rccm, 'NA');
    }
    const k = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(PROPRIO_DEMO)
      .send({ infosLegales: { rccm: 'RC' } });
    assert.equal(k.status, 400);
    assert.equal(k.body.details.champs['infosLegales.rccm'], 'FORMAT_INVALIDE');
  });

  test('« NA » accepté aussi pour le NIU et la CNI', async () => {
    for (const saisi of ['NA', ' na ', 'N/A', 'Aucun']) {
      const r = await http()
        .patch(`/restaurants/${DEMO.mamaNdole}`)
        .set(PROPRIO_DEMO)
        .send({ responsable: { numeroCni: saisi }, infosLegales: { niu: saisi } });
      assert.equal(r.status, 200, JSON.stringify(r.body));
      assert.equal(r.body.responsable.numeroCni, 'NA');
      assert.equal(r.body.infosLegales.niu, 'NA');
    }
    const k = await http()
      .patch(`/restaurants/${DEMO.mamaNdole}`)
      .set(PROPRIO_DEMO)
      .send({ responsable: { numeroCni: '12' }, infosLegales: { niu: '12' } });
    assert.equal(k.status, 400);
    assert.equal(k.body.details.champs['responsable.numeroCni'], 'FORMAT_INVALIDE');
    assert.equal(k.body.details.champs['infosLegales.niu'], 'FORMAT_INVALIDE');
  });

  test('à l’inscription d’un nouveau restaurant', async () => {
    const r = await http()
      .post('/restaurants')
      .set(AUTRE_RESTO)
      .send({
        nom: 'Chez Lili',
        adresse: 'Rue de Foto',
        quartier: 'foto',
        telephone: '+237690000777',
        cuisines: ['camerounaise'],
        position: { lat: 5.4521, lng: 10.0611 },
        horaires: [{ jour: 1, ouverture: '08:00', fermeture: '22:00' }],
        ...infos,
      });
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.equal(r.body.statut, 'en_attente');
    assert.equal(r.body.encaissement.operateur, 'mtn');
  });
});
