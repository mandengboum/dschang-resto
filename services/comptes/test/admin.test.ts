import { after, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { VERSION_CONDITIONS } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { monterEnMemoire } from './montage.js';

type Monte = Awaited<ReturnType<typeof monterEnMemoire>>;
let m: Monte;
const http = () => request(m.app.getHttpServer());
const ADMIN = randomUUID();
const commeAdmin = { 'x-utilisateur-id': ADMIN, 'x-roles': 'admin' };

beforeEach(async () => {
  await m?.app.close();
  m = await monterEnMemoire();
});
after(async () => m?.app.close());

async function inscrire(email: string, nom: string, role = 'client') {
  const r = await http()
    .post('/auth/inscription')
    .send({ email, motDePasse: 'motdepasse-1', nom, conditionsVersion: VERSION_CONDITIONS, role });
  assert.equal(r.status, 201, JSON.stringify(r.body));
  return r.body as { utilisateur: { id: string }; jetonRafraichissement: string };
}

describe('admin : comptes', () => {
  test("liste paginée, plus récents d'abord, filtres rôle, statut et recherche", async () => {
    await inscrire('awa@exemple.cm', 'Awa Tchoumi');
    const b = await inscrire('mama@exemple.cm', 'Mama Ngo', 'restaurateur');
    await inscrire('paul@exemple.cm', 'Paul Kamga');

    const tout = await http().get('/admin/utilisateurs').set(commeAdmin);
    assert.equal(tout.status, 200, JSON.stringify(tout.body));
    assert.equal(tout.body.total, 3);
    assert.deepEqual(
      tout.body.elements.map((u: { nom: string }) => u.nom),
      ['Paul Kamga', 'Mama Ngo', 'Awa Tchoumi'],
    );
    const u0 = tout.body.elements[0];
    assert.equal(u0.statut, 'actif');
    assert.ok(u0.creeLe);
    assert.equal(u0.hashMotDePasse, undefined, 'jamais le hash');

    const resto = await http().get('/admin/utilisateurs?role=restaurateur').set(commeAdmin);
    assert.deepEqual(
      resto.body.elements.map((u: { id: string }) => u.id),
      [b.utilisateur.id],
    );
    const q = await http().get('/admin/utilisateurs?q=KAMGA').set(commeAdmin);
    assert.equal(q.body.total, 1);
    const page = await http().get('/admin/utilisateurs?taillePage=2&page=2').set(commeAdmin);
    assert.equal(page.body.elements.length, 1);
    assert.equal(page.body.total, 3);
    assert.equal((await http().get('/admin/utilisateurs?role=chef').set(commeAdmin)).status, 400);
    assert.equal(
      (await http().get('/admin/utilisateurs?taillePage=500').set(commeAdmin)).status,
      400,
    );
  });

  test("réservé à l'admin", async () => {
    const r = await http()
      .get('/admin/utilisateurs')
      .set({ 'x-utilisateur-id': randomUUID(), 'x-roles': 'client,restaurateur' });
    assert.equal(r.status, 403);
    assert.equal(r.body.code, 'ROLE_REQUIS');
    assert.equal((await http().get('/admin/utilisateurs')).status, 401);
  });

  test('suspension : motif requis, connexion et renouvellement refusés ; réactivation', async () => {
    const a = await inscrire('awa@exemple.cm', 'Awa');
    const id = a.utilisateur.id;
    const statut = (corps: object) =>
      http().post(`/admin/utilisateurs/${id}/statut`).set(commeAdmin).send(corps);

    const sansMotif = await statut({ statut: 'suspendu' });
    assert.equal(sansMotif.status, 400);
    assert.equal(sansMotif.body.code, 'MOTIF_REQUIS');

    const s = await statut({ statut: 'suspendu', motif: 'Fraude signalée' });
    assert.equal(s.status, 200, JSON.stringify(s.body));
    assert.equal(s.body.statut, 'suspendu');
    assert.equal(s.body.id, id);

    const connexion = await http()
      .post('/auth/connexion')
      .send({ email: 'awa@exemple.cm', motDePasse: 'motdepasse-1' });
    assert.equal(connexion.status, 403);
    assert.equal(connexion.body.code, 'COMPTE_SUSPENDU');
    // Un mauvais mot de passe ne révèle pas la suspension.
    const faux = await http()
      .post('/auth/connexion')
      .send({ email: 'awa@exemple.cm', motDePasse: 'mauvais-mdp' });
    assert.equal(faux.body.code, 'IDENTIFIANTS_INVALIDES');

    const rafraichir = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: a.jetonRafraichissement });
    assert.equal(rafraichir.status, 401, 'jetons révoqués à la suspension');

    assert.equal((await statut({ statut: 'actif' })).body.statut, 'actif');
    const ok = await http()
      .post('/auth/connexion')
      .send({ email: 'awa@exemple.cm', motDePasse: 'motdepasse-1' });
    assert.equal(ok.status, 200);
  });

  test("connexion par SMS d'un compte suspendu refusée", async () => {
    await http().post('/auth/otp/demande').send({ telephone: '+237690000009' });
    const cree = await http().post('/auth/otp/verification').send({
      telephone: '+237690000009',
      code: m.sms.dernierCode(),
      nom: 'Joël',
      conditionsVersion: VERSION_CONDITIONS,
    });
    await http()
      .post(`/admin/utilisateurs/${cree.body.utilisateur.id}/statut`)
      .set(commeAdmin)
      .send({ statut: 'suspendu', motif: 'test' });
    m.horloge.avancer(60);
    await http().post('/auth/otp/demande').send({ telephone: '+237690000009' });
    const r = await http()
      .post('/auth/otp/verification')
      .send({ telephone: '+237690000009', code: m.sms.dernierCode() });
    assert.equal(r.status, 403);
    assert.equal(r.body.code, 'COMPTE_SUSPENDU');
  });

  test("compte inconnu : 404 ; statut invalide : 400 ; pas d'auto-suspension", async () => {
    const inconnu = await http()
      .post(`/admin/utilisateurs/${randomUUID()}/statut`)
      .set(commeAdmin)
      .send({ statut: 'actif' });
    assert.equal(inconnu.status, 404);
    assert.equal(inconnu.body.code, 'UTILISATEUR_INTROUVABLE');
    const a = await inscrire('awa@exemple.cm', 'Awa');
    const r = await http()
      .post(`/admin/utilisateurs/${a.utilisateur.id}/statut`)
      .set(commeAdmin)
      .send({ statut: 'banni' });
    assert.equal(r.status, 400);
    const moi = await http()
      .post(`/admin/utilisateurs/${ADMIN}/statut`)
      .set(commeAdmin)
      .send({ statut: 'suspendu', motif: 'x' });
    assert.equal(moi.status, 400);
  });
});

describe('admin : rôles', () => {
  test('remplace les rôles, publie roles_modifies, visible au rafraîchissement', async () => {
    const a = await inscrire('awa@exemple.cm', 'Awa');
    const id = a.utilisateur.id;
    const roles = (corps: object, qui = commeAdmin) =>
      http().post(`/admin/utilisateurs/${id}/roles`).set(qui).send(corps);

    const r = await roles({ roles: ['livreur', 'client', 'livreur'] });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    assert.deepEqual(r.body.roles, ['client', 'livreur']);
    assert.equal(r.body.statut, 'actif');
    const evt = m.utilisateurs.outbox.at(-1)!;
    assert.equal(evt.sujet, 'comptes.utilisateur.roles_modifies');
    assert.deepEqual((evt.donnees as { roles: string[] }).roles, ['client', 'livreur']);

    const avant = m.utilisateurs.outbox.length;
    await roles({ roles: ['client', 'livreur'] });
    assert.equal(m.utilisateurs.outbox.length, avant, 'inchangé : rien publié');

    const s = await http()
      .post('/auth/rafraichir')
      .send({ jetonRafraichissement: a.jetonRafraichissement });
    assert.equal(s.status, 200, JSON.stringify(s.body));
    assert.deepEqual(s.body.utilisateur.roles, ['client', 'livreur']);

    assert.equal((await roles({ roles: [] })).status, 400);
    assert.equal((await roles({ roles: ['chef'] })).status, 400);
    assert.equal((await roles({})).status, 400);
    const client = await roles(
      { roles: ['admin'] },
      { 'x-utilisateur-id': randomUUID(), 'x-roles': 'client' },
    );
    assert.equal(client.status, 403);
  });

  test('compte inconnu : 404 ; un admin ne se retire pas son rôle admin', async () => {
    const inconnu = await http()
      .post(`/admin/utilisateurs/${randomUUID()}/roles`)
      .set(commeAdmin)
      .send({ roles: ['client'] });
    assert.equal(inconnu.status, 404);
    const moi = await http()
      .post(`/admin/utilisateurs/${ADMIN}/roles`)
      .set(commeAdmin)
      .send({ roles: ['client'] });
    assert.equal(moi.status, 400);
  });
});

describe('moi : devenir restaurateur', () => {
  test('ajoute le rôle et renvoie une session qui le porte ; livreur et admin refusés', async () => {
    const a = await inscrire('awa@exemple.cm', 'Awa');
    const qui = { 'x-utilisateur-id': a.utilisateur.id };
    const r = await http().post('/moi/roles').set(qui).send({ role: 'restaurateur' });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    assert.deepEqual(r.body.utilisateur.roles, ['client', 'restaurateur']);
    assert.ok(r.body.jetonAcces);
    const encore = await http().post('/moi/roles').set(qui).send({ role: 'restaurateur' });
    assert.deepEqual(encore.body.utilisateur.roles, ['client', 'restaurateur'], 'idempotent');
    for (const role of ['admin', 'livreur', undefined])
      assert.equal((await http().post('/moi/roles').set(qui).send({ role })).status, 400);
    assert.equal((await http().post('/moi/roles').send({ role: 'client' })).status, 401);
  });
});
