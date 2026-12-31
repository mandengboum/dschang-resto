import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { minutesTrajet, type Evenement, type StatutCourse } from '@resto/contracts';
import request from 'supertest';
import { SurveillanceRetards } from '../src/commandes/surveillance-retards.js';
import { mesurerRetard, nouvelleArrivee, tempsApres } from '../src/domaine/estimation.js';
import { TraitementCourses, type EvenementCourse } from '../src/livraisons/traitement-courses.js';
import {
  AUTRE_PROPRIETAIRE,
  carte,
  CLIENT,
  commandes,
  demarrer,
  en,
  NDOLE,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

const T0 = new Date('2026-12-29T12:00:00Z');
const a = (minutes: number) => new Date(T0.getTime() + minutes * 60_000);
const LIVREUR = '0b000000-0000-4000-8000-000000000001';
const RESTO = { lat: 5.4449, lng: 10.0545 };
const CHEZ_LE_CLIENT = { lat: 5.4629, lng: 10.0545 }; // 2 km au nord

describe('estimation : règles de temps', () => {
  test('trajet d’après la distance ; 15 minutes si une position manque', () => {
    // 2 km à vol d'oiseau, 2,8 km de route, 9 minutes et 3 de manœuvre.
    assert.equal(minutesTrajet(RESTO, CHEZ_LE_CLIENT), 12);
    assert.equal(minutesTrajet(RESTO, RESTO), 3);
    assert.equal(minutesTrajet(RESTO, undefined), 15);
  });

  test('l’heure annoncée suit chaque étape ; une étape très tardive est annoncée au client', () => {
    const temps = { delaiPreparation: 25, trajetMinutes: 12 };
    const acceptee = tempsApres(temps, 'livraison', 'acceptee', T0, 30).champs;
    assert.deepEqual(acceptee.preteVers, a(30));
    assert.deepEqual(acceptee.arriveeVers, a(52));
    assert.deepEqual(acceptee.promiseLe, a(52));
    assert.deepEqual(tempsApres(temps, 'emporter', 'acceptee', T0).champs.arriveeVers, a(35));

    const t = { ...temps, ...acceptee };
    const enAvance = tempsApres(t, 'livraison', 'prete', a(20));
    assert.deepEqual([enAvance.champs.arriveeVers, enAvance.retard], [a(42), false]);
    const tard = tempsApres(t, 'livraison', 'prete', a(40));
    assert.deepEqual([tard.champs.arriveeVers, tard.retard], [a(62), true]);
    assert.equal(tard.champs.promiseLe, undefined, 'l’heure promise ne change jamais');
  });

  test('heure dépassée : nouvelle heure selon ce qu’il reste à faire', () => {
    const t = { trajetMinutes: 12, preparationMinutes: 30, preteVers: a(30) };
    assert.deepEqual(nouvelleArrivee(t, 'livraison', 'acceptee', a(60)), a(112));
    assert.deepEqual(nouvelleArrivee(t, 'livraison', 'en_preparation', a(60)), a(92));
    assert.deepEqual(nouvelleArrivee(t, 'livraison', 'en_route', a(60)), a(82));
  });

  test('retard : le livreur ne répond pas de la cuisine, seulement de son trajet', () => {
    const t = { trajetMinutes: 12, promiseLe: a(52), courseAccepteeLe: a(20) };
    assert.equal(mesurerRetard({ ...t, recupereeLe: a(30) }, a(30), a(50)), null);
    // Plat prêt 40 minutes trop tard, livreur sur place, trajet normal.
    assert.deepEqual(mesurerRetard({ ...t, recupereeLe: a(72) }, a(70), a(87)), {
      minutes: 35,
      restaurantMinutes: 35,
      livreurMinutes: 0,
    });
    // Plat prêt à l'heure, livreur parti tout de suite mais arrivé une heure après.
    assert.deepEqual(mesurerRetard({ ...t, recupereeLe: a(32) }, a(30), a(92)), {
      minutes: 40,
      restaurantMinutes: 2,
      livreurMinutes: 38,
    });
  });
});

describe('estimation : API', () => {
  let ctx: Contexte;
  const http = () => request(ctx.app.getHttpServer());
  before(async () => {
    ctx = await demarrer();
  });
  after(() => ctx.fermer());
  beforeEach(async () => {
    await ctx.base.vider();
    ctx.publicateur.publies = [];
    ctx.restaurants.cartes.set(RESTAURANT, {
      ...carte(),
      position: RESTO,
      delaiPreparationMinutes: 25,
    });
  });

  const commander = async () =>
    (
      await http()
        .post('/commandes')
        .set(en(CLIENT, 'client'))
        .set('Idempotency-Key', randomUUID())
        .send({
          restaurantId: RESTAURANT,
          mode: 'livraison',
          modePaiement: 'especes',
          livraison: {
            quartier: 'foto',
            adresse: 'Carrefour',
            telephone: '+237690000001',
            position: CHEZ_LE_CLIENT,
          },
          lignes: [{ platId: NDOLE, quantite: 1 }],
        })
        .expect(201)
    ).body;
  const statut = (id: string, corps: object, qui = PROPRIETAIRE, role = 'restaurateur') =>
    http().post(`/commandes/${id}/statut`).set(en(qui, role)).send(corps);
  const ajouter = (id: string, minutes: unknown, qui = PROPRIETAIRE, role = 'restaurateur') =>
    http().post(`/commandes/${id}/preparation`).set(en(qui, role)).send({ minutes });
  const estimations = async () => {
    await ctx.outbox.vider();
    return ctx.publicateur.publies
      .filter((e) => e.sujet === 'commandes.commande.estimation_change')
      .map((e) => (e as Evenement<'commandes.commande.estimation_change'>).donnees);
  };
  const proche = (iso: string, minutes: number) =>
    assert.ok(Math.abs(Date.parse(iso) - Date.now() - minutes * 60_000) < 30_000, iso);

  test('le restaurant choisit son temps en acceptant ; sans choix, son délai habituel', async () => {
    const c = await commander();
    assert.equal(c.trajetMinutes, 12);
    assert.equal(c.arriveeVers, undefined);
    const r = await statut(c.id, { statut: 'acceptee', preparationMinutes: 45 }).expect(200);
    assert.equal(r.body.preparationMinutes, 45);
    proche(r.body.preteVers, 45);
    proche(r.body.arriveeVers, 67);
    proche(r.body.annulableLe, 65);
    assert.deepEqual(
      (await estimations()).map((e) => e.cause),
      ['acceptation'],
    );
    const d = await commander();
    const s = await statut(d.id, { statut: 'acceptee' }).expect(200);
    assert.equal(s.body.preparationMinutes, 25);
    const f = await commander();
    await statut(f.id, { statut: 'acceptee', preparationMinutes: 500 }).expect(400);
  });

  test('ajouter du temps : propriétaire seulement, tant que le plat n’est pas prêt', async () => {
    const c = await commander();
    await ajouter(c.id, 10).expect(409);
    await statut(c.id, { statut: 'acceptee', preparationMinutes: 20 }).expect(200);
    const r = await ajouter(c.id, 15).expect(200);
    proche(r.body.preteVers, 35);
    proche(r.body.arriveeVers, 57);
    proche(r.body.promiseLe, 42);
    proche(r.body.annulableLe, 40);
    await ajouter(c.id, 0).expect(400);
    await ajouter(c.id, 10, AUTRE_PROPRIETAIRE).expect(403);
    await ajouter(c.id, 10, CLIENT, 'client').expect(404);
    assert.deepEqual(
      (await estimations()).map((e) => e.cause),
      ['acceptation', 'ajout'],
    );
  });

  test('restaurant qui n’a rien commencé : annulation permise après 20 minutes de retard', async () => {
    const c = await commander();
    await statut(c.id, { statut: 'acceptee', preparationMinutes: 20 }).expect(200);
    const annuler = () => statut(c.id, { statut: 'annulee', motif: 'Trop long' }, CLIENT, 'client');
    const pretIlYA = (minutes: number) =>
      commandes(ctx).modifier(
        { _id: c.id },
        { $set: { prete_vers_initiale: new Date(Date.now() - minutes * 60_000) } },
      );
    await pretIlYA(19);
    await annuler().expect(409);
    await pretIlYA(21);
    await statut(c.id, { statut: 'en_preparation' }).expect(200);
    await annuler().expect(409);
    await commandes(ctx).modifier({ _id: c.id }, { $set: { statut: 'acceptee' } });
    assert.equal((await annuler().expect(200)).body.statut, 'annulee');
  });

  test('heure dépassée : le client est prévenu, trois fois au plus', async () => {
    const c = await commander();
    await statut(c.id, { statut: 'acceptee', preparationMinutes: 20 }).expect(200);
    const s = ctx.app.get(SurveillanceRetards);
    assert.equal(await s.prevenir(), 0);
    const dans = (minutes: number) => new Date(Date.now() + minutes * 60_000);
    assert.equal(await s.prevenir(dans(43)), 1);
    assert.equal(await s.prevenir(dans(44)), 0, 'nouvelle heure pas encore passée');
    assert.equal(await s.prevenir(dans(90)), 1);
    assert.equal(await s.prevenir(dans(140)), 1);
    assert.equal(await s.prevenir(dans(200)), 0);
    assert.equal((await estimations()).filter((e) => e.cause === 'retard').length, 3);
  });

  test('livraison en retard : réparti, montré au restaurateur et pas au client', async () => {
    const c = await commander();
    await statut(c.id, { statut: 'acceptee', preparationMinutes: 20 }).expect(200);
    await statut(c.id, { statut: 'en_preparation' }).expect(200);
    await statut(c.id, { statut: 'prete' }).expect(200);
    const course = (nouveau: StatutCourse, ancien: StatutCourse, minutes: number) =>
      ctx.app.get(TraitementCourses).traiter({
        id: randomUUID(),
        sujet: 'livraisons.course.statut_change',
        version: 1,
        produitLe: new Date(Date.now() + minutes * 60_000).toISOString(),
        donnees: {
          courseId: '0c000000-0000-4000-8000-000000000001',
          commandeId: c.id,
          restaurantId: RESTAURANT,
          clientId: CLIENT,
          livreurId: LIVREUR,
          ancien,
          nouveau,
        },
      } satisfies EvenementCourse);
    await course('acceptee', 'proposee', 0);
    await course('recuperee', 'acceptee', 5);
    await course('livree', 'recuperee', 82);
    const pro = await http()
      .get(`/restaurants/${RESTAURANT}/commandes`)
      .set(en(PROPRIETAIRE, 'restaurateur'))
      .expect(200);
    assert.deepEqual(pro.body[0].retard, {
      minutes: 40,
      restaurantMinutes: 0,
      livreurMinutes: 40,
    });
    const client = await http().get(`/commandes/${c.id}`).set(en(CLIENT, 'client')).expect(200);
    assert.equal(client.body.statut, 'livree');
    assert.equal(client.body.retard, undefined);
  });

  /** Livraison acceptée avec 20 minutes de cuisine (promise à 42), livrée `retard` minutes après. */
  const livrer = async (retard: number, aLaCuisine = 0) => {
    const c = await commander();
    await statut(c.id, { statut: 'acceptee', preparationMinutes: 20 }).expect(200);
    await statut(c.id, { statut: 'en_preparation' }).expect(200);
    await statut(c.id, { statut: 'prete' }).expect(200);
    const debut = Date.now();
    if (aLaCuisine)
      await commandes(ctx).modifier(
        { _id: c.id, 'historique.nouveau': 'prete' },
        { $set: { 'historique.$.le': new Date(debut + aLaCuisine * 60_000) } },
      );
    const courseId = randomUUID();
    for (const [ancien, nouveau, minutes] of [
      ['proposee', 'acceptee', 0],
      ['acceptee', 'recuperee', aLaCuisine],
      ['recuperee', 'livree', 42 + retard],
    ] as const)
      await ctx.app.get(TraitementCourses).traiter({
        id: randomUUID(),
        sujet: 'livraisons.course.statut_change',
        version: 1,
        produitLe: new Date(debut + minutes * 60_000).toISOString(),
        donnees: {
          courseId,
          commandeId: c.id,
          restaurantId: RESTAURANT,
          clientId: CLIENT,
          livreurId: LIVREUR,
          ancien,
          nouveau,
        },
      });
    return c.id as string;
  };
  const publies = async (sujet: string) => {
    await ctx.outbox.vider();
    return ctx.publicateur.publies
      .filter((e) => e.sujet === sujet)
      .map((e) => e.donnees as unknown as Record<string, unknown>);
  };
  const mesBons = async () =>
    (await http().get('/bons').set(en(CLIENT, 'client')).expect(200)).body;

  test('grand retard : un bon pour le client, à la charge du responsable', async () => {
    await livrer(-5);
    await livrer(20);
    assert.deepEqual(await mesBons(), []);
    const parLivreur = await livrer(35);
    const parRestaurant = await livrer(35, 65);
    assert.deepEqual(
      (await publies('commandes.bon.offert')).map((b) => [b.bonId, b.montant, b.aCharge]),
      [
        [parLivreur, 200, 'plateforme'],
        [parRestaurant, 200, 'restaurant'],
      ],
    );
    assert.deepEqual(
      (await publies('commandes.livraison.mesuree')).map((m) => [m.minutes, m.responsable]),
      [
        [0, undefined],
        [20, undefined],
        [35, 'livreur'],
        [35, 'restaurant'],
      ],
    );
    assert.deepEqual(
      (await mesBons()).map((b: { statut: string }) => b.statut),
      ['disponible', 'disponible'],
    );
  });

  test('bon : une seule fois, Mobile Money seulement, rendu si la commande est annulée', async () => {
    const bonId = await livrer(35);
    const avecBon = (autres: object = {}, qui = CLIENT) =>
      http()
        .post('/commandes')
        .set(en(qui, 'client'))
        .set('Idempotency-Key', randomUUID())
        .send({
          restaurantId: RESTAURANT,
          mode: 'emporter',
          modePaiement: 'mobile_money',
          lignes: [{ platId: NDOLE, quantite: 1 }],
          bonId,
          ...autres,
        });
    assert.equal((await avecBon({ modePaiement: 'especes' })).status, 422);
    assert.equal((await avecBon({}, AUTRE_PROPRIETAIRE)).body.code, 'BON_INVALIDE');
    const c = (await avecBon().expect(201)).body;
    assert.equal(c.reduction, 200);
    assert.equal(c.total, c.sousTotal - 200);
    assert.equal((await avecBon()).body.code, 'BON_INVALIDE');
    assert.equal((await mesBons())[0].statut, 'utilise');
    await statut(c.id, { statut: 'annulee', motif: 'Erreur' }, CLIENT, 'client').expect(200);
    assert.equal((await mesBons())[0].statut, 'disponible');
    await avecBon().expect(201);
  });
});
