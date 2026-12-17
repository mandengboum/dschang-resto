import { test } from 'node:test';
import assert from 'node:assert/strict';
import { MagasinIdempotenceRedis } from '../src/idempotence/magasin-redis.js';

test('Redis jamais joignable : l’arrêt du module ne bloque pas', async () => {
  process.env.REDIS_URL = 'redis://127.0.0.1:1'; // port fermé
  const magasin = new MagasinIdempotenceRedis();
  const prise = magasin.prendre('cle', 'empreinte').catch(() => 'echec');
  await new Promise((r) => setTimeout(r, 300)); // le client tente déjà de se reconnecter
  const debut = Date.now();
  await magasin.onModuleDestroy();
  assert.ok(Date.now() - debut < 500, 'arrêt immédiat');
  delete process.env.REDIS_URL;
  void prise;
});
