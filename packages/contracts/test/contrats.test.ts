import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  FLUX,
  FORMAT_SUJET,
  SUJETS,
  TRANSITIONS_COMMANDE,
  calculerCommission,
  fluxDuSujet,
  sujetsDuFlux,
  estErreurInterne,
  transitionCommandePermise,
} from '../src/index.js';

test('chaque sujet respecte <domaine>.<entité>.<évènement> et a un flux', () => {
  const flux = Object.values(FLUX) as string[];
  for (const sujet of SUJETS) {
    assert.match(sujet, FORMAT_SUJET, sujet);
    assert.ok(flux.includes(fluxDuSujet(sujet)), sujet);
  }
  assert.equal(new Set(SUJETS).size, SUJETS.length);
});

test('commission : 7,5 % arrondie à l’unité inférieure, taux plafonné', () => {
  assert.equal(calculerCommission(2500), 187);
  assert.equal(calculerCommission(4000), 300);
  assert.equal(calculerCommission(1999), 149);
  assert.equal(calculerCommission(0), 0);
  assert.throws(() => calculerCommission(10.5));
  assert.throws(() => calculerCommission(1000, 0.08));
});

test('commande : transitions selon le mode', () => {
  assert.ok(transitionCommandePermise('recue', 'acceptee', 'sur_place'));
  assert.ok(transitionCommandePermise('prete', 'en_route', 'livraison'));
  assert.ok(!transitionCommandePermise('prete', 'en_route', 'emporter'));
  assert.ok(!transitionCommandePermise('prete', 'servie', 'livraison'));
  assert.ok(transitionCommandePermise('prete', 'servie', 'emporter'));
  assert.ok(!transitionCommandePermise('livree', 'annulee', 'livraison'));
  assert.ok(!transitionCommandePermise('en_preparation', 'annulee', 'sur_place'));
});

test('commande : les statuts finaux n’ont aucune sortie', () => {
  for (const fin of ['refusee', 'livree', 'servie', 'annulee'] as const) {
    assert.deepEqual(TRANSITIONS_COMMANDE[fin], []);
  }
});

test('chaque flux liste ses sujets exacts, sans joker', () => {
  const tous = Object.values(FLUX).flatMap((f) => sujetsDuFlux(f));
  assert.deepEqual([...tous].sort(), [...SUJETS].sort());
  for (const s of tous) assert.ok(!s.includes('>') && !s.includes('*'));
  assert.ok(!sujetsDuFlux('COMMANDES').includes('commandes.commande.lire' as never));
});

test('réponse interne : erreur reconnue', () => {
  assert.ok(estErreurInterne({ erreur: { code: 'COMMANDE_INTROUVABLE' } }));
  assert.ok(!estErreurInterne({ id: 'x' }));
});

test('course : refus et abandon reviennent à a_attribuer, livree est finale', async () => {
  const { TRANSITIONS_COURSE } = await import('../src/index.js');
  assert.ok(TRANSITIONS_COURSE.proposee.includes('a_attribuer'));
  assert.ok(TRANSITIONS_COURSE.acceptee.includes('a_attribuer'));
  assert.ok(!TRANSITIONS_COURSE.recuperee.includes('annulee'));
  assert.deepEqual(TRANSITIONS_COURSE.livree, []);
});
