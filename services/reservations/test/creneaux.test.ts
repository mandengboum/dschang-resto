import { test } from 'node:test';
import assert from 'node:assert/strict';
import { creneauxDisponibles, grilleDuJour, placesRestantes } from '../src/domaine/creneaux.js';
import { estCommence, jourSemaine, maintenantLocal } from '../src/domaine/temps.js';

// 2026-12-18 est un vendredi (jour 5), 2026-12-19 un samedi (jour 6).
const VENDREDI = '2026-12-18';
const SAMEDI = '2026-12-19';

test('jourSemaine suit la convention 1 = lundi … 7 = dimanche', () => {
  assert.equal(jourSemaine('2026-12-14'), 1);
  assert.equal(jourSemaine(VENDREDI), 5);
  assert.equal(jourSemaine('2026-12-20'), 7);
});

test('maintenantLocal est en heure de Dschang (UTC+1), y compris passé minuit', () => {
  assert.deepEqual(maintenantLocal(new Date('2026-12-16T09:00:00Z')), {
    date: '2026-12-16',
    minutes: 10 * 60,
  });
  assert.deepEqual(maintenantLocal(new Date('2026-12-16T23:30:00Z')), {
    date: '2026-12-17',
    minutes: 30,
  });
});

test('grille : créneaux depuis l’ouverture, le dernier finit au plus tard à la fermeture', () => {
  const h = [{ jour: 5, ouverture: '11:00', fermeture: '14:00' }];
  assert.deepEqual(grilleDuJour(VENDREDI, h, 60), ['11:00', '12:00', '13:00']);
  assert.deepEqual(grilleDuJour(VENDREDI, h, 90), ['11:00', '12:30']);
  assert.deepEqual(grilleDuJour(VENDREDI, h, 120), ['11:00']);
  assert.deepEqual(grilleDuJour(SAMEDI, h, 60), [], 'fermé le samedi');
});

test('grille : plusieurs plages par jour, triées et sans doublon', () => {
  const h = [
    { jour: 5, ouverture: '18:00', fermeture: '20:00' },
    { jour: 5, ouverture: '11:30', fermeture: '13:30' },
    { jour: 5, ouverture: '18:00', fermeture: '19:00' },
  ];
  assert.deepEqual(grilleDuJour(VENDREDI, h, 60), ['11:30', '12:30', '18:00', '19:00']);
});

test('grille : une plage qui franchit minuit compte ses créneaux d’après minuit pour le lendemain', () => {
  const h = [{ jour: 5, ouverture: '21:00', fermeture: '02:00' }];
  assert.deepEqual(grilleDuJour(VENDREDI, h, 60), ['21:00', '22:00', '23:00']);
  assert.deepEqual(grilleDuJour(SAMEDI, h, 60), ['00:00', '01:00']);
  // Avec 90 min : 21:00, 22:30 le vendredi ; 00:00 le samedi (finit à 01:30).
  assert.deepEqual(grilleDuJour(VENDREDI, h, 90), ['21:00', '22:30']);
  assert.deepEqual(grilleDuJour(SAMEDI, h, 90), ['00:00']);
});

test('grille : le dimanche soir déborde sur le lundi', () => {
  const h = [{ jour: 7, ouverture: '23:00', fermeture: '01:00' }];
  assert.deepEqual(grilleDuJour('2026-12-21', h, 60), ['00:00']);
});

test('grille : ouverture égale à la fermeture = 24 h', () => {
  const h = [{ jour: 5, ouverture: '00:00', fermeture: '00:00' }];
  assert.equal(grilleDuJour(VENDREDI, h, 120).length, 12);
});

test('grille : horaires mal formés ou durée nulle ignorés', () => {
  assert.deepEqual(
    grilleDuJour(VENDREDI, [{ jour: 5, ouverture: '25:00', fermeture: '14:00' }], 60),
    [],
  );
  assert.deepEqual(
    grilleDuJour(VENDREDI, [{ jour: 5, ouverture: '11:00', fermeture: '14:00' }], 0),
    [],
  );
});

test('places restantes = places − personnes placées, jamais négatif', () => {
  assert.equal(placesRestantes(10, 0), 10);
  assert.equal(placesRestantes(10, 7), 3);
  assert.equal(placesRestantes(10, 12), 0, 'capacité réduite après coup');
});

test('créneaux disponibles : places restantes par créneau', () => {
  const r = creneauxDisponibles({
    date: VENDREDI,
    config: {
      horaires: [{ jour: 5, ouverture: '12:00', fermeture: '15:00' }],
      dureeCreneauMinutes: 60,
      tranches: [],
      typesTable: [{ id: 'a', nom: 'Standard', prix: 500, places: 8 }],
    },
    occupation: new Map([
      ['12:00 a', 8],
      ['13:00 a', 3],
    ]),
    maintenant: new Date('2026-12-16T09:00:00Z'),
  });
  assert.deepEqual(
    r.map(({ heure, fin, placesRestantes: n }) => [heure, fin, n]),
    [
      ['12:00', '13:00', 0],
      ['13:00', '14:00', 5],
      ['14:00', '15:00', 8],
    ],
  );
});

test('créneaux disponibles : un créneau commencé n’est plus proposé', () => {
  // 12:00 à Dschang = 11:00 UTC.
  const r = creneauxDisponibles({
    date: '2026-12-16',
    config: {
      horaires: [{ jour: 3, ouverture: '11:00', fermeture: '15:00' }],
      dureeCreneauMinutes: 60,
      tranches: [],
      typesTable: [{ id: 'a', nom: 'Standard', prix: 500, places: 4 }],
    },
    occupation: new Map(),
    maintenant: new Date('2026-12-16T11:00:00Z'),
  });
  assert.deepEqual(
    r.map((c) => c.heure),
    ['13:00', '14:00'],
  );
  assert.equal(estCommence('2026-12-16', 12 * 60, new Date('2026-12-16T11:00:00Z')), true);
  assert.equal(estCommence('2026-12-15', 23 * 60, new Date('2026-12-16T11:00:00Z')), true);
  assert.equal(estCommence('2026-12-17', 0, new Date('2026-12-16T11:00:00Z')), false);
});
