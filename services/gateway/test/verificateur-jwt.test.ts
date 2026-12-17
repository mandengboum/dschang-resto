import { test } from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, sign, type KeyObject } from 'node:crypto';
import {
  AUDIENCE,
  clePubliqueDepuisPem,
  EMETTEUR,
  VerificateurJwt,
} from '../src/auth/verificateur-jwt.js';

const { privateKey, publicKey } = generateKeyPairSync('ed25519');
const MAINTENANT = 1_800_000_000;

function jwt(claims: Record<string, unknown>, cle: KeyObject = privateKey, alg = 'EdDSA') {
  const b64 = (o: unknown) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const corps = `${b64({ alg, typ: 'JWT' })}.${b64(claims)}`;
  return `${corps}.${sign(null, Buffer.from(corps), cle).toString('base64url')}`;
}

const valides = {
  sub: '7c1d0c5e-0000-4000-8000-000000000001',
  roles: ['restaurateur'],
  iss: EMETTEUR,
  aud: AUDIENCE,
  iat: MAINTENANT,
  exp: MAINTENANT + 900,
};
const v = new VerificateurJwt(publicKey, () => MAINTENANT + 60);

test('jeton valide : identité (sub, roles)', async () => {
  assert.deepEqual(await v.verifier(jwt(valides)), {
    utilisateurId: valides.sub,
    roles: ['restaurateur'],
  });
});

test('jeton expiré : null', async () => {
  const tard = new VerificateurJwt(publicKey, () => MAINTENANT + 900);
  assert.equal(await tard.verifier(jwt(valides)), null);
});

test('signé par une autre clé, ou modifié : null', async () => {
  const autre = generateKeyPairSync('ed25519').privateKey;
  assert.equal(await v.verifier(jwt(valides, autre)), null);
  const [e, , s] = jwt(valides).split('.');
  const falsifie = Buffer.from(JSON.stringify({ ...valides, roles: ['admin'] })).toString(
    'base64url',
  );
  assert.equal(await v.verifier(`${e}.${falsifie}.${s}`), null);
});

test('émetteur, audience, alg ou rôle inattendus : null', async () => {
  assert.equal(await v.verifier(jwt({ ...valides, iss: 'autre' })), null);
  assert.equal(await v.verifier(jwt({ ...valides, aud: 'autre' })), null);
  assert.equal(await v.verifier(jwt(valides, privateKey, 'none')), null);
  assert.equal(await v.verifier(jwt({ ...valides, roles: ['root'] })), null);
  assert.equal(await v.verifier('pas.un.jwt'), null);
  assert.equal(await v.verifier('abc'), null);
});

test('clé PEM sur une ligne (\\n littéraux, format .env) acceptée ; clé non Ed25519 refusée', () => {
  const pem = publicKey
    .export({ type: 'spki', format: 'pem' })
    .toString()
    .trim()
    .replace(/\n/g, '\\n');
  assert.equal(clePubliqueDepuisPem(pem).asymmetricKeyType, 'ed25519');
  const rsa = generateKeyPairSync('rsa', { modulusLength: 1024 }).publicKey;
  assert.throws(() => clePubliqueDepuisPem(rsa.export({ type: 'spki', format: 'pem' }).toString()));
});
