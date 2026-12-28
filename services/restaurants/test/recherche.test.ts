import { test } from 'node:test';
import assert from 'node:assert/strict';
import { normaliser, ressemblance, SEUIL_RESSEMBLANCE } from '../src/domaine/recherche.js';

test('normaliser : accents, majuscules et ligatures ignorés', () => {
  assert.equal(normaliser('Ndolé de BŒUF'), 'ndole de boeuf');
  assert.equal(normaliser('Pâtisserie d’ici'), "patisserie d'ici");
});

test('ressemblance : mêmes valeurs que word_similarity de PostgreSQL', () => {
  // Exemple de la documentation de pg_trgm.
  assert.equal(ressemblance('word', 'two words'), 0.8);
  assert.equal(ressemblance('ndole', 'ndole crevettes'), 1);
  assert.equal(ressemblance('koki', 'poulet dg'), 0);
  assert.equal(ressemblance('!!', 'koki'), 0);
});

test('ressemblance : une faute de frappe est tolérée, un autre mot non', () => {
  assert.ok(ressemblance('ndolle', 'ndole viande') >= SEUIL_RESSEMBLANCE);
  assert.ok(ressemblance('pizza', 'poisson braise (bar)') < SEUIL_RESSEMBLANCE);
});
