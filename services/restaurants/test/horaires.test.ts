import { test } from 'node:test';
import assert from 'node:assert/strict';
import { estOuvert, momentLocal } from '../src/domaine/horaires.js';

test('momentLocal : heure de Dschang (UTC+1, sans heure d’été)', () => {
  // Mardi 15/12/2026 23:30 UTC = mercredi 00:30 à Dschang.
  assert.deepEqual(momentLocal(new Date('2026-12-15T23:30:00Z')), { jour: 3, minutes: 30 });
  assert.deepEqual(momentLocal(new Date('2026-07-06T11:00:00Z')), { jour: 1, minutes: 720 });
});

test('estOuvert : plage simple, bornes incluse à l’ouverture et exclue à la fermeture', () => {
  const h = [{ jour: 3, ouverture: '08:00', fermeture: '22:00' }];
  assert.equal(estOuvert(h, new Date('2026-12-16T07:00:00Z')), true); // 08:00
  assert.equal(estOuvert(h, new Date('2026-12-16T06:59:00Z')), false); // 07:59
  assert.equal(estOuvert(h, new Date('2026-12-16T21:00:00Z')), false); // 22:00
  assert.equal(estOuvert(h, new Date('2026-12-17T11:00:00Z')), false); // jeudi
});

test('estOuvert : plage qui franchit minuit', () => {
  const h = [{ jour: 2, ouverture: '18:00', fermeture: '02:00' }]; // mardi soir
  assert.equal(estOuvert(h, new Date('2026-12-15T22:00:00Z')), true); // mardi 23:00
  assert.equal(estOuvert(h, new Date('2026-12-16T00:30:00Z')), true); // mercredi 01:30
  assert.equal(estOuvert(h, new Date('2026-12-16T01:00:00Z')), false); // mercredi 02:00
  assert.equal(estOuvert(h, new Date('2026-12-16T22:00:00Z')), false); // mercredi 23:00
});

test('estOuvert : dimanche → lundi et fermeture à minuit', () => {
  const h = [
    { jour: 7, ouverture: '20:00', fermeture: '01:00' },
    { jour: 1, ouverture: '12:00', fermeture: '00:00' },
  ];
  assert.equal(estOuvert(h, new Date('2026-12-20T23:30:00Z')), true); // lundi 00:30
  assert.equal(estOuvert(h, new Date('2026-12-21T22:30:00Z')), true); // lundi 23:30
  assert.equal(estOuvert(h, new Date('2026-12-21T23:30:00Z')), false); // mardi 00:30
});

test('estOuvert : ouverture = fermeture vaut 24 h à partir de l’ouverture', () => {
  const minuit = [{ jour: 3, ouverture: '00:00', fermeture: '00:00' }]; // tout le mercredi
  assert.equal(estOuvert(minuit, new Date('2026-12-15T23:00:00Z')), true); // mer. 00:00
  assert.equal(estOuvert(minuit, new Date('2026-12-16T22:59:00Z')), true); // mer. 23:59
  assert.equal(estOuvert(minuit, new Date('2026-12-16T23:00:00Z')), false); // jeu. 00:00
  const huit = [{ jour: 3, ouverture: '08:00', fermeture: '08:00' }]; // mer. 08:00 → jeu. 08:00
  assert.equal(estOuvert(huit, new Date('2026-12-16T06:59:00Z')), false); // mer. 07:59
  assert.equal(estOuvert(huit, new Date('2026-12-17T06:30:00Z')), true); // jeu. 07:30
  assert.equal(estOuvert(huit, new Date('2026-12-17T07:00:00Z')), false); // jeu. 08:00
});

test('estOuvert : plusieurs plages le même jour', () => {
  const h = [
    { jour: 3, ouverture: '11:30', fermeture: '15:00' },
    { jour: 3, ouverture: '18:30', fermeture: '23:00' },
  ];
  assert.equal(estOuvert(h, new Date('2026-12-16T12:00:00Z')), true); // 13:00
  assert.equal(estOuvert(h, new Date('2026-12-16T15:00:00Z')), false); // 16:00
  assert.equal(estOuvert(h, new Date('2026-12-16T19:00:00Z')), true); // 20:00
});
