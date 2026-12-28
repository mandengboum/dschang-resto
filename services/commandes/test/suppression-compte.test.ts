import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import request from 'supertest';
import { TraitementSuppressions } from '../src/comptes/traitement-suppressions.js';
import { RepondeurRequetes } from '../src/nats/repondeur.js';
import {
  AUTRE_CLIENT,
  CLIENT,
  demarrer,
  en,
  NDOLE,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

let ctx: Contexte;
before(async () => {
  ctx = await demarrer();
});
after(async () => {
  await ctx.fermer();
});

const supprime = (utilisateurId: string): Evenement<'comptes.utilisateur.supprime'> => ({
  id: randomUUID(),
  sujet: 'comptes.utilisateur.supprime',
  version: 1,
  produitLe: new Date().toISOString(),
  donnees: { utilisateurId, restaurantIds: [] },
});

const enCours = async (utilisateurId: string, restaurantIds: string[] = []) => {
  const r = await ctx.app.get(RepondeurRequetes).enCours({ utilisateurId, restaurantIds });
  assert.ok('enCours' in r, JSON.stringify(r));
  return r.enCours;
};

test('commandes en cours comptées côté client et restaurant, puis commandes anonymisées', async () => {
  const cree = await request(ctx.app.getHttpServer())
    .post('/commandes')
    .set(en(CLIENT, 'client'))
    .set('Idempotency-Key', randomUUID())
    .send({
      restaurantId: RESTAURANT,
      mode: 'livraison',
      modePaiement: 'especes',
      lignes: [{ platId: NDOLE, quantite: 1, note: 'Sans piment, allergie' }],
      livraison: {
        quartier: 'foto',
        adresse: 'Derrière la pharmacie',
        telephone: '+237690000001',
        position: { lat: 5.44, lng: 10.05 },
      },
    });
  assert.equal(cree.status, 201, JSON.stringify(cree.body));
  assert.equal(await enCours(CLIENT), 1);
  assert.equal(await enCours(AUTRE_CLIENT), 0);
  assert.equal(await enCours(PROPRIETAIRE, [RESTAURANT]), 1);
  assert.deepEqual(await ctx.app.get(RepondeurRequetes).enCours({ utilisateurId: CLIENT }), {
    erreur: { code: 'VALIDATION' },
  });
  await ctx.base.pool.query("UPDATE commandes SET statut = 'livree' WHERE id = $1", [cree.body.id]);
  assert.equal(await enCours(CLIENT), 0);

  const traitement = ctx.app.get(TraitementSuppressions);
  const e = supprime(CLIENT);
  assert.equal(await traitement.traiter(e), 'applique');
  assert.equal(await traitement.traiter(e), 'doublon');
  const { rows } = await ctx.base.pool.query(
    `SELECT c.livraison, c.total, l.note FROM commandes c
     JOIN lignes_commande l ON l.commande_id = c.id WHERE c.id = $1`,
    [cree.body.id],
  );
  assert.deepEqual(rows[0].livraison, { quartier: 'foto', adresse: '', telephone: '' });
  assert.equal(rows[0].note, null);
  assert.ok(rows[0].total > 0);
});
