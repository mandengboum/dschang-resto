import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { arrondirMoyenne, nomAffiche } from '../src/domaine/avis.js';
import { lirePeriode } from '../src/domaine/periode.js';
import {
  bornesPeriode,
  dateLocale,
  joursDeLaPeriode,
  nombreDeJours,
} from '../src/domaine/temps.js';
import { ErreurMetier } from '../src/http/erreurs.js';
import { formaterMontant } from '../src/rapports/pdf.js';

describe('nom affiché', () => {
  test('prénom et initiale du nom', () => {
    assert.equal(nomAffiche('Amina Ngo Bassa'), 'Amina N.');
    assert.equal(nomAffiche('  paul   fotso '), 'paul F.');
    assert.equal(nomAffiche('Émile élongué'), 'Émile É.');
  });
  test('un seul mot ou rien', () => {
    assert.equal(nomAffiche('Mbarga'), 'Mbarga');
    assert.equal(nomAffiche(''), undefined);
    assert.equal(nomAffiche(undefined), undefined);
  });
});

describe('moyenne', () => {
  test('une décimale, 0 sans avis', () => {
    assert.equal(arrondirMoyenne(13 / 3), 4.3);
    assert.equal(arrondirMoyenne('4.25'), 4.3);
    assert.equal(arrondirMoyenne(null), 0);
  });
});

describe('période en heure de Dschang', () => {
  test('bornes : minuit local = 23 h UTC la veille', () => {
    const { debut, fin } = bornesPeriode('2026-12-01', '2026-12-31');
    assert.equal(debut.toISOString(), '2026-11-30T23:00:00.000Z');
    assert.equal(fin.toISOString(), '2026-12-31T23:00:00.000Z');
  });
  test('journée locale d’un instant', () => {
    assert.equal(dateLocale(new Date('2026-12-15T23:30:00Z')), '2026-12-16');
    assert.equal(dateLocale(new Date('2026-12-15T22:59:59Z')), '2026-12-15');
  });
  test('jours de la période, bornes incluses', () => {
    assert.equal(nombreDeJours('2026-12-01', '2026-12-01'), 1);
    assert.deepEqual(joursDeLaPeriode('2026-02-27', '2026-03-01'), [
      '2026-02-27',
      '2026-02-28',
      '2026-03-01',
    ]);
  });
  test('366 jours permis, 367 refusés, fin avant début refusée', () => {
    assert.deepEqual(lirePeriode('2028-01-01', '2028-12-31'), {
      du: '2028-01-01',
      au: '2028-12-31',
    });
    const code = (f: () => unknown) => {
      try {
        f();
      } catch (e) {
        return (e as ErreurMetier).code;
      }
      return 'aucune';
    };
    assert.equal(
      code(() => lirePeriode('2026-01-01', '2027-01-02')),
      'PERIODE_TROP_LONGUE',
    );
    assert.equal(
      code(() => lirePeriode('2026-12-02', '2026-12-01')),
      'PERIODE_INVALIDE',
    );
    assert.equal(
      code(() => lirePeriode('2026-02-30', '2026-03-01')),
      'VALIDATION',
    );
    assert.equal(
      code(() => lirePeriode(undefined, '2026-03-01')),
      'VALIDATION',
    );
  });
});

test('montants en FCFA', () => {
  assert.equal(formaterMontant(1250000, 'fr'), '1 250 000 FCFA');
  assert.equal(formaterMontant(1250000, 'en'), '1,250,000 FCFA');
  assert.equal(formaterMontant(500, 'fr'), '500 FCFA');
});
