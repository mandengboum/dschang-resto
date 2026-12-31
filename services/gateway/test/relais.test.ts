import 'reflect-metadata';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { Test } from '@nestjs/testing';
import type { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { VERIFICATEUR_JETON } from '../src/auth/verificateur-jeton.js';
import { LIMITEUR, LimiteurMemoire } from '../src/limite/limiteur.js';

let amont: Server;
let app: INestApplication;

before(async () => {
  // Faux service : renvoie ce qu'il a reçu.
  amont = createServer((req, res) => {
    if (req.url?.endsWith('/lent')) {
      res.writeHead(200, { 'content-type': 'text/event-stream' });
      res.write('event: course\ndata: 1\n\n');
      setTimeout(() => res.end('event: course\ndata: 2\n\n'), 2500);
      return;
    }
    // Envoi de fichier : la réponse arrive après le délai habituel du relais.
    if (req.method === 'POST' && req.url === '/videos') {
      req.resume();
      setTimeout(() => res.writeHead(201).end('{}'), 2000);
      return;
    }
    if (req.url === '/videos/v1') {
      res.writeHead(206, { 'content-length': '3', 'content-range': req.headers.range + '/9' });
      res.end('abc');
      return;
    }
    let corps = '';
    req.on('data', (c) => (corps += c));
    req.on('end', () => {
      res.setHeader('content-type', 'application/json');
      res.end(JSON.stringify({ methode: req.method, url: req.url, enTetes: req.headers, corps }));
    });
  });
  await new Promise<void>((ok) => amont.listen(0, ok));
  const base = `http://localhost:${(amont.address() as AddressInfo).port}`;
  process.env.RELAIS_DELAI_MS = '1500';
  for (const s of [
    'COMPTES',
    'RESTAURANTS',
    'COMMANDES',
    'RESERVATIONS',
    'PAIEMENTS',
    'LIVRAISONS',
    'AVIS_RAPPORTS',
  ]) {
    process.env[`${s}_URL`] = base;
  }
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(VERIFICATEUR_JETON)
    .useValue({
      verifier: async (j: string) =>
        j === 'bon' ? { utilisateurId: 'u1', roles: ['client'] } : null,
    })
    .overrideProvider(LIMITEUR)
    .useValue(new LimiteurMemoire())
    .compile();
  app = moduleRef.createNestApplication({ bodyParser: false });
  app.setGlobalPrefix('api/v1', { exclude: ['health'] });
  await app.init();
});

after(async () => {
  await app.close();
  amont.close();
});

test('route publique relayée sans jeton, avec chemin et query', async () => {
  const res = await request(app.getHttpServer()).get('/api/v1/recherche/plats?q=ndole');
  assert.equal(res.status, 200);
  assert.equal(res.body.url, '/recherche/plats?q=ndole');
  assert.ok(res.headers['x-request-id']);
});

test('route protégée sans jeton : 401', async () => {
  const res = await request(app.getHttpServer()).post('/api/v1/commandes').send({});
  assert.equal(res.status, 401);
  assert.equal(res.body.code, 'AUTHENTIFICATION_REQUISE');
});

test('jeton invalide : 401', async () => {
  const res = await request(app.getHttpServer())
    .get('/api/v1/moi')
    .set('Authorization', 'Bearer faux');
  assert.equal(res.status, 401);
  assert.equal(res.body.code, 'JETON_INVALIDE');
});

test('jeton valide : identité transmise, en-têtes du client écrasés, corps relayé', async () => {
  const res = await request(app.getHttpServer())
    .post('/api/v1/commandes')
    .set('Authorization', 'Bearer bon')
    .set('X-Utilisateur-Id', 'pirate')
    .set('X-Roles', 'admin')
    .send({ restaurantId: 'r1' });
  assert.equal(res.status, 200);
  assert.equal(res.body.enTetes['x-utilisateur-id'], 'u1');
  assert.equal(res.body.enTetes['x-roles'], 'client');
  assert.deepEqual(JSON.parse(res.body.corps), { restaurantId: 'r1' });
});

test('client qui forge X-Roles sur une route publique : en-tête retiré', async () => {
  const res = await request(app.getHttpServer()).get('/api/v1/categories').set('X-Roles', 'admin');
  assert.equal(res.body.enTetes['x-roles'], undefined);
});

test('route inconnue : 404', async () => {
  const res = await request(app.getHttpServer()).get('/api/v1/nimporte');
  assert.equal(res.status, 404);
});

test('service injoignable : 502', async () => {
  const avant = process.env.PAIEMENTS_URL;
  process.env.PAIEMENTS_URL = 'http://127.0.0.1:1';
  const res = await request(app.getHttpServer())
    .get('/api/v1/paiements/p1')
    .set('Authorization', 'Bearer bon');
  assert.equal(res.status, 502);
  assert.equal(res.body.code, 'SERVICE_INDISPONIBLE');
  process.env.PAIEMENTS_URL = avant;
});

test('route publique avec jeton valide : identité transmise', async () => {
  const res = await request(app.getHttpServer())
    .get('/api/v1/restaurants/r1')
    .set('Authorization', 'Bearer bon');
  assert.equal(res.status, 200);
  assert.equal(res.body.enTetes['x-utilisateur-id'], 'u1');
});

test('avis et commentaires : publics, mais un jeton expiré répond 401 pour être renouvelé', async () => {
  const lire = () => request(app.getHttpServer()).get('/api/v1/restaurants/r1/commentaires');
  assert.equal((await lire()).status, 200);
  assert.equal((await lire().set('Authorization', 'Bearer faux')).status, 401);
  const connu = await lire().set('Authorization', 'Bearer bon');
  assert.equal(connu.body.enTetes['x-utilisateur-id'], 'u1');
});

test('route publique avec jeton invalide : reste publique, sans identité', async () => {
  const res = await request(app.getHttpServer())
    .get('/api/v1/restaurants/r1')
    .set('Authorization', 'Bearer faux');
  assert.equal(res.status, 200);
  assert.equal(res.body.enTetes['x-utilisateur-id'], undefined);
});

test('notification d’agrégateur : sans jeton, corps brut relayé à l’octet près', async () => {
  const brut = '{"montant": 1500,\n  "ref":"A1" }';
  const res = await request(app.getHttpServer())
    .post('/api/v1/paiements/notifications/agg')
    .set('Content-Type', 'application/json')
    .set('X-Signature', 'abc')
    .send(brut);
  assert.equal(res.status, 200);
  assert.equal(res.body.corps, brut);
  assert.equal(res.body.enTetes['x-signature'], 'abc');
});

test('envoi de vidéo : pas coupé par le délai habituel du relais', async () => {
  const res = await request(app.getHttpServer())
    .post('/api/v1/videos')
    .set('Authorization', 'Bearer bon')
    .set('Content-Type', 'video/mp4')
    .send(Buffer.alloc(200_000));
  assert.equal(res.status, 201);
});

test('lecture de vidéo par plage : Range, taille et statut 206 relayés, sans jeton', async () => {
  const res = await request(app.getHttpServer()).get('/api/v1/videos/v1').set('Range', 'bytes=0-2');
  assert.equal(res.status, 206);
  assert.equal(res.headers['content-range'], 'bytes=0-2/9');
  assert.equal(res.headers['content-length'], '3');
});

test('déconnexion publique', async () => {
  const res = await request(app.getHttpServer()).post('/api/v1/auth/deconnexion').send({});
  assert.equal(res.status, 200);
});

test('réponse en flux relayée au-delà du délai d’en-têtes', async () => {
  const res = await request(app.getHttpServer())
    .get('/api/v1/livreurs/lent')
    .set('Authorization', 'Bearer bon');
  assert.equal(res.status, 200);
  assert.match(res.text, /data: 1[\s\S]*data: 2/);
});

test('limite de débit sur /auth/otp/demande : 429 au-delà de 5 par IP', async () => {
  const statuts: number[] = [];
  for (let i = 0; i < 6; i++) {
    const r = await request(app.getHttpServer()).post('/api/v1/auth/otp/demande').send({});
    statuts.push(r.status);
    if (r.status === 429) {
      assert.equal(r.body.code, 'TROP_DE_DEMANDES');
      assert.ok(r.headers['retry-after']);
    }
  }
  assert.deepEqual(statuts, [200, 200, 200, 200, 200, 429]);
});
