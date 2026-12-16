import { test } from 'node:test';
import assert from 'node:assert/strict';
import { estPublique, trouverService, urlService } from '../src/relais/routes.js';

test('chaque route du contrat va au bon service', () => {
  const attendu: Record<string, string> = {
    '/auth/connexion': 'comptes',
    '/moi': 'comptes',
    '/categories': 'restaurants',
    '/restaurants': 'restaurants',
    '/restaurants/mes-restaurants': 'restaurants',
    '/restaurants/r1/plats/p1': 'restaurants',
    '/recherche/plats': 'restaurants',
    '/admin/restaurants/r1/decision': 'restaurants',
    '/commandes/c1/statut': 'commandes',
    '/restaurants/r1/commandes': 'commandes',
    '/restaurants/r1/creneaux': 'reservations',
    '/restaurants/r1/reservations': 'reservations',
    '/reservations/x/statut': 'reservations',
    '/paiements/notifications/agg': 'paiements',
  };
  for (const [chemin, service] of Object.entries(attendu)) {
    assert.equal(trouverService(chemin), service, chemin);
  }
  assert.equal(trouverService('/inconnu'), undefined);
});

test('routes publiques selon le contrat', () => {
  assert.ok(estPublique('GET', '/restaurants/r1'));
  assert.ok(estPublique('POST', '/auth/connexion'));
  assert.ok(!estPublique('GET', '/restaurants/mes-restaurants'));
  assert.ok(!estPublique('PATCH', '/restaurants/r1'));
  assert.ok(!estPublique('GET', '/moi'));
  assert.ok(!estPublique('POST', '/commandes'));
});

test('URL des services surchargeable par variable', () => {
  assert.equal(urlService('commandes', {}), 'http://localhost:3003');
  assert.equal(
    urlService('commandes', { COMMANDES_URL: 'http://commandes:3003' }),
    'http://commandes:3003',
  );
});
