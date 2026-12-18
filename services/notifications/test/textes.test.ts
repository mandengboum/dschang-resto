import { test } from 'node:test';
import assert from 'node:assert/strict';
import { debutCreneau, heureRappel } from '../src/rappels/horaire.js';
import { composer, dateLisible } from '../src/textes/textes.js';

test('textes FR/EN : même notification dans les deux langues', () => {
  const g = {
    type: 'reservation_rappel',
    restaurant: 'Le Foto',
    heure: '20:00',
    personnes: 2,
  } as const;
  assert.deepEqual(composer(g, 'fr'), {
    titre: 'Rappel de réservation',
    texte: 'Le Foto : on vous attend aujourd’hui à 20:00 (2 pers.).',
  });
  assert.deepEqual(composer(g, 'en'), {
    titre: 'Booking reminder',
    texte: 'Le Foto: see you today at 20:00 (party of 2).',
  });
});

test('sans nom de restaurant, le texte commence par une majuscule', () => {
  assert.equal(
    composer({ type: 'paiement_reussi' }, 'fr').texte,
    'Votre paiement Mobile Money est confirmé.',
  );
  assert.equal(
    composer({ type: 'commande_statut', nouveau: 'prete' }, 'en').texte,
    'Your order is ready.',
  );
});

test('annonce : titre et texte déjà dans la langue choisie', () => {
  assert.deepEqual(composer({ type: 'annonce', titre: 'Fête', texte: 'Livraison offerte' }, 'en'), {
    titre: 'Fête',
    texte: 'Livraison offerte',
  });
});

test('dates lisibles', () => {
  assert.equal(dateLisible('2026-01-05', 'fr'), '05/01/2026');
  assert.equal(dateLisible('2026-01-05', 'en'), '5 Jan 2026');
});

test('rappel : 2 h avant le créneau, heure de Dschang (UTC+1)', () => {
  const creneau = debutCreneau('2026-12-24', '19:30');
  assert.equal(creneau.toISOString(), '2026-12-24T18:30:00.000Z');
  assert.equal(heureRappel(creneau).toISOString(), '2026-12-24T16:30:00.000Z');
  // Créneau peu après minuit : le rappel tombe la veille.
  assert.equal(
    heureRappel(debutCreneau('2026-12-25', '01:00')).toISOString(),
    '2026-12-24T22:00:00.000Z',
  );
});
