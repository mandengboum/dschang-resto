import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import {
  ADMIN,
  AUTRE_INDEPENDANT,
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

describe('ponctualité du livreur', () => {
  let ctx: Contexte;
  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.vider();
    await independantRattache(ctx);
  });

  const mesure = (livreurMinutes = 0, restaurantMinutes = 0) => {
    const minutes = livreurMinutes + restaurantMinutes;
    return {
      id: randomUUID(),
      sujet: 'commandes.livraison.mesuree',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: {
        courseId: randomUUID(),
        commandeId: randomUUID(),
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        livreurId: INDEPENDANT,
        minutes,
        restaurantMinutes,
        livreurMinutes,
        ...(minutes >= 30
          ? { responsable: livreurMinutes > restaurantMinutes ? 'livreur' : 'restaurant' }
          : {}),
      },
    } as Evenement<'commandes.livraison.mesuree'>;
  };
  const livrer = async (livreurMinutes = 0, restaurantMinutes = 0) => {
    const e = mesure(livreurMinutes, restaurantMinutes);
    assert.equal(await ctx.ponctualite.surLivraisonMesuree(e), 'applique');
    return e.donnees.courseId;
  };
  const moi = async () =>
    (await ctx.http().get('/livreurs/moi/ponctualite').set(en(INDEPENDANT, 'livreur')).expect(200))
      .body;
  const publies = async (sujet: string) => {
    await ctx.outbox.vider();
    return ctx.publicateur.publies
      .filter((e) => e.sujet === sujet)
      .map((e) => e.donnees as unknown as Record<string, unknown>);
  };
  const expliquer = (id: string, corps: object, qui = INDEPENDANT) =>
    ctx.http().post(`/avertissements/${id}/raison`).set(en(qui, 'livreur')).send(corps);
  const trancher = (id: string, decision: string, qui = ADMIN, role = 'admin') =>
    ctx.http().post(`/admin/avertissements/${id}/decision`).set(en(qui, role)).send({ decision });
  const statutLivreur = async () =>
    (await ctx.http().get('/livreurs/moi').set(en(INDEPENDANT, 'livreur')).expect(200)).body.statut;

  test('20 livraisons à l’heure : une prime, une seule fois ; l’attente au restaurant ne compte pas', async () => {
    for (let i = 0; i < 18; i++) await livrer();
    await livrer(5);
    await livrer(0, 45);
    assert.equal((await moi()).aLHeure, 19);
    const derniere = mesure();
    await ctx.ponctualite.surLivraisonMesuree(derniere);
    assert.equal(await ctx.ponctualite.surLivraisonMesuree(derniere), 'doublon');
    await livrer();
    const p = await moi();
    assert.deepEqual([p.aLHeure, p.objectif, p.montantPrime], [1, 20, 500]);
    assert.equal(p.primes.length, 1);
    assert.equal(p.avertissements.length, 0);
    assert.deepEqual(
      (await publies('livraisons.prime.a_verser')).map((x) => [x.livreurId, x.montant]),
      [[INDEPENDANT, 500]],
    );
  });

  test('prime versée ou bloquée ; un échec en retard n’efface pas le versement', async () => {
    for (let i = 0; i < 20; i++) await livrer();
    const primeId = (await moi()).primes[0].id as string;
    const suivre = async (sujet: 'reussi' | 'echoue') => {
      await ctx.ponctualite.surPrime({
        id: randomUUID(),
        sujet: `paiements.prime.${sujet}`,
        version: 1,
        produitLe: new Date().toISOString(),
        donnees: { primeId, livreurId: INDEPENDANT, montant: 500, raison: 'x', operateur: 'mtn' },
      } as Evenement<'paiements.prime.reussi'>);
      return (await moi()).primes[0].statut;
    };
    assert.equal(await suivre('echoue'), 'bloque');
    assert.equal(await suivre('reussi'), 'verse');
    assert.equal(await suivre('echoue'), 'verse');
  });

  test('retards répétés : avertissement, courses limitées, puis suspension levée par l’admin', async () => {
    await livrer(40);
    assert.equal((await moi()).coursesParJour, undefined);
    await livrer(40);
    const p = await moi();
    assert.deepEqual([p.avertissementsActifs, p.coursesParJour], [2, 3]);

    const attribuer = async () => {
      const k = await nouvelleCourse(ctx);
      return ctx
        .http()
        .post(`/courses/${k.id}/attribution`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ livreurId: INDEPENDANT });
    };
    for (let i = 0; i < 3; i++) assert.equal((await attribuer()).status, 200);
    const refus = await attribuer();
    assert.deepEqual([refus.status, refus.body.code], [409, 'LIVREUR_LIMITE']);

    await livrer(40);
    assert.equal(await statutLivreur(), 'suspendu');
    assert.deepEqual(
      (await publies('livraisons.avertissement.donne')).map((a) => [a.restants, a.coursesParJour]),
      [
        [2, undefined],
        [1, 3],
        [0, undefined],
      ],
    );
    await ctx
      .http()
      .post(`/admin/livreurs/${INDEPENDANT}/decision`)
      .set(en(ADMIN, 'admin'))
      .send({ decision: 'valide' })
      .expect(200);
    assert.equal((await moi()).avertissementsActifs, 0, 'le compte repart à zéro');
  });

  test('raison du livreur : ne compte plus ; l’admin annule ou maintient', async () => {
    const a = await livrer(40);
    const b = await livrer(40);
    await expliquer(a, { motif: 'pluie' }, AUTRE_INDEPENDANT).expect(404);
    await expliquer(a, { motif: 'autre' }).expect(400);
    await expliquer(a, { motif: 'pluie' }).expect(200);
    await expliquer(a, { motif: 'panne' }).expect(409);
    assert.equal((await moi()).avertissementsActifs, 1);

    await ctx.http().get('/admin/avertissements').set(en(PROPRIETAIRE, 'restaurateur')).expect(403);
    const liste = await ctx
      .http()
      .get('/admin/avertissements?contestes=true')
      .set(en(ADMIN, 'admin'))
      .expect(200);
    assert.deepEqual(
      liste.body.map((x: Record<string, unknown>) => [x.id, x.motif, x.livreurNom]),
      [[a, 'pluie', 'Paul Livreur']],
    );
    await trancher(a, 'annule', INDEPENDANT, 'livreur').expect(403);
    assert.equal((await trancher(a, 'annule').expect(200)).body.statut, 'annule');
    await trancher(a, 'maintenu').expect(409);

    // Raison refusée après deux autres retards : le troisième avertissement suspend.
    await expliquer(b, { motif: 'autre', description: 'Route coupée' }).expect(200);
    await livrer(40);
    await livrer(40);
    assert.equal(await statutLivreur(), 'valide');
    await trancher(b, 'maintenu').expect(200);
    assert.equal(await statutLivreur(), 'suspendu');
    await expliquer(b, { motif: 'pluie' }).expect(409);
    assert.deepEqual(
      (await publies('livraisons.avertissement.tranche')).map((x) => x.annule),
      [true, false],
    );
  });
});
