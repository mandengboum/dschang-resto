import { test } from 'node:test';
import assert from 'node:assert/strict';
import { signatureValide, signer } from '../src/domaine/signature.js';

const SECRET = 'secret-de-test';
const corps = '{"reference":"SIM-1","referenceMarchand":"p1","statut":"reussi","montant":2500}';

test('une signature produite par signer() est acceptée', () => {
  const s = signer(corps, SECRET);
  assert.match(s, /^sha256=[0-9a-f]{64}$/);
  assert.equal(signatureValide(corps, s, SECRET), true);
  assert.equal(signatureValide(Buffer.from(corps), s, SECRET), true);
});

test('un corps modifié, même d’un caractère, est refusé', () => {
  const s = signer(corps, SECRET);
  assert.equal(signatureValide(corps.replace('2500', '2501'), s, SECRET), false);
  assert.equal(signatureValide(corps + ' ', s, SECRET), false);
});

test('un autre secret est refusé', () => {
  assert.equal(signatureValide(corps, signer(corps, 'autre'), SECRET), false);
});

test('en-tête absent, mal formé, tronqué ou multiple : refusé sans exception', () => {
  const s = signer(corps, SECRET);
  for (const enTete of [
    undefined,
    '',
    'sha256=',
    s.slice(7),
    'sha1=' + s.slice(7),
    s.slice(0, -2),
    s + '00',
    'sha256=' + 'z'.repeat(64),
    [s, s],
  ]) {
    assert.equal(signatureValide(corps, enTete, SECRET), false, String(enTete));
  }
});

test('un secret vide n’accepte rien', () => {
  assert.equal(signatureValide(corps, signer(corps, ''), ''), false);
});
