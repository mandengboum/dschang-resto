import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import {
  chiffrerCode,
  cleDepuisEnv,
  codeCorrect,
  dechiffrerCode,
  genererCode,
} from '../src/domaine/code-remise.js';
import {
  coursePermise,
  decisionLivreurPermise,
  statutsPermisPour,
} from '../src/domaine/statuts.js';
import { bornesPeriodeLocale, joursInclus } from '../src/domaine/temps.js';

test('code de remise : 4 chiffres, chiffré, lié à sa course', () => {
  const { cle } = cleDepuisEnv('secret');
  for (let i = 0; i < 50; i++) assert.match(genererCode(), /^[0-9]{4}$/);
  const id = randomUUID();
  const chiffre = chiffrerCode('0427', id, cle);
  assert.ok(!chiffre.includes('0427'));
  assert.notEqual(chiffrerCode('0427', id, cle), chiffre, 'IV aléatoire');
  assert.equal(dechiffrerCode(chiffre, id, cle), '0427');
  assert.throws(() => dechiffrerCode(chiffre, randomUUID(), cle), 'recopié sur une autre course');
  assert.throws(() => dechiffrerCode(chiffre, id, cleDepuisEnv('autre').cle), 'autre clé');
  assert.ok(codeCorrect('0427', '0427'));
  assert.ok(!codeCorrect('0428', '0427'));
});

test('clé absente : clé de développement signalée', () => {
  assert.equal(cleDepuisEnv('').dev, true);
  assert.equal(cleDepuisEnv(undefined).dev, true);
  assert.equal(cleDepuisEnv('x').dev, false);
});

test('course : transitions et acteurs', () => {
  assert.ok(coursePermise('proposee', 'a_attribuer'));
  assert.ok(coursePermise('acceptee', 'recuperee'));
  assert.ok(!coursePermise('a_attribuer', 'livree'));
  assert.ok(!coursePermise('recuperee', 'annulee'));
  assert.deepEqual(statutsPermisPour('gestionnaire'), ['a_attribuer']);
  assert.ok(!statutsPermisPour('livreur').includes('annulee'));
  assert.ok(!statutsPermisPour('livreur').includes('proposee'));
});

test('livreur : décisions de l’admin', () => {
  assert.ok(decisionLivreurPermise('en_attente', 'valide'));
  assert.ok(decisionLivreurPermise('en_attente', 'refuse'));
  assert.ok(decisionLivreurPermise('valide', 'suspendu'));
  assert.ok(decisionLivreurPermise('suspendu', 'valide'));
  assert.ok(!decisionLivreurPermise('en_attente', 'suspendu'));
  assert.ok(!decisionLivreurPermise('valide', 'valide'));
});

test('période en heure de Dschang (UTC+1)', () => {
  const { debut, fin } = bornesPeriodeLocale('2026-12-01', '2026-12-31');
  assert.equal(debut.toISOString(), '2026-11-30T23:00:00.000Z');
  assert.equal(fin.toISOString(), '2026-12-31T23:00:00.000Z');
  assert.equal(joursInclus('2026-12-01', '2026-12-01'), 1);
  assert.equal(joursInclus('2026-01-01', '2026-12-31'), 365);
  assert.equal(joursInclus('2026-12-02', '2026-12-01'), 0);
});
