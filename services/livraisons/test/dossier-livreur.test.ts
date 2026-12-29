import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import {
  ADMIN,
  CLIENT,
  demarrer,
  en,
  INDEPENDANT,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

const COMPLET = {
  nom: 'Paul Livreur',
  telephone: '+237670000001',
  moyen: 'moto',
  photoUrl: '/api/v1/images/0b6d3c4e-1f2a-4b5c-8d9e-0f1a2b3c4d5e',
  pieceIdentiteUrl: '/api/v1/images/1b6d3c4e-1f2a-4b5c-8d9e-0f1a2b3c4d5e',
  zones: ['foto', 'centre-ville', 'foto'],
  numeroCni: ' 123456789 ',
  numeroPermis: 'a-0012345',
  immatriculation: 'ou 123 ab',
  mobileMoney: { operateur: 'orange', numero: '+237690000001' },
  contactUrgence: { nom: 'Marie', telephone: '+237690000002' },
};

describe('dossier du livreur (inscription et profil)', () => {
  let ctx: Contexte;
  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.vider();
  });

  const inscrire = (corps: Record<string, unknown> = COMPLET) =>
    ctx.http().post('/livreurs').set(en(INDEPENDANT, 'client')).send(corps);

  test('inscription complète : photo, quartiers et dossier privé', async () => {
    const r = await inscrire();
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.equal(r.body.photoUrl, COMPLET.photoUrl);
    assert.deepEqual(r.body.zones, ['foto', 'centre-ville']);
    assert.deepEqual(r.body.dossier, {
      numeroCni: '123456789',
      numeroPermis: 'A-0012345',
      immatriculation: 'OU 123 AB',
      mobileMoney: { operateur: 'orange', numero: '+237690000001' },
      contactUrgence: { nom: 'Marie', telephone: '+237690000002' },
    });
    const moi = await ctx.http().get('/livreurs/moi').set(en(INDEPENDANT, 'livreur'));
    assert.equal(moi.body.dossier.numeroCni, '123456789');
    assert.equal(moi.body.pieceIdentiteUrl, COMPLET.pieceIdentiteUrl);
  });

  test('un quartier écrit à la main (option « Autre ») est accepté', async () => {
    const r = await inscrire({ ...COMPLET, zones: ['foto', 'Nkong bas'] });
    assert.equal(r.status, 201, JSON.stringify(r.body));
    assert.deepEqual(r.body.zones, ['foto', 'Nkong bas']);
  });

  test('l’admin voit le dossier ; jamais le restaurant', async () => {
    await inscrire().expect(201);
    const admin = await ctx.http().get('/admin/livreurs').set(en(ADMIN, 'admin'));
    const l = admin.body.find((x: { id: string }) => x.id === INDEPENDANT);
    assert.equal(l.dossier.immatriculation, 'OU 123 AB');
    // Le restaurant ne voit ses livreurs qu'une fois la collaboration acceptée ; ici, la vue
    // des demandes ne contient pas le dossier.
    await ctx
      .http()
      .post(`/admin/livreurs/${INDEPENDANT}/decision`)
      .set(en(ADMIN, 'admin'))
      .send({ decision: 'valide' });
    const demande = await ctx
      .http()
      .post('/livreurs/moi/collaborations')
      .set(en(INDEPENDANT, 'livreur'))
      .send({ restaurantId: RESTAURANT, message: 'Je connais bien Foto' });
    assert.equal(demande.status, 201, JSON.stringify(demande.body));
    const vues = await ctx
      .http()
      .get(`/restaurants/${RESTAURANT}/collaborations`)
      .set(en(PROPRIETAIRE, 'restaurateur'));
    assert.equal(vues.status, 200);
    assert.ok(!JSON.stringify(vues.body).includes('123456789'));
  });

  test('formats refusés : 400 avec les champs fautifs', async () => {
    const r = await inscrire({
      nom: 'P',
      telephone: '+237670000001',
      zones: ['!!'],
      numeroCni: '!',
      mobileMoney: { operateur: 'wave', numero: '+237690000001' },
      contactUrgence: { nom: 'M', telephone: '690' },
      photoUrl: 'ftp://x',
    });
    assert.equal(r.status, 400);
    assert.deepEqual(Object.keys(r.body.details.champs).sort(), [
      'contactUrgence.telephone',
      'mobileMoney.operateur',
      'numeroCni',
      'photoUrl',
      'zones',
    ]);
  });

  test('PATCH /livreurs/moi : modifie, fusionne le dossier, null efface', async () => {
    await inscrire().expect(201);
    const r = await ctx
      .http()
      .patch('/livreurs/moi')
      .set(en(INDEPENDANT, 'livreur'))
      .send({ zones: ['keleng'], immatriculation: null, numeroPermis: 'B-999', moyen: 'voiture' });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    assert.deepEqual(r.body.zones, ['keleng']);
    assert.equal(r.body.moyen, 'voiture');
    assert.equal(r.body.dossier.immatriculation, undefined);
    assert.equal(r.body.dossier.numeroPermis, 'B-999');
    assert.equal(r.body.dossier.numeroCni, '123456789', 'clé non envoyée : gardée');
    const inconnu = await ctx
      .http()
      .patch('/livreurs/moi')
      .set(en(CLIENT, 'client'))
      .send({ zones: [] });
    assert.equal(inconnu.body.code, 'LIVREUR_INTROUVABLE');
  });
});
