import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { ErreurMetier } from '../src/http/erreurs.js';
import { Idempotence } from '../src/idempotence/idempotence.js';
import { MagasinIdempotenceMemoire, type MagasinIdempotence } from '../src/idempotence/magasin.js';

// Délai Redis par défaut (1,5 s) : la constante est lue au chargement du module.
const jamais = () => new Promise<never>(() => undefined);

test('Redis muet : 503 SERVICE_INDISPONIBLE sans exécuter la création', async () => {
  const muet: MagasinIdempotence = { prendre: jamais, conserver: jamais, liberer: jamais };
  let execute = false;
  await assert.rejects(
    new Idempotence(muet).executer('u', randomUUID(), {}, async () => {
      execute = true;
      return { statut: 201, corps: {} };
    }),
    (e) => e instanceof ErreurMetier && e.code === 'SERVICE_INDISPONIBLE',
  );
  assert.equal(execute, false);
});

test('Redis tombe après la création : la réponse est quand même renvoyée', async () => {
  const memoire = new MagasinIdempotenceMemoire();
  const fragile: MagasinIdempotence = {
    prendre: (c, e) => memoire.prendre(c, e),
    conserver: async () => {
      throw new Error('Redis perdu');
    },
    liberer: (c) => memoire.liberer(c),
  };
  const r = await new Idempotence(fragile).executer('u', randomUUID(), {}, async () => ({
    statut: 201,
    corps: { id: 'x' },
  }));
  assert.deepEqual(r, { statut: 201, corps: { id: 'x' } });
});

test('vrai client Redis injoignable : 503 en 2 s au plus, sans file hors ligne', async () => {
  const ancien = process.env.REDIS_URL;
  process.env.REDIS_URL = 'redis://127.0.0.1:6399'; // aucun Redis sur ce port
  const { MagasinIdempotenceRedis } = await import('../src/idempotence/magasin-redis.js');
  const magasin = new MagasinIdempotenceRedis();
  const debut = Date.now();
  try {
    await assert.rejects(
      new Idempotence(magasin).executer('u', randomUUID(), {}, async () => ({
        statut: 201,
        corps: {},
      })),
      (e) => e instanceof ErreurMetier && e.code === 'SERVICE_INDISPONIBLE',
    );
    assert.ok(Date.now() - debut < 2000, `réponse en ${Date.now() - debut} ms`);
  } finally {
    process.env.REDIS_URL = ancien;
    await magasin.onModuleDestroy();
  }
});
