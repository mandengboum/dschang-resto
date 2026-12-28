import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import {
  ADMIN,
  AUTRE_CLIENT,
  AUTRE_RESTAURANT,
  CLIENT,
  CONFIG,
  CONTACT,
  demarrer,
  en,
  horloge,
  MAINTENANT,
  evenementPaiement,
  payer,
  PROPRIETAIRE,
  RESTAURANT,
  STANDARD,
  VIP,
  type Contexte,
} from './outils.js';
import { ReservationsService } from '../src/reservations/reservations.service.js';

const VENDREDI = '2026-12-18';

describe('API Réservations', () => {
  let ctx: Contexte;
  const http = () => request(ctx.app.getHttpServer());

  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.pool.query(
      'TRUNCATE reservations, occupation_creneaux, historique_statuts, outbox RESTART IDENTITY CASCADE',
    );
    ctx.publicateur.publies = [];
    horloge.maintenant = MAINTENANT;
    ctx.restaurants.configs.set(RESTAURANT, CONFIG);
  });

  const reserver = (corps: Record<string, unknown>, cle = randomUUID(), qui = CLIENT) =>
    http()
      .post('/reservations')
      .set(en(qui, 'client'))
      .set('Idempotency-Key', cle)
      .send({
        restaurantId: RESTAURANT,
        date: VENDREDI,
        heure: '19:00',
        personnes: 2,
        ...CONTACT,
        ...corps,
      });

  /** Réservation demandée puis payée. */
  const reserverPayee = async (corps: Record<string, unknown> = {}, qui = CLIENT) => {
    const r = await reserver(corps, randomUUID(), qui);
    assert.equal(await payer(ctx, r.body.id), 'applique');
    return r;
  };

  describe('créneaux', () => {
    test('liste les créneaux de la date avec les places restantes', async () => {
      const res = await http().get(`/restaurants/${RESTAURANT}/creneaux?date=${VENDREDI}`);
      assert.equal(res.status, 200);
      assert.deepEqual(
        res.body.map((c: { heure: string }) => c.heure),
        ['11:00', '12:00', '13:00', '14:00', '18:00', '19:00', '20:00', '21:00'],
      );
      assert.ok(res.body.every((c: { placesRestantes: number }) => c.placesRestantes === 10));
    });

    test('places restantes = places − personnes des réservations demandee ou confirmee', async () => {
      const a = await reserverPayee({ personnes: 4 });
      const b = await reserverPayee({ personnes: 3 });
      await reserver({ personnes: 2 }); // reste demandee
      await http()
        .post(`/reservations/${a.body.id}/statut`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'confirmee' });
      await http()
        .post(`/reservations/${b.body.id}/statut`)
        .set(en(CLIENT, 'client'))
        .send({ statut: 'annulee' });

      const res = await http().get(
        `/restaurants/${RESTAURANT}/creneaux?date=${VENDREDI}&personnes=1`,
      );
      const c19 = res.body.find((c: { heure: string }) => c.heure === '19:00');
      assert.equal(c19.placesRestantes, 10 - 4 - 2, 'l’annulée ne compte plus');

      // Une réservation honorée ou absente ne compte plus non plus (créneau commencé : 19 h 30 vendredi).
      horloge.maintenant = new Date('2026-12-18T18:30:00Z');
      await http()
        .post(`/reservations/${a.body.id}/statut`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'honoree' });
      const { rows } = await ctx.base.pool.query(
        "SELECT places_prises FROM occupation_creneaux WHERE heure = '19:00'",
      );
      assert.equal(rows[0].places_prises, 2);
    });

    test('filtre les créneaux sans assez de places pour `personnes`', async () => {
      await reserver({ personnes: 9 });
      const res = await http().get(
        `/restaurants/${RESTAURANT}/creneaux?date=${VENDREDI}&personnes=2`,
      );
      assert.ok(!res.body.some((c: { heure: string }) => c.heure === '19:00'));
    });

    test('aujourd’hui : les créneaux commencés ne sont plus proposés ; date passée : liste vide', async () => {
      const auj = await http().get(`/restaurants/${RESTAURANT}/creneaux?date=2026-12-16`);
      assert.equal(auj.body[0].heure, '11:00', 'il est 10 h à Dschang');
      const hier = await http().get(`/restaurants/${RESTAURANT}/creneaux?date=2026-12-15`);
      assert.deepEqual(hier.body, []);
    });

    test('erreurs : restaurant inconnu 404, réservations fermées 409, date invalide 400', async () => {
      const inconnu = await http().get(
        `/restaurants/${AUTRE_RESTAURANT}/creneaux?date=${VENDREDI}`,
      );
      assert.equal(inconnu.status, 404);
      assert.equal(inconnu.body.code, 'RESTAURANT_INTROUVABLE');

      ctx.restaurants.configs.set(RESTAURANT, { ...CONFIG, actif: false });
      const ferme = await http().get(`/restaurants/${RESTAURANT}/creneaux?date=${VENDREDI}`);
      assert.equal(ferme.status, 409);
      assert.equal(ferme.body.code, 'RESERVATIONS_FERMEES');

      ctx.restaurants.configs.set(RESTAURANT, { ...CONFIG, statut: 'autre' });
      assert.equal(
        (await http().get(`/restaurants/${RESTAURANT}/creneaux?date=${VENDREDI}`)).body.code,
        'RESERVATIONS_FERMEES',
      );

      const mauvaise = await http().get(`/restaurants/${RESTAURANT}/creneaux?date=2026-02-30`);
      assert.equal(mauvaise.status, 400);
      assert.equal(mauvaise.body.code, 'VALIDATION');
    });
  });

  describe('réserver', () => {
    test('crée une réservation demandee à payer, annoncée au restaurant une fois payée', async () => {
      const res = await reserver({ note: 'Anniversaire' });
      assert.equal(res.status, 201);
      assert.equal(res.body.statut, 'demandee');
      assert.equal(res.body.restaurantNom, CONFIG.nom);
      assert.equal(res.body.clientId, CLIENT);
      assert.equal(res.body.note, 'Anniversaire');
      assert.equal(res.body.clientNom, CONTACT.clientNom);
      assert.equal(res.body.clientTelephone, CONTACT.clientTelephone);

      assert.equal(res.body.prix, 500);
      assert.equal(res.body.commission, 200);
      assert.equal(res.body.typeTable, 'Standard');
      assert.equal(res.body.statutPaiement, 'en_attente');
      assert.equal(res.body.payerAvant, '2026-12-16T09:30:00.000Z');

      assert.equal(await ctx.outbox.vider(), 0, 'pas encore payée : rien pour le restaurant');
      await payer(ctx, res.body.id);
      assert.equal(await ctx.outbox.vider(), 1);
      const [evt] = ctx.publicateur.publies;
      assert.equal(evt!.sujet, 'reservations.reservation.creee');
      assert.deepEqual(evt!.donnees, {
        reservationId: res.body.id,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        date: VENDREDI,
        heure: '19:00',
        personnes: 2,
        typeTable: 'Standard',
        prix: 500,
        commission: 200,
      });
      assert.equal(await ctx.outbox.vider(), 0, 'publié une seule fois');
    });

    test('Idempotency-Key : obligatoire, rejoue la même réponse, refuse un autre corps', async () => {
      const sans = await http().post('/reservations').set(en(CLIENT, 'client')).send({});
      assert.equal(sans.status, 400);
      assert.equal(sans.body.code, 'IDEMPOTENCY_KEY_REQUISE');

      const cle = randomUUID();
      const premiere = await reserver({}, cle);
      const seconde = await reserver({}, cle);
      assert.equal(seconde.status, 201);
      assert.equal(seconde.body.id, premiere.body.id);
      const { rows } = await ctx.base.pool.query('SELECT count(*)::int AS n FROM reservations');
      assert.equal(rows[0].n, 1);

      const autre = await reserver({ personnes: 3 }, cle);
      assert.equal(autre.status, 409);
      assert.equal(autre.body.code, 'IDEMPOTENCE_CONFLIT');

      // La clé est propre à l'utilisateur.
      const autreClient = await reserver({}, cle, AUTRE_CLIENT);
      assert.equal(autreClient.status, 201);
      assert.notEqual(autreClient.body.id, premiere.body.id);
    });

    test('une erreur métier est rejouée à l’identique avec la même clé', async () => {
      const cle = randomUUID();
      const a = await reserver({ heure: '19:30' }, cle);
      const b = await reserver({ heure: '19:30' }, cle).set('Accept-Language', 'en');
      assert.equal(a.status, 422);
      assert.equal(b.status, 422);
      assert.equal(b.body.code, 'CRENEAU_INVALIDE');
      assert.match(b.body.message, /time slot/);
    });

    test('pas de réservation dans le passé ni hors grille', async () => {
      const hier = await reserver({ date: '2026-12-15' });
      assert.equal(hier.status, 422);
      assert.equal(hier.body.code, 'DATE_PASSEE');

      // Il est 10 h : 11 h est encore possible aujourd'hui, mais pas un créneau déjà commencé.
      assert.equal((await reserver({ date: '2026-12-16', heure: '11:00' })).status, 201);

      const horsGrille = await reserver({ heure: '16:00' });
      assert.equal(horsGrille.status, 422);
      assert.equal(horsGrille.body.code, 'CRENEAU_INVALIDE');
      assert.ok(Array.isArray(horsGrille.body.details.creneaux));
    });

    test('créneau complet : 409 CRENEAU_COMPLET', async () => {
      assert.equal((await reserver({ personnes: 8 })).status, 201);
      const trop = await reserver({ personnes: 3 });
      assert.equal(trop.status, 409);
      assert.equal(trop.body.code, 'CRENEAU_COMPLET');
      assert.equal(
        (await reserver({ personnes: 2 })).status,
        201,
        'il restait exactement 2 places',
      );
      assert.equal(
        (await reserver({ personnes: 11, heure: '20:00' })).body.code,
        'CRENEAU_COMPLET',
      );
    });

    test('réservations fermées, validation, authentification et rôle', async () => {
      ctx.restaurants.configs.set(RESTAURANT, { ...CONFIG, actif: false });
      assert.equal((await reserver({})).body.code, 'RESERVATIONS_FERMEES');
      ctx.restaurants.configs.set(RESTAURANT, CONFIG);

      const invalide = await reserver({ personnes: 0, heure: '7h' });
      assert.equal(invalide.status, 400);
      assert.deepEqual(Object.keys(invalide.body.details.champs).sort(), ['heure', 'personnes']);

      const anonyme = await http()
        .post('/reservations')
        .set('Idempotency-Key', randomUUID())
        .send({});
      assert.equal(anonyme.status, 401);
      assert.equal(anonyme.body.code, 'NON_AUTHENTIFIE');

      const resto = await http()
        .post('/reservations')
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .set('Idempotency-Key', randomUUID())
        .send({
          restaurantId: RESTAURANT,
          date: VENDREDI,
          heure: '19:00',
          personnes: 2,
          ...CONTACT,
        });
      assert.equal(resto.status, 403);
      assert.equal(resto.body.code, 'ROLE_REQUIS');
    });
  });

  describe('informations des deux côtés', () => {
    test('nom et téléphone obligatoires', async () => {
      const r = await reserver({ clientNom: ' ', clientTelephone: '690000001' });
      assert.equal(r.status, 400);
      assert.deepEqual(Object.keys(r.body.details.champs), ['clientNom', 'clientTelephone']);
    });

    test('le restaurant voit le contact et répond avec une table et un message, que le client voit', async () => {
      const { body } = await reserverPayee();
      const liste = await http()
        .get(`/restaurants/${RESTAURANT}/reservations?date=${VENDREDI}`)
        .set(en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(liste.body[0].clientTelephone, CONTACT.clientTelephone);
      const trop = await http()
        .post(`/reservations/${body.id}/statut`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'confirmee', table: 'x'.repeat(31) });
      assert.equal(trop.status, 400);
      await http()
        .post(`/reservations/${body.id}/statut`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'confirmee', table: 'Terrasse 4', message: 'À vendredi !' })
        .expect(200);
      const lu = async () => (await http().get('/reservations').set(en(CLIENT, 'client'))).body[0];
      assert.equal((await lu()).table, 'Terrasse 4');
      assert.equal((await lu()).messageRestaurant, 'À vendredi !');
      // Le client annule : il ne peut pas réécrire la réponse du restaurant.
      await http()
        .post(`/reservations/${body.id}/statut`)
        .set(en(CLIENT, 'client'))
        .send({ statut: 'annulee', message: 'autre' })
        .expect(200);
      assert.equal((await lu()).messageRestaurant, 'À vendredi !');
      assert.equal((await lu()).table, 'Terrasse 4');
    });
  });

  describe('compte supprimé', () => {
    const supprime = (utilisateurId: string, restaurantIds: string[] = []) => ({
      id: randomUUID(),
      sujet: 'comptes.utilisateur.supprime' as const,
      version: 1 as const,
      produitLe: MAINTENANT.toISOString(),
      donnees: { utilisateurId, restaurantIds },
    });

    test('client : réservation à venir annulée, places rendues, contact et note effacés', async () => {
      await reserver({ note: 'Allergie', personnes: 6 });
      const autre = await reserver({ personnes: 2 }, randomUUID(), AUTRE_CLIENT);
      const service = ctx.app.get(ReservationsService);
      const e = supprime(CLIENT);
      assert.equal(await service.surCompteSupprime(e), 'applique');
      assert.equal(await service.surCompteSupprime(e), 'doublon');
      const { rows } = await ctx.base.pool.query(
        `SELECT statut, contact_nom, contact_telephone, note FROM reservations WHERE client_id = $1`,
        [CLIENT],
      );
      assert.deepEqual(rows, [
        { statut: 'annulee', contact_nom: null, contact_telephone: null, note: null },
      ]);
      const occupation = await ctx.base.pool.query('SELECT places_prises FROM occupation_creneaux');
      assert.equal(occupation.rows[0].places_prises, 2);
      const liste = await http().get('/reservations').set(en(AUTRE_CLIENT, 'client'));
      assert.equal(liste.body[0].id, autre.body.id);
      assert.equal(liste.body[0].statut, 'demandee');
    });

    test('restaurateur : ses clients voient leur réservation annulée et sont prévenus', async () => {
      await reserverPayee();
      await ctx.outbox.vider();
      ctx.publicateur.publies = [];
      const service = ctx.app.get(ReservationsService);
      await service.surCompteSupprime(supprime(PROPRIETAIRE, [RESTAURANT]));
      const liste = await http().get('/reservations').set(en(CLIENT, 'client'));
      assert.equal(liste.body[0].statut, 'annulee');
      assert.equal(liste.body[0].clientNom, CONTACT.clientNom);
      await ctx.outbox.vider();
      assert.deepEqual(
        ctx.publicateur.publies.map((e) => e.sujet),
        ['reservations.reservation.statut_change', 'reservations.reservation.a_rembourser'],
      );
    });
  });

  describe('types de table et tranches du restaurant', () => {
    const DEUX_TYPES = {
      ...CONFIG,
      typesTable: [
        { id: STANDARD, nom: 'Standard', prix: 500, places: 10 },
        { id: VIP, nom: 'VIP', prix: 2000, places: 4 },
      ],
      tranches: [
        { jours: [5], debut: '19:00', fin: '21:30' },
        { jours: [5, 6], debut: '12:00', fin: '14:00' },
      ],
    };
    beforeEach(() => void ctx.restaurants.configs.set(RESTAURANT, DEUX_TYPES));

    test('seules les tranches du restaurant sont proposées, avec les places de chaque type', async () => {
      await reserver({ typeTableId: VIP, personnes: 3 });
      const res = await http().get(`/restaurants/${RESTAURANT}/creneaux?date=${VENDREDI}`);
      assert.deepEqual(
        res.body.map((c: { heure: string; fin: string }) => [c.heure, c.fin]),
        [
          ['12:00', '14:00'],
          ['19:00', '21:30'],
        ],
      );
      assert.deepEqual(
        res.body[1].typesTable.map((t: { placesRestantes: number }) => t.placesRestantes),
        [10, 1],
      );
      assert.equal(
        (await reserver({ heure: '20:00', typeTableId: VIP })).body.code,
        'CRENEAU_INVALIDE',
      );
      const dimanche = await http().get(`/restaurants/${RESTAURANT}/creneaux?date=2026-12-20`);
      assert.deepEqual(dimanche.body, []);
    });

    test('le prix est celui du type, quel que soit le nombre de places ; chaque type a ses places', async () => {
      const deux = await reserver({ typeTableId: VIP, personnes: 1 });
      const trois = await reserver({ typeTableId: VIP, personnes: 3 });
      assert.deepEqual([deux.body.prix, trois.body.prix], [2000, 2000]);
      assert.equal(trois.body.typeTable, 'VIP');
      assert.equal(trois.body.commission, 200);
      assert.equal(
        (await reserver({ typeTableId: VIP, personnes: 1 })).body.code,
        'CRENEAU_COMPLET',
      );
      assert.equal((await reserver({ typeTableId: STANDARD })).status, 201);
    });

    test('type à préciser quand il y en a plusieurs, et connu du restaurant', async () => {
      assert.equal((await reserver({})).body.code, 'TYPE_TABLE_INVALIDE');
      assert.equal((await reserver({ typeTableId: randomUUID() })).status, 422);
    });
  });

  describe('paiement et remboursement', () => {
    const service = () => ctx.app.get(ReservationsService);
    const statut = (id: string, s: string, entetes: Record<string, string>) =>
      http().post(`/reservations/${id}/statut`).set(entetes).send({ statut: s });
    const publies = async () => {
      ctx.publicateur.publies = [];
      await ctx.outbox.vider();
      return ctx.publicateur.publies;
    };
    const A_REMBOURSER = 'reservations.reservation.a_rembourser';
    const mienne = async () =>
      (await http().get('/reservations').set(en(CLIENT, 'client'))).body[0];

    test('non payée : invisible du restaurant, impossible à confirmer', async () => {
      const { body: r } = await reserver({});
      const liste = () =>
        http().get(`/restaurants/${RESTAURANT}/reservations`).set(en(PROPRIETAIRE, 'restaurateur'));
      assert.deepEqual((await liste()).body, []);
      const conf = await statut(r.id, 'confirmee', en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(conf.status, 409);
      assert.equal(conf.body.code, 'PAIEMENT_EN_ATTENTE');
      await payer(ctx, r.id);
      assert.equal((await liste()).body.length, 1);
    });

    test('annulée par le client : pas de remboursement', async () => {
      const { body: r } = await reserverPayee();
      await statut(r.id, 'annulee', en(CLIENT, 'client')).expect(200);
      const e = await publies();
      assert.ok(!e.some((x) => x.sujet === A_REMBOURSER));
      assert.equal((await mienne()).statutPaiement, 'reussi');
    });

    for (const [vers, dabord] of [
      ['refusee', null],
      ['annulee', 'confirmee'],
    ] as const) {
      test(`${vers} par le restaurant : remboursement du prix entier`, async () => {
        const { body: r } = await reserverPayee();
        if (dabord) await statut(r.id, dabord, en(PROPRIETAIRE, 'restaurateur')).expect(200);
        await statut(r.id, vers, en(PROPRIETAIRE, 'restaurateur')).expect(200);
        const e = await publies();
        assert.deepEqual(
          e.filter((x) => x.sujet === A_REMBOURSER).map((x) => x.donnees),
          [{ reservationId: r.id, restaurantId: RESTAURANT, clientId: CLIENT, montant: 500 }],
        );
        const change = e.filter((x) => x.sujet === 'reservations.reservation.statut_change').at(-1);
        assert.equal((change!.donnees as { rembourse?: boolean }).rembourse, true);
        await service().surPaiement(evenementPaiement('rembourse', r.id));
        assert.equal((await mienne()).statutPaiement, 'rembourse');
      });
    }

    test('échec puis nouvel essai ; un échec en retard n’écrase pas un paiement réussi', async () => {
      const { body: r } = await reserver({});
      await service().surPaiement(evenementPaiement('echoue', r.id));
      assert.equal((await mienne()).statutPaiement, 'echoue');
      assert.deepEqual(await service().montant(r.id, CLIENT), { total: 500, payable: true });
      const reussi = evenementPaiement('reussi', r.id);
      assert.equal(await service().surPaiement(reussi), 'applique');
      assert.equal(await service().surPaiement(reussi), 'doublon');
      assert.equal(await service().surPaiement(evenementPaiement('echoue', r.id)), 'ignore');
      assert.deepEqual(await service().montant(r.id, CLIENT), { total: 500, payable: false });
      assert.equal(await service().montant(r.id, AUTRE_CLIENT), null);
      assert.equal((await publies()).length, 1);
    });

    test('non payée après 30 min : places libérées ; un paiement tardif est rendu', async () => {
      const { body: r } = await reserver({ personnes: 10 });
      assert.equal(await service().cloreSansSuite(), 0);
      horloge.maintenant = new Date(MAINTENANT.getTime() + 31 * 60_000);
      assert.equal((await service().montant(r.id, CLIENT))!.payable, false);
      assert.equal(await service().cloreSansSuite(), 1);
      assert.equal((await mienne()).statut, 'annulee');
      assert.deepEqual(await publies(), []);
      assert.equal((await reserver({ personnes: 10 }, randomUUID(), AUTRE_CLIENT)).status, 201);

      await payer(ctx, r.id);
      assert.deepEqual(
        (await publies()).map((e) => e.sujet),
        [A_REMBOURSER],
      );
    });

    test('payée mais jamais confirmée : refusée et remboursée 2 h après le début', async () => {
      await reserverPayee();
      horloge.maintenant = new Date('2026-12-18T19:59:00Z'); // 20 h 59 à Dschang, créneau de 19 h
      assert.equal(await service().cloreSansSuite(), 0);
      horloge.maintenant = new Date('2026-12-18T20:01:00Z');
      assert.equal(await service().cloreSansSuite(), 1);
      assert.equal((await mienne()).statut, 'refusee');
      assert.ok((await publies()).some((e) => e.sujet === A_REMBOURSER));
    });

    test('réservation gratuite d’avant : toujours gérable, jamais remboursée', async () => {
      const { body: r } = await reserver({});
      await ctx.base.pool.query(
        'UPDATE reservations SET prix = 0, commission = 0, statut_paiement = NULL, payer_avant = NULL',
      );
      await statut(r.id, 'confirmee', en(PROPRIETAIRE, 'restaurateur')).expect(200);
      await statut(r.id, 'annulee', en(PROPRIETAIRE, 'restaurateur')).expect(200);
      assert.ok(!(await publies()).some((e) => e.sujet === A_REMBOURSER));
    });
  });

  describe('statuts', () => {
    const statut = (id: string, s: string, entetes: Record<string, string>) =>
      http().post(`/reservations/${id}/statut`).set(entetes).send({ statut: s });

    test('le restaurateur confirme puis marque honorée ; un événement par changement', async () => {
      const { body: r } = await reserverPayee();
      const conf = await statut(r.id, 'confirmee', en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(conf.status, 200);
      assert.equal(conf.body.statut, 'confirmee');

      // Avant le début du créneau : ni honorée ni absent.
      for (const s of ['honoree', 'absent']) {
        const tot = await statut(r.id, s, en(PROPRIETAIRE, 'restaurateur'));
        assert.equal(tot.status, 422);
        assert.equal(tot.body.code, 'CRENEAU_NON_COMMENCE');
      }
      horloge.maintenant = new Date('2026-12-18T18:00:00Z'); // 19 h pile à Dschang
      assert.equal(
        (await statut(r.id, 'honoree', en(PROPRIETAIRE, 'restaurateur'))).body.statut,
        'honoree',
      );

      await ctx.outbox.vider();
      assert.deepEqual(
        ctx.publicateur.publies.map((e) => e.sujet),
        [
          'reservations.reservation.creee',
          'reservations.reservation.statut_change',
          'reservations.reservation.statut_change',
        ],
      );
      assert.deepEqual(ctx.publicateur.publies[1]!.donnees, {
        reservationId: r.id,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        ancien: 'demandee',
        nouveau: 'confirmee',
        parUtilisateurId: PROPRIETAIRE,
      });
      const { rows } = await ctx.base.pool.query(
        'SELECT count(*)::int AS n FROM historique_statuts WHERE reservation_id = $1',
        [r.id],
      );
      assert.equal(rows[0].n, 3);
    });

    test('transition hors TRANSITIONS_RESERVATION : 409 TRANSITION_INTERDITE', async () => {
      const { body: r } = await reserverPayee();
      const res = await statut(r.id, 'honoree', en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(res.status, 409);
      assert.equal(res.body.code, 'TRANSITION_INTERDITE');
      assert.deepEqual(res.body.details, { de: 'demandee', vers: 'honoree' });
      await statut(r.id, 'refusee', en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(
        (await statut(r.id, 'confirmee', en(PROPRIETAIRE, 'restaurateur'))).body.code,
        'TRANSITION_INTERDITE',
      );
    });

    test('le client annule la sienne, mais ne confirme pas ; un autre client ne la voit pas', async () => {
      const { body: r } = await reserverPayee();
      const conf = await statut(r.id, 'confirmee', en(CLIENT, 'client'));
      assert.equal(conf.status, 403);
      assert.equal(conf.body.code, 'ROLE_REQUIS');

      const autre = await statut(r.id, 'annulee', en(AUTRE_CLIENT, 'client'));
      assert.equal(autre.status, 404);
      assert.equal(autre.body.code, 'RESERVATION_INTROUVABLE');

      assert.equal((await statut(r.id, 'annulee', en(CLIENT, 'client'))).body.statut, 'annulee');
    });

    test('un restaurateur qui ne gère pas le restaurant : 403 NON_PROPRIETAIRE ; l’admin passe', async () => {
      const { body: r } = await reserverPayee();
      const intrus = await statut(r.id, 'confirmee', en(AUTRE_CLIENT, 'restaurateur'));
      assert.equal(intrus.status, 403);
      assert.equal(intrus.body.code, 'NON_PROPRIETAIRE');
      assert.equal((await statut(r.id, 'confirmee', en(ADMIN, 'admin'))).status, 200);
    });

    test('réservation inconnue 404, statut invalide 400', async () => {
      assert.equal(
        (await statut(randomUUID(), 'annulee', en(CLIENT, 'client'))).body.code,
        'RESERVATION_INTROUVABLE',
      );
      assert.equal((await statut('pas-un-uuid', 'annulee', en(CLIENT, 'client'))).status, 404);
      const { body: r } = await reserverPayee();
      assert.equal((await statut(r.id, 'perdue', en(CLIENT, 'client'))).body.code, 'VALIDATION');
    });
  });

  describe('listes', () => {
    test('le client voit ses réservations, et seulement les siennes', async () => {
      await reserver({ heure: '12:00' });
      await reserver({ heure: '19:00', date: '2026-12-19' });
      await reserver({}, randomUUID(), AUTRE_CLIENT);
      const res = await http().get('/reservations').set(en(CLIENT, 'client'));
      assert.equal(res.status, 200);
      assert.deepEqual(
        res.body.map((r: { date: string; heure: string }) => `${r.date} ${r.heure}`),
        ['2026-12-19 19:00', '2026-12-18 12:00'],
      );
      assert.equal((await http().get('/reservations')).status, 401);
    });

    test('le restaurateur voit celles de son restaurant, filtrables par date', async () => {
      await reserverPayee({ heure: '20:00' });
      await reserverPayee({ heure: '12:00' });
      await reserverPayee({ date: '2026-12-19' }, AUTRE_CLIENT);
      const tout = await http()
        .get(`/restaurants/${RESTAURANT}/reservations`)
        .set(en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(tout.body.length, 3);
      const jour = await http()
        .get(`/restaurants/${RESTAURANT}/reservations?date=${VENDREDI}`)
        .set(en(PROPRIETAIRE, 'restaurateur'));
      assert.deepEqual(
        jour.body.map((r: { heure: string }) => r.heure),
        ['12:00', '20:00'],
      );

      const client = await http()
        .get(`/restaurants/${RESTAURANT}/reservations`)
        .set(en(CLIENT, 'client'));
      assert.equal(client.body.code, 'ROLE_REQUIS');
      const intrus = await http()
        .get(`/restaurants/${RESTAURANT}/reservations`)
        .set(en(AUTRE_CLIENT, 'restaurateur'));
      assert.equal(intrus.body.code, 'NON_PROPRIETAIRE');
      assert.equal(
        (await http().get(`/restaurants/${RESTAURANT}/reservations`).set(en(ADMIN, 'admin')))
          .status,
        200,
      );
    });
  });
});
