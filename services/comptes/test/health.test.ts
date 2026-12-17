import { test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { monterEnMemoire } from './montage.js';

test('GET /health répond ok', async () => {
  const { app } = await monterEnMemoire();
  const res = await request(app.getHttpServer()).get('/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.service, 'comptes');
  await app.close();
});
