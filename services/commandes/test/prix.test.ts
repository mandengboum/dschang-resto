import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { formaterNumero } from '../src/domaine/numero.js';
import { figerCommande } from '../src/domaine/prix.js';
import { bornesJourLocal } from '../src/domaine/temps.js';
import { ErreurMetier } from '../src/http/erreurs.js';
import { carte, EPUISE, JUS_FOLERE, NDOLE, POULET_DG } from './outils.js';

const code = (code: string) => (e: unknown) => e instanceof ErreurMetier && e.code === code;

describe('recalcul des prix', () => {
  test('prix lus sur la carte, sous-total, frais et commission sur le sous-total', () => {
    const m = figerCommande(
      carte(),
      'livraison',
      [
        { platId: NDOLE, quantite: 2 },
        { platId: JUS_FOLERE, quantite: 3, note: 'bien frais' },
      ],
      'Foto',
    );
    assert.deepEqual(m.lignes, [
      { platId: NDOLE, nom: 'Ndolé crevettes', prixUnitaire: 2500, quantite: 2 },
      {
        platId: JUS_FOLERE,
        nom: 'Jus de foléré',
        prixUnitaire: 500,
        quantite: 3,
        note: 'bien frais',
      },
    ]);
    assert.equal(m.sousTotal, 6500);
    assert.equal(m.fraisLivraison, 500);
    assert.equal(m.total, 7000);
    assert.equal(m.commission, 487, '7,5 % de 6 500, frais de livraison exclus');
  });

  test('pas de frais de livraison sur place ni à emporter', () => {
    for (const mode of ['sur_place', 'emporter'] as const) {
      const m = figerCommande(carte(), mode, [{ platId: POULET_DG, quantite: 1 }]);
      assert.equal(m.fraisLivraison, 0);
      assert.equal(m.total, 3500);
    }
  });

  test('commission arrondie à l’unité inférieure', () => {
    const c = carte();
    c.plats[0]!.prix = 1999;
    assert.equal(figerCommande(c, 'sur_place', [{ platId: NDOLE, quantite: 1 }]).commission, 149);
  });

  test('aucune commission sur une commande en espèces', () => {
    const lignes = [{ platId: NDOLE, quantite: 1 }];
    assert.equal(figerCommande(carte(), 'sur_place', lignes, undefined, 'especes').commission, 0);
  });

  test('restaurant fermé ou non validé : RESTAURANT_FERME', () => {
    const fermee = { ...carte(), restaurantOuvert: false };
    assert.throws(
      () => figerCommande(fermee, 'sur_place', [{ platId: NDOLE, quantite: 1 }]),
      code('RESTAURANT_FERME'),
    );
    const suspendu = { ...carte(), statut: 'autre' as const };
    assert.throws(
      () => figerCommande(suspendu, 'sur_place', [{ platId: NDOLE, quantite: 1 }]),
      code('RESTAURANT_FERME'),
    );
  });

  test('mode non proposé : MODE_NON_PROPOSE', () => {
    const c = { ...carte(), services: { livraison: false, emporter: false, reservation: true } };
    assert.throws(
      () => figerCommande(c, 'livraison', [{ platId: NDOLE, quantite: 1 }], 'foto'),
      code('MODE_NON_PROPOSE'),
    );
    assert.throws(
      () => figerCommande(c, 'emporter', [{ platId: NDOLE, quantite: 1 }]),
      code('MODE_NON_PROPOSE'),
    );
    assert.doesNotThrow(() => figerCommande(c, 'sur_place', [{ platId: NDOLE, quantite: 1 }]));
  });

  test('zone de livraison : vide = toute la ville, sinon le quartier doit y figurer', () => {
    assert.throws(
      () => figerCommande(carte(), 'livraison', [{ platId: NDOLE, quantite: 1 }], 'Ngui'),
      code('HORS_ZONE_LIVRAISON'),
    );
    const touteLaVille = { ...carte(), zoneLivraison: [] };
    assert.doesNotThrow(() =>
      figerCommande(touteLaVille, 'livraison', [{ platId: NDOLE, quantite: 1 }], 'Ngui'),
    );
  });

  test('plat indisponible ou inconnu : PLAT_INDISPONIBLE avec la liste des plats', () => {
    const inconnu = '0a000000-0000-4000-8000-0000000000ff';
    assert.throws(
      () =>
        figerCommande(carte(), 'sur_place', [
          { platId: NDOLE, quantite: 1 },
          { platId: EPUISE, quantite: 1 },
          { platId: inconnu, quantite: 1 },
        ]),
      (e: unknown) =>
        e instanceof ErreurMetier &&
        e.code === 'PLAT_INDISPONIBLE' &&
        JSON.stringify(e.details) === JSON.stringify({ platIds: [EPUISE, inconnu] }),
    );
  });
});

describe('numéro et dates', () => {
  test('numéro lisible DR-0042', () => {
    assert.equal(formaterNumero(1), 'DR-0001');
    assert.equal(formaterNumero(42), 'DR-0042');
    assert.equal(formaterNumero(12345), 'DR-12345');
  });

  test('journée locale de Dschang (UTC+1)', () => {
    const { debut, fin } = bornesJourLocal('2026-12-16');
    assert.equal(debut.toISOString(), '2026-12-15T23:00:00.000Z');
    assert.equal(fin.toISOString(), '2026-12-16T23:00:00.000Z');
  });
});
