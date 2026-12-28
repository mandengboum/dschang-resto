import type { DocLivreur } from '../src/db/collections.js';
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import {
  courses,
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
    const doc = await courses(ctx).un({ _id: course.id });
    assert.deepEqual(doc!.livraison, { quartier: 'Foto', adresse: '', telephone: '' });
  });

  test('livreur : identité et papiers effacés, plus proposé au restaurant', async () => {
    await independantRattache(ctx);
    await ctx.courses.surCompteSupprime(supprime(INDEPENDANT));
    const l = (await ctx.base.acces.col<DocLivreur>('livreurs').un({ _id: INDEPENDANT }))!;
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
