import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer, type Server, type Socket } from 'node:net';
import type { AddressInfo } from 'node:net';
import request from 'supertest';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { Redis } from 'ioredis';
import { AppModule } from '../src/app.module.js';
import { SECRET_CODES } from '../src/domaine/codes-sms.service.js';
import { CLE_PRIVEE_JWT } from '../src/domaine/jetons.service.js';
import { COUT_BCRYPT } from '../src/domaine/comptes.service.js';
import { DEPOT_JETONS, DEPOT_UTILISATEURS, ENVOYEUR_SMS } from '../src/domaine/modele.js';
import { CLIENT_REDIS, creerClientRedis } from '../src/infra/codes.redis.js';
import { PUBLIEUR_OUTBOX } from '../src/infra/outbox.nats.js';
import { REPONDEUR_NATS } from '../src/nats/repondeur.nats.js';
import { POOL_PG } from '../src/infra/pg.js';
import { DepotJetonsMemoire, DepotUtilisateursMemoire, EnvoyeurSmsMemoire } from './fakes.js';
import { CLES } from './montage.js';

// Redis arrêté ou bloqué : /auth/otp/* répond 503 SERVICE_INDISPONIBLE en moins de 2 s.
// Vrai client ioredis (creerClientRedis) et vrai StockageCodesRedis, sans Redis disponible.

async function monter(urlRedis: string) {
  const redis = creerClientRedis(urlRedis);
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(POOL_PG)
    .useValue({ end: async () => undefined })
    .overrideProvider(CLIENT_REDIS)
    .useValue(redis)
    .overrideProvider(PUBLIEUR_OUTBOX)
    .useValue({})
    .overrideProvider(REPONDEUR_NATS)
    .useValue({})
    .overrideProvider(ENVOYEUR_SMS)
    .useValue(new EnvoyeurSmsMemoire())
    .overrideProvider(DEPOT_UTILISATEURS)
    .useValue(new DepotUtilisateursMemoire())
    .overrideProvider(DEPOT_JETONS)
    .useValue(new DepotJetonsMemoire())
    .overrideProvider(CLE_PRIVEE_JWT)
    .useValue(CLES.privateKey)
    .overrideProvider(SECRET_CODES)
    .useValue('secret')
    .overrideProvider(COUT_BCRYPT)
    .useValue(4)
    .compile();
  const app: INestApplication = moduleRef.createNestApplication({ logger: false });
  await app.init();
  return { app, redis: redis as Redis };
}

async function verifier503(app: INestApplication) {
  for (const [chemin, corps] of [
    ['/auth/otp/demande', { telephone: '+237690000001' }],
    ['/auth/otp/verification', { telephone: '+237690000001', code: '123456', nom: 'A' }],
  ] as const) {
    const debut = Date.now();
    const r = await request(app.getHttpServer()).post(chemin).send(corps);
    const duree = Date.now() - debut;
    assert.equal(r.status, 503, `${chemin} : ${JSON.stringify(r.body)}`);
    assert.equal(r.body.code, 'SERVICE_INDISPONIBLE');
    assert.ok(duree < 2000, `${chemin} a répondu en ${duree} ms`);
  }
}

describe('Redis indisponible', { timeout: 15_000 }, () => {
  test('Redis arrêté (connexion refusée)', async () => {
    // Port réservé puis libéré : personne n'y écoute.
    const s = createServer();
    await new Promise<void>((ok) => s.listen(0, '127.0.0.1', ok));
    const port = (s.address() as AddressInfo).port;
    await new Promise<void>((ok) => s.close(() => ok()));
    const { app } = await monter(`redis://127.0.0.1:${port}`);
    try {
      await verifier503(app);
    } finally {
      await app.close();
    }
  });

  describe('Redis bloqué (connexion acceptée, aucune réponse)', () => {
    let muet: Server;
    const sockets: Socket[] = [];
    before(async () => {
      muet = createServer((sock) => sockets.push(sock));
      await new Promise<void>((ok) => muet.listen(0, '127.0.0.1', ok));
    });
    after(() => {
      sockets.forEach((s) => s.destroy());
      muet.close();
    });

    test('délai par commande', async () => {
      const port = (muet.address() as AddressInfo).port;
      const { app } = await monter(`redis://127.0.0.1:${port}`);
      try {
        await verifier503(app);
      } finally {
        await app.close();
      }
    });
  });
});
