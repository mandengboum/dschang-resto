import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import {
  ADMIN,
  AUTRE_CLIENT,
  AUTRE_PROPRIETAIRE,
  AUTRE_RESTAURANT,
  carte,
  CLIENT,
  demarrer,
  en,
  EPUISE,
  JUS_FOLERE,
  NDOLE,
  POULET_DG,
  PROPRIETAIRE,
  RESTAURANT,
  VIDER,
  type Contexte,
} from './outils.js';

const LIVRAISON = {
  quartier: 'Foto',
  adresse: 'Derrière la pharmacie',
  telephone: '+237690000001',
};

describe('API Commandes', () => {
  let ctx: Contexte;
  const http = () => request(ctx.app.getHttpServer());

  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.pool.query(VIDER);
    ctx.publicateur.publies = [];
    ctx.restaurants.cartes.set(RESTAURANT, carte());
  });

  const commander = (corps: Record<string, unknown> = {}, cle = randomUUID(), qui = CLIENT) =>
    http()
      .post('/commandes')
      .set(en(qui, 'client'))
      .set('Idempotency-Key', cle)
      .send({
        restaurantId: RESTAURANT,
        mode: 'emporter',
        modePaiement: 'especes',
        lignes: [
          { platId: NDOLE, quantite: 2 },
          { platId: JUS_FOLERE, quantite: 1 },
        ],
        ...corps,
      });

  const statut = (
    id: string,
    corps: Record<string, unknown>,
    qui = PROPRIETAIRE,
    ...roles: string[]
  ) =>
    http()
      .post(`/commandes/${id}/statut`)
      .set(en(qui, ...(roles.length ? roles : ['restaurateur'])))
      .send(corps);

  describe('passer une commande', () => {
    test('201 : prix relus côté serveur et figés, numéro lisible, statuts initiaux', async () => {
      const res = await commander({
        // Un prix envoyé par l'app est ignoré.
        lignes: [{ platId: NDOLE, quantite: 2, prixUnitaire: 1, note: 'piment à part' }],
      });
      assert.equal(res.status, 201, JSON.stringify(res.body));
      const c = res.body;
      assert.equal(c.numero, 'DR-0001');
      assert.equal(c.restaurantNom, 'Chez Mama Dschang');
      assert.equal(c.clientId, CLIENT);
      assert.equal(c.statut, 'recue');
      assert.equal(c.statutPaiement, 'a_encaisser');
      assert.deepEqual(c.lignes, [
        {
          platId: NDOLE,
          nom: 'Ndolé crevettes',
          prixUnitaire: 2500,
          quantite: 2,
          note: 'piment à part',
        },
      ]);
      assert.equal(c.sousTotal, 5000);
      assert.equal(c.fraisLivraison, 0);
      assert.equal(c.total, 5000);
      assert.equal(c.commission, undefined, 'la commission n’est pas exposée au client');
      assert.equal(c.historique.length, 1);
      assert.equal(c.historique[0].statut, 'recue');
      assert.deepEqual(ctx.restaurants.derniereVerification, {
        restaurantId: RESTAURANT,
        platIds: [NDOLE],
      });
    });

    test('le prix figé ne change pas si la carte change ensuite', async () => {
      const { body } = await commander();
      const nouvelle = carte();
      nouvelle.plats[0]!.prix = 9999;
      ctx.restaurants.cartes.set(RESTAURANT, nouvelle);
      const relue = await http().get(`/commandes/${body.id}`).set(en(CLIENT, 'client'));
      assert.equal(relue.body.lignes[0].prixUnitaire, 2500);
      assert.equal(relue.body.total, 5500);
    });

    test('livraison : frais ajoutés, adresse conservée ; Mobile Money en attente de paiement', async () => {
      const res = await commander({
        mode: 'livraison',
        modePaiement: 'mobile_money',
        livraison: LIVRAISON,
      });
      assert.equal(res.status, 201, JSON.stringify(res.body));
      assert.equal(res.body.fraisLivraison, 500);
      assert.equal(res.body.total, 6000);
      assert.equal(res.body.statutPaiement, 'en_attente');
      assert.deepEqual(res.body.livraison, LIVRAISON);
    });

    test('sur place : numéro de table conservé', async () => {
      const res = await commander({ mode: 'sur_place', table: '7' });
      assert.equal(res.status, 201);
      assert.equal(res.body.table, '7');
    });

    test('numéros consécutifs par restaurant', async () => {
      const a = await commander();
      const b = await commander();
      ctx.restaurants.cartes.set(AUTRE_RESTAURANT, carte());
      const c = await commander({ restaurantId: AUTRE_RESTAURANT });
      assert.deepEqual(
        [a.body.numero, b.body.numero, c.body.numero],
        ['DR-0001', 'DR-0002', 'DR-0001'],
      );
    });

    test('numéros uniques sous concurrence', async () => {
      const res = await Promise.all(Array.from({ length: 8 }, () => commander()));
      assert.ok(res.every((r) => r.status === 201));
      const numeros = new Set(res.map((r) => r.body.numero));
      assert.equal(numeros.size, 8);
    });

    test('événement commandes.commande.creee écrit dans l’outbox puis publié', async () => {
      const res = await commander({ mode: 'livraison', livraison: LIVRAISON });
      assert.equal(ctx.publicateur.publies.length, 0, 'rien n’est publié hors du relais');
      assert.equal(await ctx.outbox.vider(), 1);
      const [e] = ctx.publicateur.publies;
      assert.equal(e!.sujet, 'commandes.commande.creee');
      assert.deepEqual(e!.donnees, {
        commandeId: res.body.id,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        mode: 'livraison',
        modePaiement: 'especes',
        sousTotal: 5500,
        fraisLivraison: 500,
        total: 6000,
        commission: 275,
        // Lignes aux prix figés, sans les notes du client (vue de lecture d'Avis et rapports).
        lignes: [
          { platId: NDOLE, nom: 'Ndolé crevettes', quantite: 2, prixUnitaire: 2500 },
          { platId: JUS_FOLERE, nom: 'Jus de foléré', quantite: 1, prixUnitaire: 500 },
        ],
      });
      assert.equal(await ctx.outbox.vider(), 0, 'publié une seule fois');
    });

    test('erreurs métier 422 et 404', async () => {
      assert.equal(
        (await commander({ lignes: [{ platId: EPUISE, quantite: 1 }] })).body.code,
        'PLAT_INDISPONIBLE',
      );
      const horsZone = await commander({
        mode: 'livraison',
        livraison: { ...LIVRAISON, quartier: 'Ngui' },
      });
      assert.equal(horsZone.status, 422);
      assert.equal(horsZone.body.code, 'HORS_ZONE_LIVRAISON');
      ctx.restaurants.cartes.set(RESTAURANT, {
        ...carte(),
        services: { livraison: false, emporter: true, reservation: false },
      });
      const mode = await commander({ mode: 'livraison', livraison: LIVRAISON });
      assert.equal(mode.status, 422);
      assert.equal(mode.body.code, 'MODE_NON_PROPOSE');
      ctx.restaurants.cartes.set(RESTAURANT, { ...carte(), restaurantOuvert: false });
      const ferme = await commander();
      assert.equal(ferme.status, 422);
      assert.equal(ferme.body.code, 'RESTAURANT_FERME');
      const inconnu = await commander({ restaurantId: randomUUID() });
      assert.equal(inconnu.status, 404);
      assert.equal(inconnu.body.code, 'RESTAURANT_INTROUVABLE');
      const { rows } = await ctx.base.pool.query('SELECT count(*)::int AS n FROM commandes');
      assert.equal(rows[0].n, 0, 'aucune commande créée');
    });

    test('400 VALIDATION avec la liste des champs', async () => {
      const res = await commander({ mode: 'livraison', lignes: [{ platId: 'x', quantite: 0 }] });
      assert.equal(res.status, 400);
      assert.equal(res.body.code, 'VALIDATION');
      assert.ok(res.body.details.champs['lignes[0].platId']);
      assert.ok(res.body.details.champs['lignes[0].quantite']);
      assert.ok(res.body.details.champs.livraison);
      const tel = await commander({
        mode: 'livraison',
        livraison: { ...LIVRAISON, telephone: '690000001' },
      });
      assert.ok(tel.body.details.champs['livraison.telephone']);
      assert.equal((await commander({ lignes: [] })).status, 400);
    });

    test('message selon Accept-Language', async () => {
      const res = await commander({ lignes: [{ platId: EPUISE, quantite: 1 }] }).set(
        'Accept-Language',
        'en',
      );
      assert.equal(res.body.message, 'One or more dishes are no longer available.');
    });

    test('rôle client requis ; identité requise', async () => {
      const res = await http()
        .post('/commandes')
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .set('Idempotency-Key', randomUUID())
        .send({
          restaurantId: RESTAURANT,
          mode: 'emporter',
          modePaiement: 'especes',
          lignes: [{ platId: NDOLE, quantite: 1 }],
        });
      assert.equal(res.status, 403);
      assert.equal(res.body.code, 'ROLE_REQUIS');
      assert.equal((await http().post('/commandes').send({})).status, 401);
    });
  });

  describe('idempotence', () => {
    test('clé absente : 400 IDEMPOTENCY_KEY_REQUISE', async () => {
      const res = await http().post('/commandes').set(en(CLIENT, 'client')).send({});
      assert.equal(res.status, 400);
      assert.equal(res.body.code, 'IDEMPOTENCY_KEY_REQUISE');
    });

    test('même clé, même corps : même commande, une seule création', async () => {
      const cle = randomUUID();
      const a = await commander({}, cle);
      const b = await commander({}, cle);
      assert.equal(b.status, 201);
      assert.deepEqual(b.body, a.body);
      const { rows } = await ctx.base.pool.query('SELECT count(*)::int AS n FROM commandes');
      assert.equal(rows[0].n, 1);
      assert.equal(await ctx.outbox.vider(), 1, 'un seul événement creee');
    });

    test('même clé, autre corps : 409 IDEMPOTENCE_CONFLIT', async () => {
      const cle = randomUUID();
      await commander({}, cle);
      const res = await commander({ mode: 'sur_place' }, cle);
      assert.equal(res.status, 409);
      assert.equal(res.body.code, 'IDEMPOTENCE_CONFLIT');
    });

    test('une erreur métier est rejouée telle quelle', async () => {
      const cle = randomUUID();
      const a = await commander({ lignes: [{ platId: EPUISE, quantite: 1 }] }, cle);
      ctx.restaurants.cartes.set(RESTAURANT, {
        ...carte(),
        plats: carte().plats.map((p) => ({ ...p, disponible: true })),
      });
      const b = await commander({ lignes: [{ platId: EPUISE, quantite: 1 }] }, cle);
      assert.equal(a.status, 422);
      assert.deepEqual([b.status, b.body], [a.status, a.body]);
    });

    test('la clé est propre à chaque utilisateur', async () => {
      const cle = randomUUID();
      const a = await commander({}, cle, CLIENT);
      const b = await commander({}, cle, AUTRE_CLIENT);
      assert.notEqual(a.body.id, b.body.id);
    });
  });

  describe('statuts', () => {
    test('parcours à emporter jusqu’à servie, avec historique et événements', async () => {
      const { body } = await commander();
      for (const s of ['acceptee', 'en_preparation', 'prete', 'servie']) {
        const res = await statut(body.id, { statut: s });
        assert.equal(res.status, 200, JSON.stringify(res.body));
        assert.equal(res.body.statut, s);
      }
      const relue = await http().get(`/commandes/${body.id}`).set(en(CLIENT, 'client'));
      assert.deepEqual(
        relue.body.historique.map((h: { statut: string }) => h.statut),
        ['recue', 'acceptee', 'en_preparation', 'prete', 'servie'],
      );
      assert.equal(relue.body.statutPaiement, 'reussi', 'espèces encaissées au retrait');
      await ctx.outbox.vider();
      const changements = ctx.publicateur.publies.filter(
        (e) => e.sujet === 'commandes.commande.statut_change',
      );
      assert.equal(changements.length, 4);
      assert.deepEqual(changements[0]!.donnees, {
        commandeId: body.id,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        mode: 'emporter',
        ancien: 'recue',
        nouveau: 'acceptee',
        parUtilisateurId: PROPRIETAIRE,
      });
    });

    test('transition interdite : 409 TRANSITION_INTERDITE', async () => {
      const { body } = await commander();
      const res = await statut(body.id, { statut: 'prete' });
      assert.equal(res.status, 409);
      assert.equal(res.body.code, 'TRANSITION_INTERDITE');
      assert.deepEqual(res.body.details, { de: 'recue', vers: 'prete' });
      const enRoute = await statut(body.id, { statut: 'acceptee' });
      assert.equal(enRoute.status, 200);
      await statut(body.id, { statut: 'en_preparation' });
      await statut(body.id, { statut: 'prete' });
      for (const s of ['en_route', 'livree']) {
        assert.equal(
          (await statut(body.id, { statut: s })).body.code,
          'TRANSITION_INTERDITE',
          `pas de ${s} à emporter`,
        );
      }
    });

    test('refus et annulation exigent un motif (400 MOTIF_REQUIS), conservé dans l’historique', async () => {
      const { body } = await commander();
      const sans = await statut(body.id, { statut: 'refusee' });
      assert.equal(sans.status, 400);
      assert.equal(sans.body.code, 'MOTIF_REQUIS');
      const avec = await statut(body.id, { statut: 'refusee', motif: 'Plus de gaz' });
      assert.equal(avec.status, 200);
      assert.equal(avec.body.historique.at(-1).motif, 'Plus de gaz');
      await ctx.outbox.vider();
      assert.equal(
        (ctx.publicateur.publies.at(-1)!.donnees as { motif?: string }).motif,
        'Plus de gaz',
      );
    });

    test('le client annule une commande reçue, pas une commande acceptée', async () => {
      const a = await commander();
      const ok = await statut(a.body.id, { statut: 'annulee', motif: 'Erreur' }, CLIENT, 'client');
      assert.equal(ok.status, 200);
      assert.equal(ok.body.statut, 'annulee');

      const b = await commander();
      await statut(b.body.id, { statut: 'acceptee' });
      const trop = await statut(
        b.body.id,
        { statut: 'annulee', motif: 'Trop long' },
        CLIENT,
        'client',
      );
      assert.equal(trop.status, 409);
      assert.equal(trop.body.code, 'TRANSITION_INTERDITE');
    });

    test('le client ne peut pas faire avancer sa commande', async () => {
      const { body } = await commander();
      const res = await statut(body.id, { statut: 'acceptee' }, CLIENT, 'client');
      assert.equal(res.status, 403);
      assert.equal(res.body.code, 'ROLE_REQUIS');
    });

    test('le restaurateur annule une commande acceptée', async () => {
      const { body } = await commander();
      await statut(body.id, { statut: 'acceptee' });
      const res = await statut(body.id, { statut: 'annulee', motif: 'Rupture' });
      assert.equal(res.status, 200);
    });

    test('Mobile Money non payé : 409 PAIEMENT_EN_ATTENTE', async () => {
      const { body } = await commander({ modePaiement: 'mobile_money' });
      const res = await statut(body.id, { statut: 'acceptee' });
      assert.equal(res.status, 409);
      assert.equal(res.body.code, 'PAIEMENT_EN_ATTENTE');
      await ctx.base.pool.query(`UPDATE commandes SET statut_paiement = 'reussi' WHERE id = $1`, [
        body.id,
      ]);
      assert.equal((await statut(body.id, { statut: 'acceptee' })).status, 200);
    });

    test('restaurateur d’un autre restaurant : 403 NON_PROPRIETAIRE ; inconnu : 404', async () => {
      const { body } = await commander();
      const res = await statut(body.id, { statut: 'acceptee' }, AUTRE_PROPRIETAIRE);
      assert.equal(res.status, 403);
      assert.equal(res.body.code, 'NON_PROPRIETAIRE');
      const etranger = await statut(
        body.id,
        { statut: 'annulee', motif: 'x' },
        AUTRE_CLIENT,
        'client',
      );
      assert.equal(etranger.status, 404);
      assert.equal((await statut(randomUUID(), { statut: 'acceptee' })).status, 404);
    });

    test('l’admin peut changer le statut', async () => {
      const { body } = await commander();
      assert.equal((await statut(body.id, { statut: 'acceptee' }, ADMIN, 'admin')).status, 200);
    });

    test('statut inconnu : 400 VALIDATION', async () => {
      const { body } = await commander();
      assert.equal((await statut(body.id, { statut: 'mangee' })).status, 400);
    });
  });

  describe('lecture', () => {
    test('détail visible par le client, le restaurateur et l’admin, pas par les autres', async () => {
      const { body } = await commander();
      const lire = (qui: string, ...roles: string[]) =>
        http()
          .get(`/commandes/${body.id}`)
          .set(en(qui, ...roles));
      assert.equal((await lire(CLIENT, 'client')).status, 200);
      assert.equal((await lire(PROPRIETAIRE, 'restaurateur')).status, 200);
      assert.equal((await lire(ADMIN, 'admin')).status, 200);
      assert.equal((await lire(AUTRE_CLIENT, 'client')).status, 404);
      assert.equal((await lire(AUTRE_PROPRIETAIRE, 'restaurateur')).status, 404);
    });

    test('historique du client paginé, plus récentes d’abord', async () => {
      for (let i = 0; i < 3; i++) await commander();
      await commander({}, randomUUID(), AUTRE_CLIENT);
      const res = await http().get('/commandes?page=1&taillePage=2').set(en(CLIENT, 'client'));
      assert.equal(res.status, 200);
      assert.equal(res.body.total, 3);
      assert.equal(res.body.page, 1);
      assert.equal(res.body.taillePage, 2);
      assert.deepEqual(
        res.body.elements.map((c: { numero: string }) => c.numero),
        ['DR-0003', 'DR-0002'],
      );
      const p2 = await http().get('/commandes?page=2&taillePage=2').set(en(CLIENT, 'client'));
      assert.deepEqual(
        p2.body.elements.map((c: { numero: string }) => c.numero),
        ['DR-0001'],
      );
    });

    test('commandes du restaurant, filtrées par statut et par date locale', async () => {
      const a = await commander();
      const b = await commander();
      await commander();
      await statut(a.body.id, { statut: 'acceptee' });
      await statut(b.body.id, { statut: 'refusee', motif: 'Fermeture' });
      const lister = (q: string, qui = PROPRIETAIRE, role = 'restaurateur') =>
        http().get(`/restaurants/${RESTAURANT}/commandes${q}`).set(en(qui, role));

      assert.equal((await lister('')).body.length, 3);
      const actives = await lister('?statut=recue,acceptee');
      assert.equal(actives.status, 200);
      assert.equal(actives.body.length, 2);

      // Une commande passée à 23 h 30 UTC le 15 compte pour le 16 à Dschang (0 h 30).
      await ctx.base.pool.query(
        `UPDATE commandes SET cree_le = '2026-12-15T23:30:00Z' WHERE id = $1`,
        [a.body.id],
      );
      await ctx.base.pool.query(
        `UPDATE commandes SET cree_le = '2026-12-15T22:30:00Z' WHERE id <> $1`,
        [a.body.id],
      );
      assert.deepEqual(
        (await lister('?date=2026-12-16')).body.map((c: { id: string }) => c.id),
        [a.body.id],
      );
      assert.equal((await lister('?date=2026-12-15')).body.length, 2);

      assert.equal((await lister('?statut=inconnu')).status, 400);
      assert.equal((await lister('', AUTRE_PROPRIETAIRE)).body.code, 'NON_PROPRIETAIRE');
      assert.equal((await lister('', CLIENT, 'client')).body.code, 'ROLE_REQUIS');
      assert.equal((await lister('', ADMIN, 'admin')).status, 200);
    });
  });

  describe('admin : toutes les commandes', () => {
    const admin = (q = '') => http().get(`/admin/commandes${q}`).set(en(ADMIN, 'admin'));

    test("liste paginée, plus récentes d'abord, filtres statut, restaurant et dates", async () => {
      ctx.restaurants.cartes.set(AUTRE_RESTAURANT, carte());
      const a = (await commander()).body;
      const b = (await commander({ restaurantId: AUTRE_RESTAURANT }, randomUUID(), AUTRE_CLIENT))
        .body;
      const c = (await commander()).body;
      await statut(c.id, { statut: 'acceptee' });

      const tout = await admin();
      assert.equal(tout.status, 200, JSON.stringify(tout.body));
      assert.equal(tout.body.total, 3);
      assert.deepEqual(
        tout.body.elements.map((x: { id: string }) => x.id),
        [c.id, b.id, a.id],
      );
      assert.ok(tout.body.elements[0].lignes.length > 0, 'commandes complètes');

      const page2 = await admin('?taillePage=2&page=2');
      assert.deepEqual(
        page2.body.elements.map((x: { id: string }) => x.id),
        [a.id],
      );
      assert.equal(page2.body.total, 3);

      const acceptees = await admin('?statut=acceptee,prete');
      assert.deepEqual(
        acceptees.body.elements.map((x: { id: string }) => x.id),
        [c.id],
      );
      const autre = await admin(`?restaurantId=${AUTRE_RESTAURANT}`);
      assert.deepEqual(
        autre.body.elements.map((x: { id: string }) => x.id),
        [b.id],
      );

      const aujourdhui = new Date(Date.now() + 3600_000).toISOString().slice(0, 10);
      assert.equal((await admin(`?du=${aujourdhui}&au=${aujourdhui}`)).body.total, 3);
      assert.equal((await admin('?du=2020-01-01&au=2020-01-31')).body.total, 0);
    });

    test("réservé à l'admin ; paramètres invalides → 400", async () => {
      const res = await http().get('/admin/commandes').set(en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(res.status, 403);
      assert.equal(res.body.code, 'ROLE_REQUIS');
      assert.equal((await admin('?statut=inconnu')).status, 400);
      assert.equal((await admin('?du=2026-12-31&au=2026-12-01')).status, 400);
      assert.equal((await admin('?restaurantId=pas-un-uuid')).status, 400);
    });
  });
});
