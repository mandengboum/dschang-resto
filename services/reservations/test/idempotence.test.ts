import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { ErreurMetier } from '../src/http/erreurs.js';
import { Idempotence } from '../src/idempotence/idempotence.js';
import { MagasinIdempotenceMemoire, type MagasinIdempotence } from '../src/idempotence/magasin.js';

process.env.IDEMPOTENCE_DELAI_MS = '50';
const jamais = () => new Promise<never>(() => undefined);

test('Redis muet : 503 SERVICE_INDISPONIBLE dans le délai, sans exécuter la création', async () => {
  const debut = Date.now();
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
  assert.ok(Date.now() - debut < 1000, 'le délai de 50 ms des tests est bien appliqué');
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
