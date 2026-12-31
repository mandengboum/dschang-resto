import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement, ModeCommande, StatutCommande } from '@resto/contracts';
import request from 'supertest';
import type { EvenementVentes } from '../src/ventes/projection.js';
import {
  avis,
  ventes,
  ADMIN,
  AUTRE_PROPRIETAIRE,
  AUTRE_RESTAURANT,
  CLIENT,
  demarrer,
  en,
  evenement,
  JUS_FOLERE,
  NDOLE,
  POULET_DG,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

const CHEMINS: Record<'servie' | 'livree' | 'annulee' | 'recue' | 'non_remise', StatutCommande[]> =
  {
    non_remise: ['acceptee', 'en_preparation', 'prete', 'en_route', 'non_remise'],
    recue: [],
    annulee: ['annulee'],
    servie: ['acceptee', 'en_preparation', 'prete', 'servie'],
    livree: ['acceptee', 'en_preparation', 'prete', 'en_route', 'livree'],
  };

describe('vue de lecture des ventes et statistiques', () => {
  let ctx: Contexte;
  /** Tous les événements produits, dans l'ordre, pour rejouer le flux. */
  let journal: EvenementVentes[];
  const http = () => request(ctx.app.getHttpServer());

  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.vider();
    ctx.sources.commandes.clear();
    ctx.sources.indisponible = false;
    ctx.sources.lecturesCommandes = 0;
    journal = [];
  });

  const appliquer = async (e: Evenement) => {
    journal.push(e as EvenementVentes);
    return ctx.projection.appliquer(e as EvenementVentes);
  };

  /** Une commande créée à `le` (UTC), puis menée jusqu'à `fin`. Lignes servies par la fausse source. */
  async function commande(
    le: string,
    fin: keyof typeof CHEMINS,
    lignes: { platId: string; nom: string; prixUnitaire: number; quantite: number }[],
    options: {
      mode?: ModeCommande;
      restaurantId?: string;
      fraisLivraison?: number;
      modePaiement?: 'especes' | 'mobile_money';
      par?: string;
      reduction?: { bonId: string; montant: number; aChargeRestaurantId?: string };
    } = {},
  ): Promise<string> {
    const commandeId = randomUUID();
    const mode = options.mode ?? (fin === 'livree' ? 'livraison' : 'sur_place');
    const restaurantId = options.restaurantId ?? RESTAURANT;
    const sousTotal = lignes.reduce((s, l) => s + l.prixUnitaire * l.quantite, 0);
    const frais = options.fraisLivraison ?? (mode === 'livraison' ? 500 : 0);
    ctx.sources.commandes.set(commandeId, {
      id: commandeId,
      restaurantId,
      clientId: CLIENT,
      mode,
      modePaiement: options.modePaiement ?? 'especes',
      statut: fin,
      sousTotal,
      fraisLivraison: frais,
      total: sousTotal + frais,
      lignes,
      creeLe: le,
    });
    await appliquer(
      evenement(
        'commandes.commande.creee',
        {
          commandeId,
          restaurantId,
          clientId: CLIENT,
          mode,
          modePaiement: options.modePaiement ?? 'especes',
          sousTotal,
          fraisLivraison: frais,
          total: sousTotal + frais,
          commission: Math.floor(sousTotal * 0.05),
          ...(options.reduction ? { reduction: options.reduction } : {}),
        },
        le,
      ),
    );
    let ancien: StatutCommande = 'recue';
    for (const nouveau of CHEMINS[fin]) {
      await appliquer(
        evenement(
          'commandes.commande.statut_change',
          {
            commandeId,
            restaurantId,
            clientId: CLIENT,
            mode,
            ancien,
            nouveau,
            parUtilisateurId: options.par ?? PROPRIETAIRE,
          },
          le,
        ),
      );
      ancien = nouveau;
    }
    return commandeId;
  }

  const ndole = (q: number) => ({
    platId: NDOLE,
    nom: 'Ndolé crevettes',
    prixUnitaire: 2500,
    quantite: q,
  });
  const poulet = (q: number) => ({
    platId: POULET_DG,
    nom: 'Poulet DG',
    prixUnitaire: 3500,
    quantite: q,
  });
  const jus = (q: number) => ({
    platId: JUS_FOLERE,
    nom: 'Jus de foléré',
    prixUnitaire: 500,
    quantite: q,
  });

  const stats = (du: string, au: string, qui = PROPRIETAIRE, resto = RESTAURANT) =>
    http()
      .get(`/restaurants/${resto}/statistiques?du=${du}&au=${au}`)
      .set(en(qui, qui === ADMIN ? 'admin' : 'restaurateur'));

  async function jeuDeDonnees() {
    // 15/12 local
    await commande('2026-12-15T10:00:00Z', 'servie', [ndole(2), jus(1)]); // 5 500
    await commande('2026-12-15T12:00:00Z', 'livree', [poulet(1)]); // 3 500 (+500 livraison, hors CA)
    await commande('2026-12-15T13:00:00Z', 'annulee', [poulet(3)]); // hors CA
    // 23 h 30 UTC le 15 = 00 h 30 le 16 à Dschang
    await commande('2026-12-15T23:30:00Z', 'servie', [ndole(1)]); // 2 500, jour local 16
    await commande('2026-12-16T09:00:00Z', 'recue', [jus(4)]); // en cours
    // Autre restaurant
    await commande('2026-12-15T10:00:00Z', 'servie', [poulet(2)], {
      restaurantId: AUTRE_RESTAURANT,
    });
    await appliquer(
      evenement('reservations.reservation.creee', {
        reservationId: randomUUID(),
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        date: '2026-12-16',
        heure: '19:00',
        personnes: 4,
      }),
    );
    const annulee = randomUUID();
    await appliquer(
      evenement('reservations.reservation.creee', {
        reservationId: annulee,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        date: '2026-12-16',
        heure: '20:00',
        personnes: 2,
      }),
    );
    await appliquer(
      evenement('reservations.reservation.statut_change', {
        reservationId: annulee,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        ancien: 'demandee',
        nouveau: 'annulee',
        parUtilisateurId: CLIENT,
      }),
    );
  }

  test('statistiques du restaurant sur la période, journées en heure de Dschang', async () => {
    await jeuDeDonnees();
    const res = await stats('2026-12-15', '2026-12-16');
    assert.equal(res.status, 200, JSON.stringify(res.body));
    const s = res.body;
    assert.equal(s.commandes, 5);
    assert.deepEqual(s.commandesParStatut, { servie: 2, livree: 1, annulee: 1, recue: 1 });
    assert.equal(s.chiffreAffaires, 5500 + 3500 + 2500);
    assert.equal(s.panierMoyen, Math.floor(11500 / 3));
    assert.deepEqual(s.parMode, {
      sur_place: { nombre: 4, montant: 8000 },
      emporter: { nombre: 0, montant: 0 },
      livraison: { nombre: 1, montant: 3500 },
    });
    assert.deepEqual(s.parJour, [
      { date: '2026-12-15', commandes: 3, chiffreAffaires: 9000 },
      { date: '2026-12-16', commandes: 2, chiffreAffaires: 2500 },
    ]);
    assert.deepEqual(s.platsLesPlusVendus, [
      { platId: NDOLE, nom: 'Ndolé crevettes', quantite: 3, chiffreAffaires: 7500 },
      { platId: POULET_DG, nom: 'Poulet DG', quantite: 1, chiffreAffaires: 3500 },
      { platId: JUS_FOLERE, nom: 'Jus de foléré', quantite: 1, chiffreAffaires: 500 },
    ]);
    assert.equal(s.reservations, 1);

    // La commande de 23 h 30 UTC appartient au 16 : absente d'une période limitée au 15.
    const jour15 = (await stats('2026-12-15', '2026-12-15')).body;
    assert.equal(jour15.commandes, 3);
    assert.equal(jour15.chiffreAffaires, 9000);
    assert.equal(jour15.reservations, 0);
  });

  test('réservations payées : 200 F par réservation, à la charge du restaurant s’il refuse', async () => {
    const reservation = async (
      prix: number,
      nouveau?: 'refusee' | 'annulee',
      parClient = false,
    ) => {
      const reservationId = randomUUID();
      const base = { reservationId, restaurantId: RESTAURANT, clientId: CLIENT };
      await appliquer(
        evenement('reservations.reservation.creee', {
          ...base,
          date: '2026-12-16',
          heure: '19:00',
          personnes: 2,
          prix,
          commission: 200,
        }),
      );
      if (nouveau)
        await appliquer(
          evenement('reservations.reservation.statut_change', {
            ...base,
            ancien: 'demandee',
            nouveau,
            parUtilisateurId: parClient ? CLIENT : PROPRIETAIRE,
            ...(parClient ? {} : { rembourse: true }),
          }),
        );
    };
    await reservation(500);
    await reservation(2000, 'annulee', true); // acquise au restaurant
    await reservation(1000, 'refusee');
    await reservation(1500, 'annulee');
    const s = (await stats('2026-12-16', '2026-12-16')).body;
    assert.equal(s.reservations, 1);
    assert.equal(s.reservationsMontant, 2500);
    assert.equal(s.reservationsCommissions, 800);
    assert.equal(s.reservationsRemboursements, 2500);
    assert.equal(s.reservationsNet, 1700);
    assert.equal(s.net, 0);
  });

  test('admin : toute la plateforme, restaurants actifs et commissions', async () => {
    await jeuDeDonnees();
    const res = await http()
      .get('/admin/statistiques?du=2026-12-15&au=2026-12-16')
      .set(en(ADMIN, 'admin'));
    assert.equal(res.status, 200);
    assert.equal(res.body.commandes, 6);
    assert.equal(res.body.chiffreAffaires, 11500 + 7000);
    assert.equal(res.body.restaurantsActifs, 2);
    assert.equal(
      res.body.commissions,
      Math.floor(5500 * 0.05) +
        Math.floor(3500 * 0.05) +
        Math.floor(2500 * 0.05) +
        Math.floor(7000 * 0.05),
    );
    const refuse = await http()
      .get('/admin/statistiques?du=2026-12-15&au=2026-12-16')
      .set(en(PROPRIETAIRE, 'restaurateur'));
    assert.equal(refuse.status, 403);
  });

  test('bons de retard : déduits du net du restaurant en faute, même utilisés ailleurs', async () => {
    const plat = [{ platId: NDOLE, nom: 'Ndolé', prixUnitaire: 2000, quantite: 1 }];
    const bon = (aChargeRestaurantId?: string) => ({
      reduction: {
        bonId: randomUUID(),
        montant: 200,
        ...(aChargeRestaurantId ? { aChargeRestaurantId } : {}),
      },
    });
    const le = '2026-12-15T10:00:00Z';
    await commande(le, 'servie', plat);
    await commande(le, 'servie', plat, bon()); // payé par la plateforme
    await commande(le, 'servie', plat, { restaurantId: AUTRE_RESTAURANT, ...bon(RESTAURANT) });
    await commande(le, 'annulee', plat, bon(RESTAURANT)); // bon rendu au client
    const { chiffreAffaires, bonsRestaurants, bonsPlateforme, net } = (
      await stats('2026-12-15', '2026-12-15')
    ).body;
    assert.deepEqual(
      { chiffreAffaires, bonsRestaurants, bonsPlateforme, net },
      { chiffreAffaires: 4000, bonsRestaurants: 200, bonsPlateforme: undefined, net: 3600 },
    );
    const admin = await http()
      .get('/admin/statistiques?du=2026-12-15&au=2026-12-15')
      .set(en(ADMIN, 'admin'))
      .expect(200);
    assert.deepEqual([admin.body.bonsRestaurants, admin.body.bonsPlateforme], [200, 200]);
  });

  test('commande payée puis annulée par le restaurant : commission gardée, à la charge du restaurant', async () => {
    const plat = (prixUnitaire: number) => [
      { platId: NDOLE, nom: 'Ndolé', prixUnitaire, quantite: 1 },
    ];
    const mobile = { modePaiement: 'mobile_money' as const, mode: 'livraison' as const };
    await commande('2026-12-15T10:00:00Z', 'livree', plat(10_000), mobile);
    const annulee = await commande('2026-12-15T11:00:00Z', 'annulee', plat(4000), mobile);
    await commande('2026-12-15T12:00:00Z', 'annulee', plat(2000), mobile); // jamais payée
    const paiement = (nouveau: 'reussi' | 'echoue' | 'rembourse') =>
      appliquer(
        evenement('commandes.commande.paiement_change', {
          commandeId: annulee,
          restaurantId: RESTAURANT,
          clientId: CLIENT,
          ancien: 'en_attente',
          nouveau,
        }),
      );
    const lire = async () => {
      const { commissions, commissionsRemboursements, remboursements, net, chiffreAffaires } = (
        await stats('2026-12-15', '2026-12-15')
      ).body;
      return { commissions, commissionsRemboursements, remboursements, net, chiffreAffaires };
    };
    const attendu = {
      chiffreAffaires: 10_000,
      commissions: 700, // 500 sur la commande livrée, 200 sur la commande remboursée
      commissionsRemboursements: 200,
      remboursements: 4500, // livraison comprise
      net: 9300,
    };
    await paiement('reussi');
    assert.deepEqual(await lire(), attendu, 'remboursement en cours');
    await paiement('rembourse');
    await paiement('reussi');
    await paiement('echoue');
    assert.deepEqual(await lire(), attendu, 'rien ne remplace un remboursement');
    assert.equal((await ventes(ctx).un({ _id: annulee }))!.statut_paiement, 'rembourse');
  });

  test('commande payée puis annulée par le client : remboursée, sans commission', async () => {
    const commandeId = await commande(
      '2026-12-15T10:00:00Z',
      'annulee',
      [{ platId: NDOLE, nom: 'Ndolé', prixUnitaire: 4000, quantite: 1 }],
      { modePaiement: 'mobile_money', mode: 'emporter', par: CLIENT },
    );
    for (const nouveau of ['reussi', 'rembourse'] as const)
      await appliquer(
        evenement('commandes.commande.paiement_change', {
          commandeId,
          restaurantId: RESTAURANT,
          clientId: CLIENT,
          ancien: 'en_attente',
          nouveau,
        }),
      );
    const s = (await stats('2026-12-15', '2026-12-15')).body;
    assert.equal(s.remboursements, 4000);
    assert.equal(s.commissions, 0);
    assert.equal(s.commissionsRemboursements, 0);
    assert.equal(s.net, 0);
  });

  test('livraison non remise : une vente seulement si elle est payée ; livrée puis remboursée : plus une vente', async () => {
    const plat = [{ platId: NDOLE, nom: 'Ndolé', prixUnitaire: 4000, quantite: 1 }];
    const mobile = { modePaiement: 'mobile_money' as const, mode: 'livraison' as const };
    const paiement = (commandeId: string, nouveau: 'reussi' | 'rembourse') =>
      appliquer(
        evenement('commandes.commande.paiement_change', {
          commandeId,
          restaurantId: RESTAURANT,
          clientId: CLIENT,
          ancien: 'en_attente',
          nouveau,
        }),
      );
    const lire = async () => {
      const s = (await stats('2026-12-15', '2026-12-15')).body;
      return [s.chiffreAffaires, s.commissions, s.remboursements, s.platsLesPlusVendus.length];
    };
    await commande('2026-12-15T09:00:00Z', 'non_remise', plat, { mode: 'livraison' });
    assert.deepEqual(await lire(), [0, 0, 0, 0], 'espèces jamais encaissées');
    const payee = await commande('2026-12-15T10:00:00Z', 'non_remise', plat, mobile);
    await paiement(payee, 'reussi');
    assert.deepEqual(await lire(), [4000, 200, 0, 1]);
    const livree = await commande('2026-12-15T11:00:00Z', 'livree', plat, mobile);
    await paiement(livree, 'reussi');
    assert.deepEqual(await lire(), [8000, 400, 0, 1]);
    // Réclamation acceptée : le client est remboursé, la commission reste due par le restaurant.
    await paiement(livree, 'rembourse');
    assert.deepEqual(await lire(), [4000, 400, 4500, 1]);
  });

  test('note moyenne des avis publiés pendant la période', async () => {
    await avis(ctx).insererTous(
      [
        { client_id: CLIENT, note: 5, cree_le: new Date('2026-12-15T10:00:00Z') },
        { client_id: ADMIN, note: 2, cree_le: new Date('2026-12-15T11:00:00Z') },
        { client_id: randomUUID(), note: 1, cree_le: new Date('2026-11-01T10:00:00Z') },
      ].map((a) => ({
        ...a,
        _id: randomUUID(),
        restaurant_id: RESTAURANT,
        client_nom: null,
        commentaire: null,
        statut: 'publie',
        motif_moderation: null,
        modere_par: null,
        reponse_texte: null,
        reponse_le: null,
        modifie_le: a.cree_le,
      })),
    );
    assert.equal((await stats('2026-12-15', '2026-12-15')).body.noteMoyenne, 3.5);
    assert.equal((await stats('2026-12-20', '2026-12-21')).body.noteMoyenne, undefined);
  });

  test('accès : propriétaire ou admin ; période contrôlée', async () => {
    assert.equal(
      (await stats('2026-12-15', '2026-12-16', AUTRE_PROPRIETAIRE)).body.code,
      'NON_PROPRIETAIRE',
    );
    assert.equal((await stats('2026-12-15', '2026-12-16', ADMIN)).status, 200);
    const longue = await stats('2025-01-01', '2026-01-02');
    assert.equal(longue.status, 400);
    assert.equal(longue.body.code, 'PERIODE_TROP_LONGUE');
    const inversee = await stats('2026-12-16', '2026-12-15');
    assert.equal(inversee.body.code, 'PERIODE_INVALIDE');
    const vide = (await stats('2026-01-01', '2026-01-03')).body;
    assert.equal(vide.commandes, 0);
    assert.equal(vide.panierMoyen, 0);
    assert.equal(vide.parJour.length, 3);
  });

  test('doublons ignorés : un même événement reçu deux fois ne compte qu’une fois', async () => {
    await commande('2026-12-15T10:00:00Z', 'servie', [ndole(2)]);
    for (const e of journal) assert.equal(await ctx.projection.appliquer(e), 'doublon');
    const s = (await stats('2026-12-15', '2026-12-15')).body;
    assert.equal(s.commandes, 1);
    assert.equal(s.chiffreAffaires, 5000);
    assert.equal(s.platsLesPlusVendus[0].quantite, 2);
  });

  test('désordre : statut_change avant creee, statut terminal jamais écrasé', async () => {
    const commandeId = randomUUID();
    const base = {
      commandeId,
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'sur_place' as const,
      parUtilisateurId: PROPRIETAIRE,
    };
    await appliquer(
      evenement(
        'commandes.commande.statut_change',
        { ...base, ancien: 'prete', nouveau: 'servie' },
        '2026-12-15T11:00:00Z',
      ),
    );
    await appliquer(
      evenement(
        'commandes.commande.statut_change',
        { ...base, ancien: 'en_preparation', nouveau: 'prete' },
        '2026-12-15T10:50:00Z',
      ),
    );
    await appliquer(
      evenement(
        'commandes.commande.creee',
        {
          ...base,
          modePaiement: 'especes',
          sousTotal: 2500,
          fraisLivraison: 0,
          total: 2500,
          commission: 125,
        },
        '2026-12-15T10:00:00Z',
      ),
    );
    const vente = (await ventes(ctx).un({}))!;
    assert.equal(vente.statut, 'servie');
    assert.equal(vente.sous_total, 2500);
    assert.equal(vente.cree_le.toISOString(), '2026-12-15T10:00:00.000Z');
  });

  test('lignes relues par commandes.commande.lire, retentées si Commandes est injoignable', async () => {
    ctx.sources.indisponible = true;
    await commande('2026-12-15T10:00:00Z', 'servie', [ndole(1), jus(2)]);
    await new Promise((r) => setTimeout(r, 20));
    let s = (await stats('2026-12-15', '2026-12-15', ADMIN)).body;
    assert.equal(s.chiffreAffaires, 3500, 'les montants viennent de l’événement');
    assert.equal(s.platsLesPlusVendus.length, 0, 'lignes pas encore relues');

    ctx.sources.indisponible = false;
    assert.equal(await ctx.projection.chargerLignes(), 1);
    assert.equal(await ctx.projection.chargerLignes(), 0, 'déjà chargées');
    s = (await stats('2026-12-15', '2026-12-15', ADMIN)).body;
    assert.deepEqual(
      s.platsLesPlusVendus.map((p: { nom: string; quantite: number }) => [p.nom, p.quantite]),
      [
        ['Jus de foléré', 2],
        ['Ndolé crevettes', 1],
      ],
    );
  });

  test('lignes figées dans creee (sprint 2) : prises dans l’événement, sans relire la commande', async () => {
    const commandeId = randomUUID();
    const d = { commandeId, restaurantId: RESTAURANT, clientId: CLIENT, mode: 'emporter' as const };
    await appliquer(
      evenement(
        'commandes.commande.creee',
        {
          ...d,
          modePaiement: 'especes',
          sousTotal: 7000,
          fraisLivraison: 0,
          total: 7000,
          commission: 350,
          lignes: [{ platId: POULET_DG, nom: 'Poulet DG', quantite: 2, prixUnitaire: 3500 }],
        },
        '2026-12-15T10:00:00Z',
      ),
    );
    await appliquer(
      evenement(
        'commandes.commande.statut_change',
        { ...d, ancien: 'prete', nouveau: 'servie', parUtilisateurId: PROPRIETAIRE },
        '2026-12-15T10:30:00Z',
      ),
    );
    await new Promise((r) => setTimeout(r, 20));
    assert.equal(ctx.sources.lecturesCommandes, 0);
    const s = (await stats('2026-12-15', '2026-12-15')).body;
    assert.deepEqual(s.platsLesPlusVendus, [
      { platId: POULET_DG, nom: 'Poulet DG', quantite: 2, chiffreAffaires: 7000 },
    ]);
  });

  test('reconstruction : vider puis rejouer le flux depuis le début donne les mêmes chiffres', async () => {
    await jeuDeDonnees();
    await new Promise((r) => setTimeout(r, 50)); // lignes chargées en arrière-plan
    const avant = (
      await http().get('/admin/statistiques?du=2026-12-01&au=2026-12-31').set(en(ADMIN, 'admin'))
    ).body;

    await ctx.projection.vider();
    const videe = (
      await http().get('/admin/statistiques?du=2026-12-01&au=2026-12-31').set(en(ADMIN, 'admin'))
    ).body;
    assert.equal(videe.commandes, 0);

    for (const e of journal) assert.equal(await ctx.projection.appliquer(e), 'applique');
    await new Promise((r) => setTimeout(r, 50));
    await ctx.projection.chargerLignes();
    const apres = (
      await http().get('/admin/statistiques?du=2026-12-01&au=2026-12-31').set(en(ADMIN, 'admin'))
    ).body;
    assert.deepEqual(apres, avant);
  });
});
