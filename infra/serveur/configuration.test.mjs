import assert from 'node:assert/strict';
import { createPrivateKey, createPublicKey, generateKeyPairSync, sign, verify } from 'node:crypto';
import test from 'node:test';
import { expliquerMongo, verifierConfiguration } from './configuration.mjs';

const { privateKey, publicKey } = generateKeyPairSync('ed25519');
const pem = privateKey.export({ type: 'pkcs8', format: 'pem' }).toString().trim();
const ligne = pem.replace(/\n/g, '\\n');
const base = {
  MONGODB_URL: 'mongodb+srv://u:p@c.mongodb.net/',
  JWT_CLE_PRIVEE: ligne,
  CODES_SMS_SECRET: 'a',
  PAIEMENTS_SIMULATEUR_SECRET: 'b',
  LIVRAISONS_CLE_CODE: 'c=',
};

test('la clé privée est retrouvée malgré les erreurs de copie', () => {
  const copies = {
    normale: ligne,
    'plusieurs lignes': pem,
    guillemets: `"${ligne}"`,
    'guillemet au début': `"${ligne}`,
    'espaces au lieu des retours': pem.replace(/\n/g, ' '),
    'nom devant': `JWT_CLE_PRIVEE="${ligne}"`,
    'sans en-tête': pem.split('\n')[1],
  };
  for (const [cas, valeur] of Object.entries(copies)) {
    const { env, problemes } = verifierConfiguration({ ...base, JWT_CLE_PRIVEE: valeur });
    assert.deepEqual(problemes, [], cas);
    const signature = sign(null, Buffer.from('x'), createPrivateKey(env.JWT_CLE_PRIVEE));
    assert.ok(
      verify(null, Buffer.from('x'), createPublicKey(env.JWT_CLE_PUBLIQUE), signature),
      cas,
    );
    assert.ok(verify(null, Buffer.from('x'), publicKey, signature), cas);
  }
});

test('tous les problèmes sont donnés ensemble, sans les valeurs', () => {
  const { problemes, avis } = verifierConfiguration({
    MONGODB_URL: 'mongodb+srv://u:<motdepasse>@c.mongodb.net/',
    JWT_CLE_PRIVEE: '6ade53a2deadbeef',
    CORS_ORIGINES: '0440897d',
    SEED_DEMO: 'true',
  });
  assert.equal(problemes.length, 5);
  assert.equal(avis.length, 2);
  assert.doesNotMatch([...problemes, ...avis].join(), /motdepasse|6ade53a2|0440897d/);
});

test('le secret du simulateur est inutile avec un vrai agrégateur', () => {
  const env = { ...base, PAIEMENTS_FOURNISSEUR: 'campay', PAIEMENTS_SIMULATEUR_SECRET: '' };
  assert.deepEqual(verifierConfiguration(env).problemes, []);
});

test('les erreurs MongoDB sont expliquées sans donner le message brut', () => {
  assert.match(expliquerMongo(new Error('bad auth : authentication failed')), /mot de passe/);
  assert.match(expliquerMongo(new Error('querySrv ENOTFOUND x')), /adresse/);
  const e = Object.assign(new Error('secret'), { name: 'MongoServerSelectionError' });
  assert.match(expliquerMongo(e), /Network Access/);
  assert.doesNotMatch(expliquerMongo(new Error('secret')), /secret/);
});
