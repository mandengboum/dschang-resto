import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import {
  CLIENT,
  demarrer,
  en,
  INDEPENDANT,
  independantRattache,
  nouvelleCourse,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

const supprime = (utilisateurId: string): Evenement<'comptes.utilisateur.supprime'> => ({
  id: randomUUID(),
  sujet: 'comptes.utilisateur.supprime',
  version: 1,
  produitLe: new Date().toISOString(),
  donnees: { utilisateurId, restaurantIds: [] },
});

describe('compte supprimé', () => {
  let ctx: Contexte;
  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.vider();
  });

  test('client : la course garde le quartier, sans adresse ni téléphone', async () => {
    const course = await nouvelleCourse(ctx);
    const e = supprime(CLIENT);
    assert.equal(await ctx.courses.surCompteSupprime(e), 'applique');
    assert.equal(await ctx.courses.surCompteSupprime(e), 'doublon');
    const { rows } = await ctx.base.pool.query('SELECT livraison FROM courses WHERE id = $1', [
      course.id,
    ]);
    assert.deepEqual(rows[0].livraison, { quartier: 'Foto', adresse: '', telephone: '' });
  });

  test('livreur : identité et papiers effacés, plus proposé au restaurant', async () => {
    await independantRattache(ctx);
    await ctx.courses.surCompteSupprime(supprime(INDEPENDANT));
    const { rows } = await ctx.base.pool.query('SELECT * FROM livreurs WHERE id = $1', [
      INDEPENDANT,
    ]);
    const l = rows[0];
    assert.deepEqual(
      [l.nom, l.telephone, l.statut, l.disponible, l.piece_identite_url, l.photo_url, l.dossier],
      ['Compte supprimé', '', 'suspendu', false, null, null, {}],
    );
    const liste = await ctx
      .http()
      .get(`/restaurants/${RESTAURANT}/livreurs`)
      .set(en(PROPRIETAIRE, 'restaurateur'))
      .expect(200);
    assert.deepEqual(liste.body, []);
  });
});
