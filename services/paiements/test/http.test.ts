import 'reflect-metadata';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Test } from '@nestjs/testing';
import type { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { signer } from '../src/domaine/signature.js';
import { Simulateur } from '../src/fournisseurs/simulateur.js';
import { PaiementsService } from '../src/paiements.service.js';
import { attendre, CommandesFaux, DepotMemoire, IdempotenceMemoire } from './doubles.js';

const SECRET = 'secret-http';
const CLIENT = randomUUID();

async function monter(t: { after: (f: () => unknown) => void }, delaiMs = 30) {
  const depot = new DepotMemoire();
  const commandes = new CommandesFaux();
  let app: INestApplication | undefined;
  // Le simulateur rappelle réellement la route HTTP de notification de l'application.
  const simulateur = new Simulateur({
    secret: SECRET,
    urlNotification: '/paiements/notifications/simulateur',
    delaiMs,
    envoyer: async (url, corps, enTetes) =>
      (await request(app!.getHttpServer()).post(url).set(enTetes).send(corps)).status,
  });
  const service = new PaiementsService(
    depot,
    commandes,
    new Map([[simulateur.nom, simulateur]]),
    'simulateur',
  );
  const moduleRef = await Test.createTestingModule({
    imports: [AppModule.avec({ service, idempotence: new IdempotenceMemoire() })],
  }).compile();
  app = moduleRef.createNestApplication({ rawBody: true });
  await app.init();
  t.after(async () => {
    simulateur.arreter();
    await app!.close();
  });
  const commande = (modePaiement: 'mobile_money' | 'especes' = 'mobile_money') => {
    const id = randomUUID();
    commandes.commandes.set(id, {
      clientId: CLIENT,
      reponse: { total: 6000, modePaiement, statut: 'recue' },
    });
    return id;
  };
  const http = () => request(app!.getHttpServer());
  // Attend la notification du simulateur (sans délai fixe : les runners de CI peuvent être lents).
  const attendreFinal = async (id: string) => {
    for (let i = 0; i < 100; i++) {
      const lu = await http().get(`/paiements/${id}`).set(commeClient);
      if (lu.body.statut !== 'en_attente') return lu;
      await attendre(50);
    }
    throw new Error(`paiement ${id} toujours en attente`);
  };
  return { http, depot, commande, attendreFinal };
}

const commeClient = { 'x-utilisateur-id': CLIENT, 'x-roles': 'client' };

test('GET /health répond ok', async (t) => {
  const { http } = await monter(t);
  const res = await http().get('/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.service, 'paiements');
});

test('parcours de la démo : POST 202, notification signée du simulateur, statut reussi', async (t) => {
  const { http, commande, depot, attendreFinal } = await monter(t);
  const commandeId = commande();
  const res = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', randomUUID())
    .send({ commandeId, operateur: 'orange', telephone: '+237655443322', montant: 1 });
  assert.equal(res.status, 202);
  assert.equal(res.body.statut, 'en_attente');
  assert.equal(res.body.montant, 6000, 'montant lu chez Commandes, pas dans le corps');
  assert.equal(res.body.telephoneMasque, '6****3322');
  assert.ok(res.body.creeLe);

  const lu = await attendreFinal(res.body.id);
  assert.equal(lu.status, 200);
  assert.equal(lu.body.statut, 'reussi');
  assert.deepEqual(depot.sujets(), ['paiements.paiement.initie', 'paiements.paiement.reussi']);
});

test('numéro finissant par 0 : le paiement échoue', async (t) => {
  const { http, commande, attendreFinal } = await monter(t);
  const res = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', randomUUID())
    .send({ commandeId: commande(), operateur: 'mtn', telephone: '+237690000000' });
  const lu = await attendreFinal(res.body.id);
  assert.equal(lu.body.statut, 'echoue');
  assert.equal(lu.body.raison, 'REFUS_OPERATEUR');
});

test('Idempotency-Key : même clé → même réponse rejouée ; autre corps → 409 ; absente → 400', async (t) => {
  const { http, commande, depot } = await monter(t, 60_000);
  const cle = randomUUID();
  const corps = { commandeId: commande(), operateur: 'mtn', telephone: '+237690120123' };
  const a = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', cle)
    .send(corps);
  const b = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', cle)
    .send(corps);
  assert.equal(a.status, 202);
  assert.equal(b.status, 202);
  assert.deepEqual(b.body, a.body);
  assert.equal(depot.paiements.size, 1, 'un seul paiement créé');

  const c = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', cle)
    .send({ ...corps, operateur: 'orange' });
  assert.equal(c.status, 409);
  assert.equal(c.body.code, 'IDEMPOTENCE_CONFLIT');

  const d = await http().post('/paiements').set(commeClient).send(corps);
  assert.equal(d.status, 400);
  assert.equal(d.body.code, 'IDEMPOTENCY_KEY_REQUISE');

  const e = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', randomUUID())
    .send(corps);
  assert.equal(e.status, 409);
  assert.equal(e.body.code, 'PAIEMENT_EN_COURS');
});

test('erreurs : identité, rôle, validation, espèces, message en anglais', async (t) => {
  const { http, commande } = await monter(t);
  const corps = { commandeId: commande('especes'), operateur: 'mtn', telephone: '+237690120123' };
  const sansId = await http().post('/paiements').set('Idempotency-Key', randomUUID()).send(corps);
  assert.equal(sansId.status, 401);
  assert.equal(sansId.body.code, 'NON_AUTHENTIFIE');

  const resto = await http()
    .post('/paiements')
    .set({ 'x-utilisateur-id': CLIENT, 'x-roles': 'restaurateur' })
    .set('Idempotency-Key', randomUUID())
    .send(corps);
  assert.equal(resto.status, 403);
  assert.equal(resto.body.code, 'ROLE_REQUIS');

  const invalide = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', randomUUID())
    .send({ commandeId: 'x', operateur: 'wave', telephone: '690120123' });
  assert.equal(invalide.status, 400);
  assert.deepEqual(invalide.body.details, { champs: ['commandeId', 'operateur', 'telephone'] });

  const especes = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Accept-Language', 'en')
    .set('Idempotency-Key', randomUUID())
    .send(corps);
  assert.equal(especes.status, 409);
  assert.equal(especes.body.code, 'MODE_PAIEMENT_ESPECES');
  assert.equal(especes.body.message, 'This order is paid in cash.');
});

test('GET /paiements/{id} : 404 pour un autre client', async (t) => {
  const { http, commande } = await monter(t);
  const res = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', randomUUID())
    .send({ commandeId: commande(), operateur: 'mtn', telephone: '+237690120123' });
  const autre = await http()
    .get(`/paiements/${res.body.id}`)
    .set({ 'x-utilisateur-id': randomUUID(), 'x-roles': 'client' });
  assert.equal(autre.status, 404);
  assert.equal(autre.body.code, 'PAIEMENT_INTROUVABLE');
  const admin = await http()
    .get(`/paiements/${res.body.id}`)
    .set({ 'x-utilisateur-id': randomUUID(), 'x-roles': 'admin' });
  assert.equal(admin.status, 200);
});

test('notification : 401 si la signature est fausse, 200 et sans effet si rejouée', async (t) => {
  const { http, commande, depot } = await monter(t, 60_000);
  const res = await http()
    .post('/paiements')
    .set(commeClient)
    .set('Idempotency-Key', randomUUID())
    .send({ commandeId: commande(), operateur: 'mtn', telephone: '+237690120123' });
  const corps = JSON.stringify({
    reference: res.body.referenceAgregateur,
    referenceMarchand: res.body.id,
    statut: 'reussi',
    montant: 6000,
  });
  const faux = await http()
    .post('/paiements/notifications/simulateur')
    .set('content-type', 'application/json')
    .set('x-signature', signer(corps, 'mauvais-secret'))
    .send(corps);
  assert.equal(faux.status, 401);
  assert.equal(faux.body.code, 'SIGNATURE_INVALIDE');

  for (let i = 0; i < 2; i++) {
    const ok = await http()
      .post('/paiements/notifications/simulateur')
      .set('content-type', 'application/json')
      .set('x-signature', signer(corps, SECRET))
      .send(corps);
    assert.equal(ok.status, 200);
  }
  assert.deepEqual(depot.sujets(), ['paiements.paiement.initie', 'paiements.paiement.reussi']);
});
