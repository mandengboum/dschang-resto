import { test } from 'node:test';
import assert from 'node:assert/strict';
import { demarrer } from './outils.js';

test('GET /health répond ok', async () => {
  const ctx = await demarrer();
  const res = await ctx.http().get('/health');
  assert.equal(res.status, 200);
  assert.deepEqual(res.body, { status: 'ok', service: 'livraisons' });
  await ctx.fermer();
});
