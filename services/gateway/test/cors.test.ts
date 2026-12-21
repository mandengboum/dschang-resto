import 'reflect-metadata';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { optionsCors } from '../src/cors.js';
import { estPublique } from '../src/relais/routes.js';

test('CORS : toute origine par défaut, liste restreinte avec CORS_ORIGINES', () => {
  assert.equal(optionsCors({}).origin, true);
  assert.equal(optionsCors({ CORS_ORIGINES: '*' }).origin, true);
  assert.deepEqual(
    optionsCors({ CORS_ORIGINES: 'https://a.example/, http://localhost:8080' }).origin,
    ['https://a.example', 'http://localhost:8080'],
  );
});

test("CORS : la prévérification de l'app web reçoit les en-têtes autorisés", async () => {
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] }).compile();
  const app = moduleRef.createNestApplication({ bodyParser: false });
  app.enableCors(optionsCors({ CORS_ORIGINES: 'http://localhost:8080' }));
  await app.init();
  try {
    const res = await request(app.getHttpServer())
      .options('/health')
      .set('Origin', 'http://localhost:8080')
      .set('Access-Control-Request-Method', 'POST')
      .set('Access-Control-Request-Headers', 'authorization,idempotency-key');
    assert.equal(res.status, 204);
    assert.equal(res.headers['access-control-allow-origin'], 'http://localhost:8080');
    assert.match(String(res.headers['access-control-allow-headers']), /Idempotency-Key/);
    // Flux temps réel (SSE) : l'app envoie Cache-Control et Last-Event-ID.
    assert.match(String(res.headers['access-control-allow-headers']), /Cache-Control/);
    const autre = await request(app.getHttpServer())
      .get('/health')
      .set('Origin', 'https://pirate.example');
    assert.equal(autre.headers['access-control-allow-origin'], undefined);
  } finally {
    await app.close();
  }
});

test('rappel CamPay en GET : route publique', () => {
  assert.equal(estPublique('GET', '/paiements/notifications/campay'), true);
  assert.equal(estPublique('GET', '/paiements/abc'), false);
});
