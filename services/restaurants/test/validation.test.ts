import { test } from 'node:test';
import assert from 'node:assert/strict';
import { validerPlat, validerRestaurant } from '../src/domaine/validation.js';
import { transitionRestaurantPermise } from '../src/domaine/statuts.js';

const valide = {
  nom: 'Chez Test',
  adresse: 'Rue 1',
  quartier: 'foto',
  telephone: '+237699000000',
  cuisines: ['camerounaise'],
  position: { lat: 5.4449, lng: 10.0545 },
  horaires: [{ jour: 1, ouverture: '08:00', fermeture: '22:00' }],
};

test('inscription : nom, adresse, quartier, téléphone, cuisine, position et horaires sont requis', () => {
  const r = validerRestaurant({}, true);
  assert.equal(r.ok, false);
  if (!r.ok)
    assert.deepEqual(Object.keys(r.erreurs).sort(), [
      'adresse',
      'cuisines',
      'horaires',
      'nom',
      'position',
      'quartier',
      'telephone',
    ]);
  assert.equal(validerRestaurant({ ...valide, cuisines: [] }, true).ok, false);
  assert.equal(validerRestaurant(valide, true).ok, true);
});

test('modification : tout est facultatif, mais ce qui est fourni est vérifié', () => {
  assert.equal(validerRestaurant({}, false).ok, true);
  const r = validerRestaurant({ telephone: '699000000' }, false);
  assert.ok(!r.ok && r.erreurs.telephone === 'FORMAT_TELEPHONE');
});

test('position et horaires : jamais vides, à l’inscription comme à la modification', () => {
  for (const creation of [true, false]) {
    const r = validerRestaurant({ ...valide, position: null, horaires: [] }, creation);
    assert.ok(!r.ok);
    assert.deepEqual(r.erreurs, { position: 'REQUIS', horaires: 'REQUIS' });
  }
  const hors = validerRestaurant({ ...valide, position: { lat: 95, lng: 10 } }, true);
  assert.ok(!hors.ok && hors.erreurs.position === 'POSITION_INVALIDE');
});

test('services, horaires et photos', () => {
  const r = validerRestaurant(
    {
      services: { dureeCreneauMinutes: 45, delaiPreparationMinutes: 3, fraisLivraison: -1 },
      horaires: [{ jour: 8, ouverture: '08:00', fermeture: '20:00' }],
      photos: ['ftp://x'],
    },
    false,
  );
  assert.ok(!r.ok);
  if (!r.ok) {
    assert.equal(r.erreurs['services.dureeCreneauMinutes'], 'VALEUR_NON_PERMISE');
    assert.equal(r.erreurs['services.delaiPreparationMinutes'], 'TROP_PETIT');
    assert.equal(r.erreurs['services.fraisLivraison'], 'TROP_PETIT');
    assert.equal(r.erreurs['horaires[0]'], 'HORAIRE_INVALIDE');
    assert.equal(r.erreurs.photos, 'URL_ATTENDUE');
  }
  const nuit = validerRestaurant(
    { horaires: [{ jour: 5, ouverture: '18:00', fermeture: '02:00' }] },
    false,
  );
  assert.equal(nuit.ok, true);
  const h24 = validerRestaurant(
    { horaires: [{ jour: 5, ouverture: '00:00', fermeture: '00:00' }] },
    false,
  );
  assert.equal(h24.ok, true);
});

test('plat : nom et prix requis, catégorie fermée, prix entier', () => {
  assert.equal(validerPlat({ nom: 'Koki' }, true).ok, false);
  assert.equal(validerPlat({ nom: 'Koki', prix: 1000.5 }, true).ok, false);
  assert.equal(validerPlat({ nom: 'Koki', prix: 1000, categorie: 'goûter' }, true).ok, false);
  assert.equal(validerPlat({ nom: 'Koki', prix: 1000, categorie: 'entree' }, true).ok, true);
});

test('statuts : en_attente → valide | refuse ; valide ↔ suspendu', () => {
  assert.equal(transitionRestaurantPermise('en_attente', 'valide'), true);
  assert.equal(transitionRestaurantPermise('en_attente', 'refuse'), true);
  assert.equal(transitionRestaurantPermise('en_attente', 'suspendu'), false);
  assert.equal(transitionRestaurantPermise('valide', 'suspendu'), true);
  assert.equal(transitionRestaurantPermise('suspendu', 'valide'), true);
  assert.equal(transitionRestaurantPermise('valide', 'refuse'), false);
  assert.equal(transitionRestaurantPermise('refuse', 'valide'), false);
});
