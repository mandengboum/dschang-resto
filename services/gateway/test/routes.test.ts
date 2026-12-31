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
    '/livreurs/moi/courses': 'livraisons',
    '/restaurants/r1/livreurs': 'livraisons',
    '/restaurants/r1/collaborations': 'livraisons',
    '/collaborations/c1/statut': 'livraisons',
    '/commandes/c1/course': 'livraisons',
    '/commandes/c1/reclamation': 'livraisons',
    '/courses/c1/probleme': 'livraisons',
    '/admin/reclamations': 'livraisons',
    '/admin/reclamations/r1/decision': 'livraisons',
    '/restaurants/r1/livreurs/gains': 'livraisons',
    '/courses/k1/attribution': 'livraisons',
    '/admin/livreurs/l1/decision': 'livraisons',
    '/appareils/jeton': 'notifications',
    '/notifications/lues': 'notifications',
    '/admin/annonces': 'notifications',
    '/restaurants/r1/avis': 'avis-rapports',
    '/avis/a1/reponse': 'avis-rapports',
    '/restaurants/r1/commentaires': 'avis-rapports',
    '/restaurants/r1/notes-livreurs': 'avis-rapports',
    '/commentaires/c1/jaime': 'avis-rapports',
    '/signalements': 'avis-rapports',
    '/notes-livreurs': 'avis-rapports',
    '/courses/c1/note': 'avis-rapports',
    '/courses/c1/statut': 'livraisons',
    '/livreurs/moi/notes': 'avis-rapports',
    '/admin/commentaires/c1/moderation': 'avis-rapports',
    '/admin/notes-livreurs': 'avis-rapports',
    '/restaurants/r1/statistiques': 'avis-rapports',
    '/restaurants/r1/rapport.pdf': 'avis-rapports',
    '/admin/avis/a1/moderation': 'avis-rapports',
    '/admin/statistiques': 'avis-rapports',
    '/admin/rapport.pdf': 'avis-rapports',
    '/admin/utilisateurs': 'comptes',
    '/admin/utilisateurs/u1/statut': 'comptes',
    '/admin/commandes': 'commandes',
    '/auth/email/demande': 'comptes',
    '/auth/google': 'comptes',
    '/images': 'restaurants',
    '/images/i1': 'restaurants',
    '/videos': 'restaurants',
    '/videos/v1': 'restaurants',
    '/categories/cuisines': 'restaurants',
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
  assert.ok(estPublique('GET', '/videos/v1'));
  assert.ok(!estPublique('POST', '/videos'));
  assert.ok(!estPublique('POST', '/categories/cuisines'));
  assert.ok(estPublique('GET', '/restaurants/r1/avis'));
  assert.ok(!estPublique('POST', '/restaurants/r1/avis'));
  assert.ok(estPublique('GET', '/restaurants/r1/commentaires'));
  assert.ok(!estPublique('POST', '/restaurants/r1/commentaires'));
  assert.ok(!estPublique('GET', '/restaurants/r1/notes-livreurs'));
  assert.ok(estPublique('POST', '/auth/email/demande'));
  assert.ok(estPublique('POST', '/auth/email/verification'));
  assert.ok(estPublique('POST', '/auth/google'));
  assert.ok(estPublique('GET', '/images/i1'));
  assert.ok(!estPublique('POST', '/images'));
});

test('URL des services surchargeable par variable', () => {
  assert.equal(urlService('commandes', {}), 'http://localhost:3003');
  assert.equal(
    urlService('commandes', { COMMANDES_URL: 'http://commandes:3003' }),
    'http://commandes:3003',
  );
  assert.equal(urlService('avis-rapports', {}), 'http://localhost:3008');
  assert.equal(urlService('avis-rapports', { AVIS_RAPPORTS_URL: 'http://a:1' }), 'http://a:1');
});
