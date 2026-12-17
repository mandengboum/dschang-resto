import { test } from 'node:test';
import assert from 'node:assert/strict';
import { TRANSITIONS_RESERVATION, type StatutReservation } from '@resto/contracts';
import { acteurPermis, occupe, STATUTS, transitionAutorisee } from '../src/domaine/statuts.js';

test('transitions : exactement celles de TRANSITIONS_RESERVATION', () => {
  for (const de of STATUTS) {
    for (const vers of STATUTS) {
      assert.equal(
        transitionAutorisee(de, vers),
        (TRANSITIONS_RESERVATION[de] as readonly StatutReservation[]).includes(vers),
        `${de} → ${vers}`,
      );
    }
  }
  assert.equal(transitionAutorisee('demandee', 'confirmee'), true);
  assert.equal(transitionAutorisee('confirmee', 'honoree'), true);
  assert.equal(transitionAutorisee('demandee', 'honoree'), false);
  assert.equal(transitionAutorisee('annulee', 'confirmee'), false);
});

test('seules demandee et confirmee occupent des places', () => {
  assert.deepEqual(STATUTS.filter(occupe), ['demandee', 'confirmee']);
});

test('le client ne peut qu’annuler ; le gestionnaire fait le reste', () => {
  assert.equal(acteurPermis('client', 'annulee'), true);
  for (const s of ['confirmee', 'refusee', 'honoree', 'absent'] as const) {
    assert.equal(acteurPermis('client', s), false, s);
    assert.equal(acteurPermis('gestionnaire', s), true, s);
  }
});
