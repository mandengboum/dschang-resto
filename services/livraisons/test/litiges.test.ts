import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import type { DocProbleme } from '../src/db/collections.js';
import { distanceMetres } from '../src/domaine/distance.js';
import { LitigesService } from '../src/metier/litiges.service.js';
import {
  courses,
  ADMIN,
  ADRESSE,
  AUTRE_INDEPENDANT,
  AUTRE_PROPRIETAIRE,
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

const CHEZ_CLIENT = { lat: 5.45, lng: 10.05 };
/** Environ 100 m puis 1 km au nord. */
const PROCHE = { lat: 5.4509, lng: 10.05 };
const LOIN = { lat: 5.459, lng: 10.05 };
const PHOTO = `/api/v1/images/${randomUUID()}`;

test('distance à vol d’oiseau', () => {
  assert.equal(distanceMetres(CHEZ_CLIENT, CHEZ_CLIENT), 0);
  assert.equal(distanceMetres(CHEZ_CLIENT, PROCHE), 100);
  assert.equal(distanceMetres(CHEZ_CLIENT, LOIN), 1001);
});

describe('livraisons qui se passent mal', () => {
  let ctx: Contexte;
  let litiges: LitigesService;
  before(async () => {
    ctx = await demarrer();
    litiges = ctx.app.get(LitigesService);
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.vider();
    await independantRattache(ctx);
  });

  const statut = (id: string, corps: Record<string, unknown>) =>
    ctx.http().post(`/courses/${id}/statut`).set(en(INDEPENDANT, 'livreur')).send(corps);

  /** Course récupérée par l'indépendant, adresse du client placée sur la carte. */
  async function courseRecuperee(
    autres: Parameters<typeof nouvelleCourse>[1] = {},
    position: typeof CHEZ_CLIENT | null = CHEZ_CLIENT,
  ) {
    const k = await nouvelleCourse(ctx, autres);
    await ctx
      .http()
      .post(`/courses/${k.id}/attribution`)
      .set(en(PROPRIETAIRE, 'restaurateur'))
      .send({ livreurId: INDEPENDANT })
      .expect(200);
    await statut(k.id, { statut: 'acceptee' }).expect(200);
    ctx.sources.commande(k.commandeId, 'prete', autres.modePaiement === 'mobile_money' ? 0 : 3000);
    if (position) {
      await courses(ctx).modifier({ _id: k.id }, { $set: { livraison: { ...ADRESSE, position } } });
    }
    await statut(k.id, { statut: 'recuperee' }).expect(200);
    return k;
  }

  const signaler = (id: string, corps: Record<string, unknown> = {}, qui = INDEPENDANT) =>
    ctx
      .http()
      .post(`/courses/${id}/probleme`)
      .set(en(qui, 'livreur'))
      .send({ type: 'client_absent', photoUrl: PHOTO, position: PROCHE, ...corps });

  const finirAttente = async (id: string) => {
    await ctx.base.acces
      .col<DocProbleme>('problemes')
      .modifier({ _id: id }, { $set: { echeance: new Date(Date.now() - 1000) } });
    return litiges.cloreEcheances();
  };

  const vueClient = async (commandeId: string) =>
    (await ctx.http().get(`/commandes/${commandeId}/course`).set(en(CLIENT, 'client')).expect(200))
      .body;

  const jour = () => new Date(Date.now() + 3600_000).toISOString().slice(0, 10);
  const gains = async () =>
    (
      await ctx
        .http()
        .get(`/livreurs/moi/gains?du=${jour()}&au=${jour()}`)
        .set(en(INDEPENDANT, 'livreur'))
        .expect(200)
    ).body;

  const derniers = async (sujet: Evenement['sujet']) =>
    (await ctx.evenements())
      .filter((e) => e.sujet === sujet)
      .map((e) => e.donnees as unknown as Record<string, unknown>);

  test('client absent : 10 minutes d’attente, puis non remise, gain compté, sans admin', async () => {
    const k = await courseRecuperee();
    const avant = Date.now();
    const r = await signaler(k.id).expect(200);
    assert.equal(r.body.statut, 'recuperee');
    assert.equal(r.body.probleme.statut, 'attente');
    assert.equal(r.body.probleme.distanceMetres, 100);
    assert.equal(r.body.probleme.photoUrl, PHOTO);
    const attente = Date.parse(r.body.probleme.echeance) - avant;
    assert.ok(attente > 595_000 && attente < 610_000, `${attente} ms`);
    const [annonce] = await derniers('livraisons.probleme.signale');
    assert.equal(annonce!.clientId, CLIENT, 'le client est prévenu');

    // Le client voit le délai et son code, pas la photo.
    const vue = await vueClient(k.commandeId);
    assert.equal(vue.codeRemise, k.codeRemise);
    assert.equal(vue.probleme.photoUrl, undefined);

    assert.equal(await litiges.cloreEcheances(), 0, 'pas avant la fin du délai');
    assert.equal(await finirAttente(k.id), 1);
    assert.equal(await litiges.cloreEcheances(), 0);
    const close = await vueClient(k.commandeId);
    assert.equal(close.statut, 'non_remise');
    assert.equal(close.codeRemise, undefined);
    assert.equal(close.probleme.statut, 'clos');
    const g = await gains();
    assert.equal(g.total, 500);
    assert.equal(g.especesEncaissees, 0);
    const fin = (await derniers('livraisons.course.statut_change')).at(-1)!;
    assert.deepEqual([fin.nouveau, fin.probleme], ['non_remise', 'client_absent']);
  });

  test('le client donne son code pendant l’attente : livrée, le problème ne compte pas', async () => {
    const k = await courseRecuperee();
    await signaler(k.id, { type: 'code_refuse' }).expect(200);
    await statut(k.id, { statut: 'livree', codeRemise: k.codeRemise }).expect(200);
    assert.equal(await finirAttente(k.id), 0);
    const vue = await vueClient(k.commandeId);
    assert.equal(vue.statut, 'livree');
    assert.equal(vue.probleme.statut, 'resolu');
  });

  test('repas pris sans code : clos tout de suite, avec les espèces reçues ; possible pendant l’attente', async () => {
    const k = await courseRecuperee();
    await signaler(k.id).expect(200);
    assert.equal((await signaler(k.id)).body.code, 'PROBLEME_DEJA_SIGNALE');
    const r = await signaler(k.id, { type: 'repas_pris', especesEncaissees: 3000 }).expect(200);
    assert.equal(r.body.statut, 'non_remise');
    assert.equal(r.body.probleme.type, 'repas_pris');
    const g = await gains();
    assert.deepEqual([g.total, g.especesEncaissees], [500, 3000]);
  });

  test('preuves exigées : près du client, photo de la plateforme, course récupérée par ce livreur', async () => {
    const k = await courseRecuperee();
    const loin = await signaler(k.id, { position: LOIN });
    assert.equal(loin.status, 422);
    assert.equal(loin.body.code, 'TROP_LOIN_DU_CLIENT');
    assert.equal(loin.body.details.distanceMetres, 1001);
    assert.equal((await signaler(k.id, { photoUrl: undefined })).status, 400);
    assert.equal((await signaler(k.id, { photoUrl: 'https://ailleurs.cm/x.jpg' })).status, 400);
    assert.equal((await signaler(k.id, { position: undefined })).status, 400);
    assert.equal((await signaler(k.id, { type: 'autre' })).status, 400);
    assert.equal((await signaler(k.id, {}, AUTRE_INDEPENDANT)).status, 404);
    // Personne ne demande `non_remise` directement.
    assert.equal((await statut(k.id, { statut: 'non_remise' })).status, 409);

    const neuve = await nouvelleCourse(ctx);
    assert.equal((await signaler(neuve.id)).status, 404);
  });

  test('client sans position sur la carte : accepté, mais la distance est marquée inconnue', async () => {
    const k = await courseRecuperee({}, null);
    const r = await signaler(k.id, { position: LOIN }).expect(200);
    assert.equal(r.body.probleme.distanceMetres, undefined);
  });

  test('5 codes faux : le restaurant est prévenu une fois', async () => {
    const k = await courseRecuperee();
    const faux = k.codeRemise === '0000' ? '1111' : '0000';
    for (let i = 0; i < 6; i++) await statut(k.id, { statut: 'livree', codeRemise: faux });
    assert.equal((await derniers('livraisons.course.code_bloque')).length, 1);
  });

  test('livreur qui signale trop : repéré chez le restaurateur et l’admin', async () => {
    const lire = async (chemin: string, qui: string, role: string) =>
      (await ctx.http().get(chemin).set(en(qui, role)).expect(200)).body[0];
    for (let i = 0; i < 3; i++) {
      const l = await lire(`/restaurants/${RESTAURANT}/livreurs`, PROPRIETAIRE, 'restaurateur');
      assert.ok(!l.aSurveiller);
      const k = await courseRecuperee();
      await signaler(k.id, { type: 'repas_pris' }).expect(200);
    }
    for (const l of [
      await lire(`/restaurants/${RESTAURANT}/livreurs`, PROPRIETAIRE, 'restaurateur'),
      await lire('/admin/livreurs', ADMIN, 'admin'),
    ]) {
      assert.deepEqual([l.nonRemises, l.aSurveiller], [3, true]);
    }
  });

  test('dû aux livreurs du restaurant sur la période ; propriétaire seulement', async () => {
    const livree = await courseRecuperee();
    await statut(livree.id, { statut: 'livree', codeRemise: livree.codeRemise }).expect(200);
    const k = await courseRecuperee();
    await signaler(k.id, { type: 'repas_pris' }).expect(200);
    const url = `/restaurants/${RESTAURANT}/livreurs/gains?du=${jour()}&au=${jour()}`;
    const r = await ctx.http().get(url).set(en(PROPRIETAIRE, 'restaurateur')).expect(200);
    assert.deepEqual(r.body, {
      du: jour(),
      au: jour(),
      total: 1000,
      parLivreur: [
        {
          livreurId: INDEPENDANT,
          livreurNom: 'Paul Livreur',
          livreurTelephone: '+237670000001',
          courses: 2,
          nonRemises: 1,
          gains: 1000,
          especesEncaissees: 3000,
          especesARemettre: 2500,
        },
      ],
    });
    const autre = await ctx.http().get(url).set(en(AUTRE_PROPRIETAIRE, 'restaurateur'));
    assert.equal(autre.status, 403);
  });

  describe('gain versé par la plateforme', () => {
    const MOMO = { modePaiement: 'mobile_money' as const };
    const JOUR_MS = 86_400_000;
    const aVerser = () => derniers('livraisons.gain.a_verser');
    const maCourse = async (id: string) =>
      (
        await ctx.http().get('/livreurs/moi/courses').set(en(INDEPENDANT, 'livreur')).expect(200)
      ).body.find((k: { id: string }) => k.id === id);
    const livrer = (k: { id: string; codeRemise: string }) =>
      statut(k.id, { statut: 'livree', codeRemise: k.codeRemise }).expect(200);
    const reclamer = async (commandeId: string) =>
      (
        await ctx
          .http()
          .post(`/commandes/${commandeId}/reclamation`)
          .set(en(CLIENT, 'client'))
          .send({ motif: 'non_recue' })
          .expect(201)
      ).body.id as string;
    const trancher = (id: string, corps: Record<string, unknown>) =>
      ctx
        .http()
        .post(`/admin/reclamations/${id}/decision`)
        .set(en(ADMIN, 'admin'))
        .send(corps)
        .expect(200);
    const reponse = (courseId: string, sujet: 'reussi' | 'echoue') =>
      ctx.courses.surVersement({
        id: randomUUID(),
        sujet: `paiements.versement.${sujet}`,
        version: 1,
        produitLe: new Date().toISOString(),
        donnees: { courseId, commandeId: courseId, livreurId: INDEPENDANT, montant: 500 },
      } as unknown as Evenement<'paiements.versement.reussi'>);

    test('Mobile Money livrée : versement demandé tout de suite, une fois, puis suivi', async () => {
      const k = await courseRecuperee(MOMO);
      const r = await livrer(k);
      assert.deepEqual(r.body.gain, { especes: 0, aVerser: 500, versement: 'en_cours' });
      assert.deepEqual(await aVerser(), [
        {
          courseId: k.id,
          commandeId: k.commandeId,
          restaurantId: RESTAURANT,
          livreurId: INDEPENDANT,
          montant: 500,
        },
      ]);
      assert.equal(await litiges.verserGainsEchus(new Date(Date.now() + 30 * JOUR_MS)), 0);
      assert.equal((await gains()).enAttente, 500);
      assert.equal(
        (await vueClient(k.commandeId)).gain,
        undefined,
        'le client ne voit pas le gain',
      );

      await reponse(k.id, 'echoue');
      assert.equal((await maCourse(k.id)).gain.versement, 'bloque');
      await reponse(k.id, 'reussi');
      await reponse(k.id, 'echoue');
      assert.equal((await maCourse(k.id)).gain.versement, 'verse');
      const g = await gains();
      assert.deepEqual([g.verse, g.enAttente], [500, 0]);
    });

    test('espèces livrée : le livreur garde son gain, même s’il déclare moins', async () => {
      const k = await courseRecuperee();
      const r = await statut(k.id, {
        statut: 'livree',
        codeRemise: k.codeRemise,
        especesEncaissees: 0,
      }).expect(200);
      assert.deepEqual(r.body.gain, { especes: 500, aVerser: 0, versement: 'aucun' });
      assert.equal((await aVerser()).length, 0);
    });

    test('non remise : versé après 7 jours seulement', async () => {
      const k = await courseRecuperee(MOMO);
      await signaler(k.id, { type: 'repas_pris' }).expect(200);
      assert.equal((await maCourse(k.id)).gain.versement, 'retenu');
      assert.equal(await litiges.verserGainsEchus(new Date(Date.now() + 6 * JOUR_MS)), 0);
      assert.equal(await litiges.verserGainsEchus(new Date(Date.now() + 8 * JOUR_MS)), 1);
      assert.equal(await litiges.verserGainsEchus(new Date(Date.now() + 9 * JOUR_MS)), 0);
      assert.equal((await aVerser()).length, 1);
    });

    test('réclamation ouverte : retenu ; gain retiré : jamais versé ; refusée : versé', async () => {
      const retire = await courseRecuperee(MOMO);
      await signaler(retire.id, { type: 'repas_pris' }).expect(200);
      const r1 = await reclamer(retire.commandeId);
      assert.equal(await litiges.verserGainsEchus(new Date(Date.now() + 8 * JOUR_MS)), 0);
      await trancher(r1, { decision: 'acceptee', retirerGain: true });
      assert.equal(await litiges.verserGainsEchus(new Date(Date.now() + 30 * JOUR_MS)), 0);
      assert.equal((await maCourse(retire.id)).gain.versement, 'annule');

      // Réclamée pendant la course, puis livrée : l'admin tranche avant que l'argent parte.
      const due = await courseRecuperee(MOMO);
      const r2 = await reclamer(due.commandeId);
      await livrer(due);
      assert.equal((await aVerser()).length, 0);
      await trancher(r2, { decision: 'refusee' });
      assert.deepEqual(
        (await aVerser()).map((e) => e.courseId),
        [due.id],
      );
    });

    test('offre : commande et montant visibles avant d’accepter, téléphone du client après', async () => {
      const k = await nouvelleCourse(ctx, {
        ...MOMO,
        lignes: [{ platId: randomUUID(), nom: 'Ndolé', quantite: 2, prixUnitaire: 1250 }],
      });
      await ctx
        .http()
        .post(`/courses/${k.id}/attribution`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ livreurId: INDEPENDANT })
        .expect(200);
      const offre = await maCourse(k.id);
      assert.equal(offre.fraisLivraison, 500);
      assert.equal(offre.adresse, ADRESSE.adresse);
      assert.deepEqual(offre.articles, [{ nom: 'Ndolé', quantite: 2 }]);
      assert.equal(offre.telephoneClient, undefined);
      const r = await statut(k.id, { statut: 'acceptee' }).expect(200);
      assert.equal(r.body.telephoneClient, ADRESSE.telephone);
    });
  });

  describe('réclamations', () => {
    const reclamer = (commandeId: string, corps: Record<string, unknown>, qui = CLIENT) =>
      ctx
        .http()
        .post(`/commandes/${commandeId}/reclamation`)
        .set(en(qui, 'client'))
        .send({ motif: 'non_recue', ...corps });
    const trancher = (id: string, corps: Record<string, unknown>) =>
      ctx.http().post(`/admin/reclamations/${id}/decision`).set(en(ADMIN, 'admin')).send(corps);

    test('signalement contesté et accepté : remboursé, gain retiré, plus retenu contre le client', async () => {
      const k = await courseRecuperee({ modePaiement: 'mobile_money' });
      await signaler(k.id).expect(200);
      await finirAttente(k.id);
      const r = await reclamer(k.commandeId, {
        motif: 'signalement_injuste',
        description: 'J’étais chez moi',
      }).expect(201);
      assert.equal(r.body.statut, 'ouverte');
      assert.equal((await reclamer(k.commandeId, {})).body.code, 'RECLAMATION_EXISTANTE');
      assert.equal((await vueClient(k.commandeId)).reclamation.motif, 'signalement_injuste');

      const liste = await ctx
        .http()
        .get('/admin/reclamations?statut=ouverte')
        .set(en(ADMIN, 'admin'))
        .expect(200);
      assert.equal(liste.body.length, 1);
      assert.equal(liste.body[0].course.probleme.photoUrl, PHOTO);
      assert.equal(liste.body[0].signalementsClient, 1);
      assert.equal(liste.body[0].nonRemisesLivreur, 1);
      assert.equal(liste.body[0].course.codeRemise, undefined);

      const d = await trancher(r.body.id, {
        decision: 'acceptee',
        rembourser: true,
        retirerGain: true,
        reponse: 'Désolé',
      }).expect(200);
      assert.equal(d.body.statut, 'acceptee');
      assert.equal(d.body.signalementsClient, 0);
      assert.equal((await gains()).total, 0);
      const [e] = (await derniers('livraisons.reclamation.tranchee')) as [Record<string, unknown>];
      assert.deepEqual(
        [e!.commandeId, e!.decision, e!.annulerSignalement, e!.rembourser, e!.reponse],
        [k.commandeId, 'acceptee', true, true, 'Désolé'],
      );
      assert.equal((await trancher(r.body.id, { decision: 'refusee' })).status, 409);
    });

    test('refusée : le gain et le signalement restent ; espèces jamais remboursées par l’app', async () => {
      const k = await courseRecuperee();
      await signaler(k.id, { type: 'repas_pris' }).expect(200);
      const r = await reclamer(k.commandeId, {}).expect(201);
      assert.equal(
        (await trancher(r.body.id, { decision: 'acceptee', rembourser: true })).status,
        400,
      );
      assert.equal(
        (await trancher(r.body.id, { decision: 'refusee', retirerGain: true })).status,
        400,
      );
      const d = await trancher(r.body.id, { decision: 'refusee' }).expect(200);
      assert.equal(d.body.signalementsClient, 1);
      assert.equal((await gains()).total, 500);
    });

    test('client de la commande seulement, une fois le repas parti, 7 jours au plus ; admin seul à trancher', async () => {
      const neuve = await nouvelleCourse(ctx);
      assert.equal((await reclamer(neuve.commandeId, {})).body.code, 'RECLAMATION_IMPOSSIBLE');
      const k = await courseRecuperee();
      assert.equal((await reclamer(k.commandeId, {}, AUTRE_INDEPENDANT)).status, 404);
      assert.equal((await reclamer(k.commandeId, { motif: 'autre' })).status, 400);
      await statut(k.id, { statut: 'livree', codeRemise: k.codeRemise }).expect(200);
      await courses(ctx).modifierTous(
        {},
        { $set: { livree_le: new Date(Date.now() - 8 * 86_400_000) } },
      );
      assert.equal((await reclamer(k.commandeId, {})).body.code, 'RECLAMATION_IMPOSSIBLE');
      for (const role of ['client', 'livreur', 'restaurateur']) {
        const r = await ctx.http().get('/admin/reclamations').set(en(CLIENT, role));
        assert.equal(r.status, 403, role);
      }
    });

    test('course encore en cours : l’admin attend la fin pour trancher', async () => {
      const k = await courseRecuperee();
      const r = await reclamer(k.commandeId, {}).expect(201);
      assert.equal((await trancher(r.body.id, { decision: 'acceptee' })).status, 409);
      await statut(k.id, { statut: 'livree', codeRemise: k.codeRemise }).expect(200);
      await trancher(r.body.id, { decision: 'acceptee' }).expect(200);
    });
  });
});
