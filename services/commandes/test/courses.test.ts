import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { StatutCourse } from '@resto/contracts';
import request from 'supertest';
import {
  TraitementCourses,
  type EvenementCourse,
  type EvenementReclamation,
} from '../src/livraisons/traitement-courses.js';
import { RepondeurRequetes } from '../src/nats/repondeur.js';
import {
  ADMIN,
  AUTRE_CLIENT,
  CLIENT,
  demarrer,
  en,
  NDOLE,
  PROPRIETAIRE,
  RESTAURANT,
  commandes,
  type Contexte,
} from './outils.js';

const LIVREUR = '0b000000-0000-4000-8000-000000000001';
const AUTRE_LIVREUR = '0b000000-0000-4000-8000-000000000002';
const LIVRAISON = { quartier: 'Foto', adresse: 'Carrefour Fiat', telephone: '+237690000001' };

describe('livraison par course (sprint 2)', () => {
  let ctx: Contexte;
  let courses: TraitementCourses;
  let repondeur: RepondeurRequetes;
  const http = () => request(ctx.app.getHttpServer());

  before(async () => {
    ctx = await demarrer();
    courses = ctx.app.get(TraitementCourses);
    repondeur = ctx.app.get(RepondeurRequetes);
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.vider();
    ctx.publicateur.publies = [];
  });

  const commander = async (corps: Record<string, unknown> = {}) =>
    (
      await http()
        .post('/commandes')
        .set(en(CLIENT, 'client'))
        .set('Idempotency-Key', randomUUID())
        .send({
          restaurantId: RESTAURANT,
          mode: 'livraison',
          modePaiement: 'especes',
          livraison: LIVRAISON,
          lignes: [{ platId: NDOLE, quantite: 2 }],
          ...corps,
        })
    ).body as { id: string; total: number };

  const statut = (id: string, vers: string, qui = PROPRIETAIRE, role = 'restaurateur') =>
    http().post(`/commandes/${id}/statut`).set(en(qui, role)).send({ statut: vers });

  /** Commande en livraison amenée jusqu'à `prete` par le restaurateur. */
  const commandePrete = async (corps: Record<string, unknown> = {}) => {
    const c = await commander(corps);
    if (corps.modePaiement === 'mobile_money') {
      await commandes(ctx).modifier({ _id: c.id }, { $set: { statut_paiement: 'reussi' } });
    }
    for (const s of ['acceptee', 'en_preparation', 'prete']) {
      assert.equal((await statut(c.id, s)).status, 200);
    }
    return c;
  };

  const course = (
    commandeId: string,
    nouveau: StatutCourse,
    ancien: StatutCourse | null,
    livreurId: string | undefined = LIVREUR,
    courseId = '0c000000-0000-4000-8000-000000000001',
  ): EvenementCourse => ({
    id: randomUUID(),
    sujet: 'livraisons.course.statut_change',
    version: 1,
    produitLe: new Date().toISOString(),
    donnees: {
      courseId,
      commandeId,
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      ...(livreurId ? { livreurId } : {}),
      ancien,
      nouveau,
    },
  });

  const lire = async (id: string) =>
    (await http().get(`/commandes/${id}`).set(en(CLIENT, 'client'))).body as {
      statut: string;
      statutPaiement: string;
      historique: { statut: string }[];
    };

  test('recuperee → en_route, livree → livree ; en espèces, paiement réussi', async () => {
    const c = await commandePrete();
    await courses.traiter(course(c.id, 'a_attribuer', null, undefined));
    await courses.traiter(course(c.id, 'proposee', 'a_attribuer'));
    await courses.traiter(course(c.id, 'acceptee', 'proposee'));
    assert.equal((await lire(c.id)).statut, 'prete');
    assert.equal(await courses.traiter(course(c.id, 'recuperee', 'acceptee')), 'applique');
    assert.equal((await lire(c.id)).statut, 'en_route');
    await courses.traiter(course(c.id, 'livree', 'recuperee'));
    const finale = await lire(c.id);
    assert.equal(finale.statut, 'livree');
    assert.equal(finale.statutPaiement, 'reussi');

    await ctx.outbox.vider();
    const changements = ctx.publicateur.publies
      .filter((e) => e.sujet !== 'commandes.commande.creee')
      .map((e) => [e.sujet, (e.donnees as { nouveau: string }).nouveau]);
    assert.deepEqual(changements.slice(-4), [
      ['commandes.commande.statut_change', 'en_route'],
      ['commandes.commande.statut_change', 'livree'],
      ['commandes.livraison.mesuree', undefined],
      ['commandes.commande.paiement_change', 'reussi'],
    ]);
    const enRoute = ctx.publicateur.publies.find(
      (e) => (e.donnees as { nouveau?: string }).nouveau === 'en_route',
    );
    assert.equal((enRoute!.donnees as { parUtilisateurId: string }).parUtilisateurId, LIVREUR);
  });

  test('livree sans recuperee reçu : la commande passe par en_route puis livree', async () => {
    const c = await commandePrete();
    await courses.traiter(course(c.id, 'acceptee', 'proposee'));
    await courses.traiter(course(c.id, 'livree', 'recuperee'));
    const finale = await lire(c.id);
    assert.deepEqual(finale.historique.map((h) => h.statut).slice(-3), [
      'prete',
      'en_route',
      'livree',
    ]);
  });

  test('Mobile Money déjà payé : livree ne touche pas au paiement', async () => {
    const c = await commandePrete({ modePaiement: 'mobile_money' });
    await courses.traiter(course(c.id, 'acceptee', 'proposee'));
    await ctx.outbox.vider();
    ctx.publicateur.publies = [];
    await courses.traiter(course(c.id, 'livree', 'recuperee'));
    await ctx.outbox.vider();
    assert.ok(
      !ctx.publicateur.publies.some((e) => e.sujet === 'commandes.commande.paiement_change'),
    );
    assert.equal((await lire(c.id)).statutPaiement, 'reussi');
  });

  test('un événement reçu deux fois n’est appliqué qu’une fois', async () => {
    const c = await commandePrete();
    await courses.traiter(course(c.id, 'acceptee', 'proposee'));
    const e = course(c.id, 'recuperee', 'acceptee');
    assert.equal(await courses.traiter(e), 'applique');
    assert.equal(await courses.traiter(e), 'doublon');
    assert.equal((await lire(c.id)).historique.filter((h) => h.statut === 'en_route').length, 1);
  });

  test('personne ne livre par l’API de la commande : le code de remise est obligatoire', async () => {
    const c = await commandePrete();
    const refuse = async (vers: string, qui?: string, role?: string) => {
      const r = await statut(c.id, vers, qui, role);
      assert.equal(r.status, 409, `${role} ${vers}`);
      assert.equal(r.body.details.raison, 'passer_par_la_course');
    };
    // Sans livreur attribué.
    await courses.traiter(course(c.id, 'a_attribuer', null, undefined));
    await refuse('en_route');
    // Avec un livreur.
    await courses.traiter(course(c.id, 'acceptee', 'proposee'));
    await refuse('en_route');
    await refuse('en_route', LIVREUR, 'livreur');
    await courses.traiter(course(c.id, 'recuperee', 'acceptee'));
    await refuse('livree');
    await refuse('livree', LIVREUR, 'livreur');
    await refuse('livree', ADMIN, 'admin');
    await refuse('non_remise', LIVREUR, 'livreur');
    assert.equal((await lire(c.id)).statut, 'en_route');
    assert.equal((await statut(c.id, 'livree', AUTRE_LIVREUR, 'livreur')).status, 404);
  });

  /** Livraison close sans code ; renvoie la commande. */
  const nonRemise = async (donnees: Partial<EvenementCourse['donnees']> = {}, corps = {}) => {
    const c = await commandePrete(corps);
    await courses.traiter(course(c.id, 'recuperee', 'acceptee'));
    const e = course(c.id, 'non_remise', 'recuperee');
    Object.assign(e.donnees, { probleme: 'client_absent', especesEncaissees: 0, ...donnees });
    await courses.traiter(e);
    return c;
  };

  test('non_remise : commande close, paiement en espèces compté seulement si tout est encaissé', async () => {
    const absent = await lire((await nonRemise()).id);
    assert.equal(absent.statut, 'non_remise');
    assert.equal(absent.statutPaiement, 'a_encaisser');
    const pris = await lire(
      (await nonRemise({ probleme: 'repas_pris', especesEncaissees: 1_000_000 })).id,
    );
    assert.equal(pris.statutPaiement, 'reussi');
    assert.deepEqual(await repondeur.enCours({ utilisateurId: CLIENT, restaurantIds: [] }), {
      enCours: 0,
    });
  });

  test('après 2 livraisons non remises, plus d’espèces ; après 3, plus de commande ; l’admin peut annuler', async () => {
    const essai = (modePaiement: string) =>
      http()
        .post('/commandes')
        .set(en(CLIENT, 'client'))
        .set('Idempotency-Key', randomUUID())
        .send({
          restaurantId: RESTAURANT,
          mode: 'livraison',
          modePaiement,
          livraison: LIVRAISON,
          lignes: [{ platId: NDOLE, quantite: 1 }],
        });
    await nonRemise();
    assert.equal((await essai('especes')).status, 201);
    await nonRemise();
    const refus = await essai('especes');
    assert.equal(refus.status, 403);
    assert.equal(refus.body.code, 'ESPECES_REFUSEES');
    assert.equal((await essai('mobile_money')).status, 201);
    const troisieme = await nonRemise({}, { modePaiement: 'mobile_money' });
    assert.equal((await essai('mobile_money')).body.code, 'CLIENT_BLOQUE');

    const reclamation = (annulerSignalement: boolean): EvenementReclamation => ({
      id: randomUUID(),
      sujet: 'livraisons.reclamation.tranchee',
      version: 1,
      produitLe: new Date().toISOString(),
      donnees: {
        reclamationId: randomUUID(),
        courseId: randomUUID(),
        commandeId: troisieme.id,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        adminId: ADMIN,
        decision: annulerSignalement ? 'acceptee' : 'refusee',
        annulerSignalement,
        rembourser: false,
      },
    });
    assert.equal(await courses.traiterReclamation(reclamation(false)), 'ignore');
    assert.equal((await essai('mobile_money')).body.code, 'CLIENT_BLOQUE');
    assert.equal(await courses.traiterReclamation(reclamation(true)), 'applique');
    assert.equal((await essai('mobile_money')).status, 201);
  });

  test('course rendue (a_attribuer) : le livreur n’est plus rattaché', async () => {
    const c = await commandePrete();
    await courses.traiter(course(c.id, 'acceptee', 'proposee'));
    await courses.traiter(course(c.id, 'a_attribuer', 'acceptee'));
    assert.equal((await statut(c.id, 'en_route', LIVREUR, 'livreur')).status, 404);
  });

  test('commandes.commande.livraison : adresse et somme à encaisser', async () => {
    const especes = await commander();
    assert.deepEqual(await repondeur.livraison({ commandeId: especes.id }), {
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'livraison',
      statut: 'recue',
      aEncaisser: especes.total,
      livraison: LIVRAISON,
    });
    const mm = await commander({ modePaiement: 'mobile_money' });
    assert.equal(
      ((await repondeur.livraison({ commandeId: mm.id })) as { aEncaisser: number }).aEncaisser,
      0,
    );
    const surPlace = await commander({ mode: 'sur_place', livraison: undefined });
    assert.deepEqual(await repondeur.livraison({ commandeId: surPlace.id }), {
      erreur: { code: 'MODE_NON_LIVRAISON' },
    });
    assert.deepEqual(await repondeur.livraison({ commandeId: randomUUID() }), {
      erreur: { code: 'COMMANDE_INTROUVABLE' },
    });
  });

  test('commandes.client.a_commande : seulement une commande livree ou servie', async () => {
    const q = { clientId: CLIENT, restaurantId: RESTAURANT };
    const c = await commandePrete();
    assert.deepEqual(await repondeur.aCommande(q), { commandeTerminee: false });
    await courses.traiter(course(c.id, 'acceptee', 'proposee'));
    await courses.traiter(course(c.id, 'livree', 'recuperee'));
    assert.deepEqual(await repondeur.aCommande(q), { commandeTerminee: true, commandeId: c.id });
    assert.deepEqual(await repondeur.aCommande({ ...q, clientId: AUTRE_CLIENT }), {
      commandeTerminee: false,
    });
    assert.deepEqual(await repondeur.aCommande({ clientId: 'x' }), {
      erreur: { code: 'VALIDATION' },
    });
  });
});
