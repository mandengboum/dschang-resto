import type { DocAppareil, DocRappel } from '../src/db/collections.js';
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { StatutReservation } from '@resto/contracts';
import request from 'supertest';
import {
  AUTRE_CLIENT,
  boite,
  CLIENT,
  demarrer,
  en,
  evt,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

describe('rappels de réservation', () => {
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

  /** Réservation du 24/12/2026 à 19:30 (18:30 UTC), donc rappel à 16:30 UTC. */
  const reserver = async (reservationId = randomUUID()) => {
    await ctx.traitement.traiter(
      evt('reservations.reservation.creee', {
        reservationId,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        date: '2026-12-24',
        heure: '19:30',
        personnes: 3,
      }),
    );
    return reservationId;
  };
  const changer = (
    reservationId: string,
    ancien: StatutReservation,
    nouveau: StatutReservation,
    par = PROPRIETAIRE,
  ) =>
    ctx.traitement.traiter(
      evt('reservations.reservation.statut_change', {
        reservationId,
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        ancien,
        nouveau,
        parUtilisateurId: par,
      }),
    );
  const rappels = async () => ctx.base.acces.col<DocRappel>('rappels').trouver({});
  const rappelsDuClient = async () =>
    (await boite(ctx.base, CLIENT)).filter((n) => n.type === 'reservation_rappel');

  test('confirmée : rappel programmé 2 h avant le créneau', async () => {
    const id = await reserver();
    assert.deepEqual(await rappels(), [], 'pas de rappel tant que la réservation est demandée');
    await changer(id, 'demandee', 'confirmee');
    const [r] = await rappels();
    assert.equal(r!._id, id);
    assert.equal(r!.envoyer_le.toISOString(), '2026-12-24T16:30:00.000Z');
    assert.equal(r!.envoye_le, null);
  });

  test('envoyé à l’heure, une seule fois, avec le nom du restaurant', async () => {
    const id = await reserver();
    await changer(id, 'demandee', 'confirmee');
    assert.equal(await ctx.rappels.envoyerDus(new Date('2026-12-24T16:29:00Z')), 0, 'trop tôt');
    assert.equal(await ctx.rappels.envoyerDus(new Date('2026-12-24T16:30:00Z')), 1);
    assert.equal(await ctx.rappels.envoyerDus(new Date('2026-12-24T16:31:00Z')), 0, 'déjà envoyé');
    assert.deepEqual(await rappelsDuClient(), [
      {
        type: 'reservation_rappel',
        titre: 'Rappel de réservation',
        texte: 'Chez Mama Dschang : on vous attend aujourd’hui à 19:30 (3 pers.).',
        lien: `/reservations/${id}`,
      },
    ]);
  });

  test('annulée (par le client) : rappel supprimé, rien n’est envoyé, le restaurateur est prévenu', async () => {
    const id = await reserver();
    await changer(id, 'demandee', 'confirmee');
    await changer(id, 'confirmee', 'annulee', CLIENT);
    assert.deepEqual(await rappels(), []);
    assert.equal(await ctx.rappels.envoyerDus(new Date('2026-12-24T17:00:00Z')), 0);
    assert.deepEqual(await rappelsDuClient(), []);
    assert.ok(
      (await boite(ctx.base, PROPRIETAIRE)).some((n) => n.type === 'reservation_annulee_client'),
    );
  });

  test('créneau déjà commencé quand le rappel est relu : clos sans envoi', async () => {
    const id = await reserver();
    await changer(id, 'demandee', 'confirmee');
    assert.equal(await ctx.rappels.envoyerDus(new Date('2026-12-24T18:45:00Z')), 0);
    assert.notEqual((await rappels())[0].envoye_le, null);
    assert.deepEqual(await rappelsDuClient(), []);
  });

  test('confirmée moins de 2 h avant : rappel envoyé au prochain passage', async () => {
    const id = await reserver();
    await changer(id, 'demandee', 'confirmee');
    assert.equal(await ctx.rappels.envoyerDus(new Date('2026-12-24T17:50:00Z')), 1);
  });

  test('rappel dans la langue du client', async () => {
    ctx.annuaire.langues.set(CLIENT, 'en');
    const id = await reserver();
    await changer(id, 'demandee', 'confirmee');
    await ctx.rappels.envoyerDus(new Date('2026-12-24T16:30:00Z'));
    assert.equal((await rappelsDuClient())[0]!.titre, 'Booking reminder');
  });
});

describe('push vers les appareils', () => {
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

  const enregistrer = (utilisateurId: string, jetonFcm: string, plateforme = 'android') =>
    request(ctx.app.getHttpServer())
      .post('/appareils')
      .set(en(utilisateurId, 'client'))
      .send({ jetonFcm, plateforme })
      .expect(204);

  const accepter = () =>
    ctx.traitement.traiter(
      evt('commandes.commande.statut_change', {
        commandeId: '0c000000-0000-4000-8000-000000000003',
        restaurantId: RESTAURANT,
        clientId: CLIENT,
        mode: 'sur_place',
        ancien: 'recue',
        nouveau: 'acceptee',
        parUtilisateurId: PROPRIETAIRE,
      }),
    );

  test('chaque notification est poussée à tous les appareils du destinataire, et à eux seuls', async () => {
    await enregistrer(CLIENT, 'jeton-telephone');
    await enregistrer(CLIENT, 'jeton-navigateur', 'web');
    await enregistrer(AUTRE_CLIENT, 'jeton-autre');
    await accepter();
    assert.deepEqual(ctx.envoyeur.envois.map((e) => e.jeton).sort(), [
      'jeton-navigateur',
      'jeton-telephone',
    ]);
    const { message } = ctx.envoyeur.envois[0]!;
    assert.equal(message.titre, 'Suivi de commande');
    assert.equal(message.donnees.type, 'commande_statut');
    assert.equal(message.donnees.lien, '/commandes/0c000000-0000-4000-8000-000000000003');
    assert.match(message.donnees.notificationId!, /^[0-9a-f-]{36}$/);
  });

  test('jeton refusé par Firebase (UNREGISTERED) : supprimé, les autres appareils reçoivent', async () => {
    await enregistrer(CLIENT, 'jeton-perime');
    await enregistrer(CLIENT, 'jeton-valide');
    ctx.envoyeur.invalides.add('jeton-perime');
    await accepter();
    assert.deepEqual(
      ctx.envoyeur.envois.map((e) => e.jeton),
      ['jeton-valide'],
    );
    const appareils = await ctx.base.acces.col<DocAppareil>('appareils').trouver({});
    assert.deepEqual(
      appareils.map((a) => a._id),
      ['jeton-valide'],
    );
    assert.equal((await boite(ctx.base, CLIENT)).length, 1, 'la notification reste dans la boîte');
  });
});
