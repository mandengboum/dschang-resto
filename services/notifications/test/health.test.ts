import { test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { demarrer } from './outils.js';

test('GET /health répond ok', async () => {
  const ctx = await demarrer();
  const res = await request(ctx.app.getHttpServer()).get('/health');
  assert.equal(res.status, 200);
  assert.deepEqual(res.body, { status: 'ok', service: 'notifications' });
  await ctx.fermer();
});
