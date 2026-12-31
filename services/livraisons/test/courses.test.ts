import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import { RepondeurRequetes } from '../src/nats/repondeur.js';
import { traiterEvenementCommande } from '../src/nats/abonnements.js';
import {
  courses,
  ADMIN,
  ADRESSE,
  AUTRE_INDEPENDANT,
  AUTRE_PROPRIETAIRE,
  CLIENT,
  demarrer,
  en,
  evenementCommandeCreee,
  evenementStatutCommande,
  INDEPENDANT,
  independantRattache,
  nouvelleCourse,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

describe('courses', () => {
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

  const attribuer = (
    courseId: string,
    livreurId = INDEPENDANT,
    qui = PROPRIETAIRE,
    ...roles: string[]
  ) =>
    ctx
      .http()
      .post(`/courses/${courseId}/attribution`)
      .set(en(qui, ...(roles.length ? roles : ['restaurateur'])))
      .send({ livreurId });
  const statut = (
    courseId: string,
    corps: Record<string, unknown>,
    qui = INDEPENDANT,
    ...roles: string[]
  ) =>
    ctx
      .http()
      .post(`/courses/${courseId}/statut`)
      .set(en(qui, ...(roles.length ? roles : ['livreur'])))
      .send(corps);

  /** Course acceptée par l'indépendant, commande `prete` chez Commandes. */
  async function courseAcceptee() {
    await independantRattache(ctx);
    const c = await nouvelleCourse(ctx);
    await attribuer(c.id).expect(200);
    await statut(c.id, { statut: 'acceptee' }).expect(200);
    ctx.sources.commande(c.commandeId, 'prete');
    return c;
  }

  describe('création depuis Commandes', () => {
    test('un admin qui commande pour lui-même lit son code ; sur les autres commandes, non', async () => {
      const lire = (c: { commandeId: string }, qui: string, ...roles: string[]) =>
        ctx
          .http()
          .get(`/commandes/${c.commandeId}/course`)
          .set(en(qui, ...roles))
          .expect(200);
      const c = await nouvelleCourse(ctx);
      assert.match((await lire(c, CLIENT, 'client', 'admin')).body.codeRemise, /^[0-9]{4}$/);
      assert.equal((await lire(c, ADMIN, 'client', 'admin')).body.codeRemise, undefined);
      const proprietaire = await lire(c, PROPRIETAIRE, 'client', 'restaurateur');
      assert.equal(proprietaire.body.codeRemise, undefined);
    });

    test('commande en livraison : course a_attribuer avec adresse, code de 4 chiffres, événement', async () => {
      const commandeId = randomUUID();
      ctx.sources.commande(commandeId);
      const e = { ...evenementCommandeCreee(commandeId), correlationId: 'req-1' };
      assert.equal(await traiterEvenementCommande(ctx.courses, e, ctx.ponctualite), 'creee');
      assert.equal(await ctx.courses.surCommandeCreee(e), 'doublon', 'même id ignoré');
      const res = await ctx
        .http()
        .get(`/commandes/${commandeId}/course`)
        .set(en(CLIENT, 'client'))
        .expect(200);
      assert.match(res.body.codeRemise, /^[0-9]{4}$/);
      assert.equal(res.body.statut, 'a_attribuer');
      assert.equal(res.body.restaurantNom, 'Chez Mama Dschang');
      assert.equal(res.body.adresse, ADRESSE.adresse);
      assert.equal(res.body.telephoneClient, ADRESSE.telephone);
      assert.equal(res.body.aEncaisser, 3000);
      assert.equal(res.body.fraisLivraison, 500);
      assert.equal(res.body.essaisCodeRestants, 5);
      assert.deepEqual(
        res.body.historique.map((h: { statut: string }) => h.statut),
        ['a_attribuer'],
      );
      const evts = await ctx.evenements();
      assert.deepEqual(
        evts.map((x) => [x.sujet, x.donnees, x.correlationId]),
        [
          [
            'livraisons.course.statut_change',
            {
              courseId: res.body.id,
              commandeId,
              restaurantId: RESTAURANT,
              clientId: CLIENT,
              ancien: null,
              nouveau: 'a_attribuer',
            },
            'req-1',
          ],
        ],
      );
      // Le code n'est jamais stocké en clair.
      const brut = await courses(ctx).un({ _id: res.body.id });
      assert.ok(!String(brut!.code_chiffre).includes(res.body.codeRemise));
    });

    test('autres modes ignorés ; Commandes injoignable : course créée, adresse complétée plus tard', async () => {
      assert.equal(
        await ctx.courses.surCommandeCreee(
          evenementCommandeCreee(randomUUID(), { mode: 'emporter' }),
        ),
        'ignore',
      );
      const commandeId = randomUUID();
      ctx.sources.commandesIndisponibles = true;
      assert.equal(
        await ctx.courses.surCommandeCreee(
          evenementCommandeCreee(commandeId, { modePaiement: 'mobile_money' }),
        ),
        'creee',
      );
      let res = await ctx
        .http()
        .get(`/commandes/${commandeId}/course`)
        .set(en(CLIENT, 'client'))
        .expect(200);
      assert.equal(res.body.adresse, undefined);
      assert.equal(res.body.aEncaisser, 0, 'Mobile Money : rien à encaisser');
      ctx.sources.commandesIndisponibles = false;
      ctx.sources.commande(commandeId, 'recue', 0);
      res = await ctx
        .http()
        .get(`/commandes/${commandeId}/course`)
        .set(en(CLIENT, 'client'))
        .expect(200);
      assert.equal(res.body.quartier, 'Foto');
    });

    test('commande annulée : course annulée ; récupérée : inchangée', async () => {
      const c = await nouvelleCourse(ctx);
      assert.equal(
        await ctx.courses.surStatutCommande(evenementStatutCommande(c.commandeId, 'acceptee')),
        'ignore',
      );
      assert.equal(
        await ctx.courses.surStatutCommande(evenementStatutCommande(c.commandeId, 'annulee')),
        'annulee',
      );
      const res = await ctx
        .http()
        .get(`/commandes/${c.commandeId}/course`)
        .set(en(CLIENT, 'client'))
        .expect(200);
      assert.equal(res.body.statut, 'annulee');
      assert.equal(res.body.codeRemise, undefined, 'plus de code sur une course terminée');
      assert.equal(
        await ctx.courses.surStatutCommande(evenementStatutCommande(c.commandeId, 'refusee')),
        'ignore',
      );
    });
  });

  describe('visibilité du code de remise', () => {
    test('client seulement ; ni le livreur, ni le restaurateur, ni l’admin ; 404 pour les autres', async () => {
      await independantRattache(ctx);
      const c = await nouvelleCourse(ctx);
      await attribuer(c.id).expect(200);
      const url = `/commandes/${c.commandeId}/course`;
      for (const [qui, role] of [
        [INDEPENDANT, 'livreur'],
        [PROPRIETAIRE, 'restaurateur'],
        [ADMIN, 'admin'],
      ] as const) {
        const r = await ctx.http().get(url).set(en(qui, role)).expect(200);
        assert.equal(r.body.codeRemise, undefined, `${role} ne voit pas le code`);
        assert.equal(r.body.adresse, ADRESSE.adresse);
      }
      for (const [qui, role] of [
        [AUTRE_PROPRIETAIRE, 'restaurateur'],
        [AUTRE_INDEPENDANT, 'livreur'],
        [randomUUID(), 'client'],
      ] as const) {
        assert.equal(
          (await ctx.http().get(url).set(en(qui, role))).body.code,
          'COURSE_INTROUVABLE',
        );
      }
      const mesCourses = await ctx
        .http()
        .get('/livreurs/moi/courses?enCours=true')
        .set(en(INDEPENDANT, 'livreur'))
        .expect(200);
      assert.equal(mesCourses.body.length, 1);
      assert.equal(mesCourses.body[0].codeRemise, undefined);
      const interne = await ctx.app.get(RepondeurRequetes).lireCourse({ courseId: c.id });
      assert.equal((interne as { codeRemise?: string }).codeRemise, undefined);
      assert.equal((interne as { statut: string }).statut, 'proposee');
    });
  });

  describe('double confirmation : plat remis, plat récupéré', () => {
    const remettre = (courseId: string, qui = PROPRIETAIRE, role = 'restaurateur') =>
      ctx.http().post(`/courses/${courseId}/remise`).set(en(qui, role));
    const remises = async () =>
      (await ctx.evenements())
        .filter((e) => e.sujet === 'livraisons.course.plat_remis')
        .map((e) => (e.donnees as { dejaRecupere: boolean }).dejaRecupere);

    test('le restaurant remet, puis le livreur confirme ; une seule fois', async () => {
      const c = await courseAcceptee();
      const r = await remettre(c.id).expect(200);
      assert.equal(r.body.statut, 'acceptee', 'le livreur n’a pas encore confirmé');
      assert.ok(r.body.platRemisLe);
      assert.equal((await remettre(c.id).expect(200)).body.platRemisLe, r.body.platRemisLe);
      const s = await statut(c.id, { statut: 'recuperee' }).expect(200);
      assert.equal(s.body.platRemisLe, r.body.platRemisLe);
      assert.deepEqual(await remises(), [false]);
    });

    test('le livreur peut confirmer en premier', async () => {
      const c = await courseAcceptee();
      await statut(c.id, { statut: 'recuperee' }).expect(200);
      assert.ok((await remettre(c.id).expect(200)).body.platRemisLe);
      assert.deepEqual(await remises(), [true]);
    });

    test('refusée : plat pas prêt, course sans livreur, autre personne ; oubliée si le livreur renonce', async () => {
      const c = await courseAcceptee();
      ctx.sources.commande(c.commandeId, 'en_preparation');
      await remettre(c.id).expect(409);
      ctx.sources.commande(c.commandeId, 'prete');
      assert.equal(
        (await remettre(c.id, AUTRE_PROPRIETAIRE).expect(403)).body.code,
        'NON_PROPRIETAIRE',
      );
      await remettre(c.id, INDEPENDANT, 'livreur').expect(403);
      await remettre(c.id).expect(200);
      const rendue = await statut(c.id, { statut: 'a_attribuer' }).expect(200);
      assert.equal(rendue.body.platRemisLe, undefined);
      await remettre(c.id).expect(409);
    });

    test('le livreur voit l’heure prévue du plat, puis qu’il est prêt', async () => {
      const c = await courseAcceptee();
      const lire = async () =>
        (await ctx.http().get('/livreurs/moi/courses').set(en(INDEPENDANT, 'livreur')).expect(200))
          .body[0];
      assert.equal((await lire()).platPret, false);
      const preteVers = '2026-12-29T12:40:00.000Z';
      const estimation: Evenement<'commandes.commande.estimation_change'> = {
        id: randomUUID(),
        sujet: 'commandes.commande.estimation_change',
        version: 1,
        produitLe: new Date().toISOString(),
        donnees: {
          commandeId: c.commandeId,
          restaurantId: RESTAURANT,
          clientId: CLIENT,
          mode: 'livraison',
          cause: 'acceptation',
          preteVers,
          arriveeVers: '2026-12-29T13:05:00.000Z',
        },
      };
      assert.equal(
        await traiterEvenementCommande(ctx.courses, estimation, ctx.ponctualite),
        'applique',
      );
      assert.equal(
        await traiterEvenementCommande(ctx.courses, estimation, ctx.ponctualite),
        'doublon',
      );
      assert.equal((await lire()).preteVers, preteVers);
      await ctx.courses.surStatutCommande(
        evenementStatutCommande(c.commandeId, 'prete', 'en_preparation'),
      );
      assert.equal((await lire()).platPret, true);
    });
  });

  describe('position du livreur', () => {
    const envoyer = (courseId: string, corps: object, qui = INDEPENDANT) =>
      ctx.http().put(`/courses/${courseId}/position`).set(en(qui, 'livreur')).send(corps);
    const lire = async (commandeId: string) =>
      (
        await ctx
          .http()
          .get(`/commandes/${commandeId}/course`)
          .set(en(CLIENT, 'client'))
          .expect(200)
      ).body;

    test('suivie par le client pendant la course, puis effacée à la livraison', async () => {
      const c = await courseAcceptee();
      assert.equal((await lire(c.commandeId)).positionLivreur, undefined);
      await envoyer(c.id, { lat: 5.4469, lng: 10.0533 }).expect(204);
      const p = (await lire(c.commandeId)).positionLivreur;
      assert.deepEqual([p.lat, p.lng], [5.4469, 10.0533]);
      assert.ok(Math.abs(Date.now() - Date.parse(p.le)) < 60_000);

      await statut(c.id, { statut: 'recuperee' }).expect(200);
      assert.equal((await lire(c.commandeId)).positionLivreur.lat, 5.4469, 'gardée en route');
      await envoyer(c.id, { lat: 5.45, lng: 10.06 }).expect(204);
      const course = await lire(c.commandeId);
      assert.equal(course.positionLivreur.lat, 5.45, 'seule la dernière position est gardée');

      await statut(c.id, { statut: 'livree', codeRemise: course.codeRemise }).expect(200);
      assert.equal((await lire(c.commandeId)).positionLivreur, undefined);
      const brut = await courses(ctx).un(
        { _id: c.id },
        { projection: { _id: 0, livreur_lat: 1, livreur_lng: 1, livreur_position_le: 1 } },
      );
      assert.deepEqual(brut, {
        livreur_lat: null,
        livreur_lng: null,
        livreur_position_le: null,
      });
      assert.equal(
        (await envoyer(c.id, { lat: 5.45, lng: 10.06 }).expect(409)).body.code,
        'TRANSITION_INTERDITE',
      );
    });

    test('livreur de la course seulement ; coordonnées valides ; effacée si la course est abandonnée', async () => {
      const c = await courseAcceptee();
      const p = { lat: 5.4469, lng: 10.0533 };
      for (const qui of [AUTRE_INDEPENDANT, CLIENT, PROPRIETAIRE]) {
        assert.equal((await envoyer(c.id, p, qui).expect(404)).body.code, 'COURSE_INTROUVABLE');
      }
      for (const corps of [{}, { lat: 95, lng: 10 }, { lat: '5.4', lng: 10 }]) {
        assert.equal((await envoyer(c.id, corps).expect(400)).body.code, 'VALIDATION');
      }
      await envoyer(c.id, p).expect(204);
      await statut(c.id, { statut: 'a_attribuer' }).expect(200);
      assert.equal((await lire(c.commandeId)).positionLivreur, undefined);
    });

    test('refusée tant que la course n’est que proposée', async () => {
      await independantRattache(ctx);
      const c = await nouvelleCourse(ctx);
      await attribuer(c.id).expect(200);
      await envoyer(c.id, { lat: 5.4469, lng: 10.0533 }).expect(409);
    });
  });

  describe('attribution', () => {
    test('règles : livreur introuvable, non validé, non rattaché, indisponible ; propriétaire seulement', async () => {
      const c = await nouvelleCourse(ctx);
      assert.equal((await attribuer(c.id, randomUUID())).body.code, 'LIVREUR_INTROUVABLE');
      await ctx
        .http()
        .post('/livreurs')
        .set(en(AUTRE_INDEPENDANT, 'client'))
        .send({ nom: 'A', telephone: '+237670000009', pieceIdentiteUrl: 'https://x.cm/p.jpg' })
        .expect(201);
      assert.equal((await attribuer(c.id, AUTRE_INDEPENDANT)).body.code, 'LIVREUR_NON_VALIDE');
      await ctx
        .http()
        .post(`/admin/livreurs/${AUTRE_INDEPENDANT}/decision`)
        .set(en(ADMIN, 'admin'))
        .send({ decision: 'valide' })
        .expect(200);
      assert.equal((await attribuer(c.id, AUTRE_INDEPENDANT)).body.code, 'LIVREUR_NON_RATTACHE');
      await independantRattache(ctx);
      await ctx
        .http()
        .put('/livreurs/moi/disponibilite')
        .set(en(INDEPENDANT))
        .send({ disponible: false })
        .expect(200);
      assert.equal((await attribuer(c.id)).body.code, 'LIVREUR_INDISPONIBLE');
      await ctx
        .http()
        .put('/livreurs/moi/disponibilite')
        .set(en(INDEPENDANT))
        .send({ disponible: true })
        .expect(200);
      assert.equal(
        (await attribuer(c.id, INDEPENDANT, AUTRE_PROPRIETAIRE)).body.code,
        'NON_PROPRIETAIRE',
      );
      assert.equal((await attribuer(c.id, INDEPENDANT, CLIENT, 'client')).body.code, 'ROLE_REQUIS');
      const ok = await attribuer(c.id).expect(200);
      assert.equal(ok.body.statut, 'proposee');
      assert.equal(ok.body.livreurNom, 'Paul Livreur');
    });

    test('livreur du restaurant ; proposition redirigée ; fin de collaboration remet a_attribuer', async () => {
      const colId = await independantRattache(ctx);
      const propre = await ctx
        .http()
        .post(`/restaurants/${RESTAURANT}/livreurs`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ nom: 'Jean', telephone: '+237699000005' });
      await ctx
        .http()
        .put('/livreurs/moi/disponibilite')
        .set(en(propre.body.id))
        .send({ disponible: true })
        .expect(200);
      const c = await nouvelleCourse(ctx);
      await attribuer(c.id).expect(200);
      const redirigee = await attribuer(c.id, propre.body.id).expect(200);
      assert.equal(redirigee.body.livreurId, propre.body.id);
      assert.deepEqual(
        redirigee.body.historique.map((h: { statut: string }) => h.statut),
        ['a_attribuer', 'proposee', 'a_attribuer', 'proposee'],
      );
      // L'ancien livreur ne peut plus accepter.
      assert.equal((await statut(c.id, { statut: 'acceptee' })).body.code, 'COURSE_INTROUVABLE');

      const c2 = await nouvelleCourse(ctx);
      await attribuer(c2.id).expect(200);
      await ctx
        .http()
        .post(`/collaborations/${colId}/statut`)
        .set(en(PROPRIETAIRE, 'restaurateur'))
        .send({ statut: 'terminee' })
        .expect(200);
      const lue = await ctx
        .http()
        .get(`/commandes/${c2.commandeId}/course`)
        .set(en(PROPRIETAIRE, 'restaurateur'));
      assert.equal(lue.body.statut, 'a_attribuer');
      assert.equal(lue.body.livreurId, undefined);
    });
  });

  describe('parcours du livreur', () => {
    test('accepter, récupérer (commande prête), livrer avec le bon code ; événements', async () => {
      await independantRattache(ctx);
      const c = await nouvelleCourse(ctx);
      await attribuer(c.id).expect(200);
      await statut(c.id, { statut: 'acceptee' }).expect(200);
      // Commande pas encore prête.
      ctx.sources.commande(c.commandeId, 'en_preparation');
      const tot = await statut(c.id, { statut: 'recuperee' });
      assert.equal(tot.status, 409);
      assert.equal(tot.body.details.commande, 'en_preparation');
      ctx.sources.commandesIndisponibles = true;
      assert.equal((await statut(c.id, { statut: 'recuperee' })).status, 503);
      ctx.sources.commandesIndisponibles = false;
      ctx.sources.commande(c.commandeId, 'prete');
      await statut(c.id, { statut: 'recuperee' }).expect(200);
      assert.equal((await statut(c.id, { statut: 'livree' })).body.code, 'VALIDATION');
      const fin = await statut(c.id, { statut: 'livree', codeRemise: c.codeRemise }).expect(200);
      assert.equal(fin.body.statut, 'livree');
      const changements = (await ctx.evenements())
        .filter((e) => e.sujet === 'livraisons.course.statut_change')
        .map((e) => [
          (e.donnees as { ancien: unknown }).ancien,
          (e.donnees as { nouveau: unknown }).nouveau,
          (e.donnees as { livreurId?: string }).livreurId,
        ]);
      assert.deepEqual(changements, [
        [null, 'a_attribuer', undefined],
        ['a_attribuer', 'proposee', INDEPENDANT],
        ['proposee', 'acceptee', INDEPENDANT],
        ['acceptee', 'recuperee', INDEPENDANT],
        ['recuperee', 'livree', INDEPENDANT],
      ]);
    });

    test('refus puis abandon reviennent à a_attribuer ; statuts réservés', async () => {
      await independantRattache(ctx);
      const c = await nouvelleCourse(ctx);
      await attribuer(c.id).expect(200);
      const refus = await statut(c.id, { statut: 'a_attribuer' }).expect(200);
      assert.equal(refus.body.statut, 'a_attribuer');
      await attribuer(c.id).expect(200);
      await statut(c.id, { statut: 'acceptee' }).expect(200);
      assert.equal((await statut(c.id, { statut: 'annulee' })).body.code, 'TRANSITION_INTERDITE');
      assert.equal((await statut(c.id, { statut: 'proposee' })).body.code, 'TRANSITION_INTERDITE');
      assert.equal(
        (await statut(c.id, { statut: 'livree', codeRemise: c.codeRemise })).body.code,
        'TRANSITION_INTERDITE',
        'pas sans récupération',
      );
      assert.equal(
        (await statut(c.id, { statut: 'acceptee' }, CLIENT, 'client')).body.code,
        'ROLE_REQUIS',
      );
      const abandon = await statut(c.id, { statut: 'a_attribuer' }).expect(200);
      assert.equal(abandon.body.livreurId, undefined);
      // Le restaurateur peut retirer une proposition.
      await attribuer(c.id).expect(200);
      const retrait = await statut(
        c.id,
        { statut: 'a_attribuer' },
        PROPRIETAIRE,
        'restaurateur',
      ).expect(200);
      assert.equal(retrait.body.statut, 'a_attribuer');
      assert.equal(
        (await statut(c.id, { statut: 'acceptee' }, PROPRIETAIRE, 'restaurateur')).body.code,
        'TRANSITION_INTERDITE',
      );
    });

    test('code de remise : 5 essais, puis 429 jusqu’à la réinitialisation par le restaurateur', async () => {
      const c = await courseAcceptee();
      await statut(c.id, { statut: 'recuperee' }).expect(200);
      const faux = c.codeRemise === '0000' ? '0001' : '0000';
      for (let restant = 4; restant >= 0; restant--) {
        const r = await statut(c.id, { statut: 'livree', codeRemise: faux });
        assert.equal(r.status, 422);
        assert.equal(r.body.code, 'CODE_REMISE_INVALIDE');
        assert.equal(r.body.details.essaisRestants, restant);
      }
      const bloque = await statut(c.id, { statut: 'livree', codeRemise: c.codeRemise });
      assert.equal(bloque.status, 429, 'même le bon code est refusé une fois bloqué');
      assert.equal(bloque.body.code, 'TROP_D_ESSAIS_CODE');
      const client = await ctx
        .http()
        .get(`/commandes/${c.commandeId}/course`)
        .set(en(CLIENT, 'client'));
      assert.equal(client.body.essaisCodeRestants, 0);
      assert.equal(client.body.codeRemise, c.codeRemise, 'le client garde son code');

      const url = `/courses/${c.id}/code/reinitialisation`;
      assert.equal(
        (await ctx.http().post(url).set(en(INDEPENDANT, 'livreur'))).body.code,
        'ROLE_REQUIS',
      );
      assert.equal(
        (await ctx.http().post(url).set(en(AUTRE_PROPRIETAIRE, 'restaurateur'))).body.code,
        'NON_PROPRIETAIRE',
      );
      ctx.publicateur.publies = [];
      await ctx.outbox.vider();
      ctx.publicateur.publies = [];
      const reinit = await ctx.http().post(url).set(en(PROPRIETAIRE, 'restaurateur')).expect(200);
      assert.equal(reinit.body.essaisCodeRestants, 5);
      assert.equal(reinit.body.statut, 'recuperee');
      const evts = await ctx.evenements();
      assert.deepEqual(
        evts.map((e) => [
          e.sujet,
          (e.donnees as { ancien: unknown }).ancien,
          (e.donnees as { nouveau: unknown }).nouveau,
        ]),
        [['livraisons.course.statut_change', 'recuperee', 'recuperee']],
      );
      await statut(c.id, { statut: 'livree', codeRemise: c.codeRemise }).expect(200);
      assert.equal(
        (await ctx.http().post(url).set(en(ADMIN, 'admin'))).body.code,
        'TRANSITION_INTERDITE',
      );
    });
  });

  describe('gains et requêtes internes', () => {
    test('gains par restaurant sur la période, espèces encaissées', async () => {
      for (const especes of [undefined, 2500]) {
        const c = await (async () => {
          const course = await nouvelleCourse(ctx);
          return course;
        })();
        if (especes === undefined) await independantRattache(ctx);
        await attribuer(c.id).expect(200);
        await statut(c.id, { statut: 'acceptee' }).expect(200);
        ctx.sources.commande(c.commandeId, 'prete');
        await statut(c.id, { statut: 'recuperee' }).expect(200);
        await statut(c.id, {
          statut: 'livree',
          codeRemise: c.codeRemise,
          ...(especes ? { especesEncaissees: especes } : {}),
        }).expect(200);
      }
      const jour = new Date(Date.now() + 3600_000).toISOString().slice(0, 10);
      const g = await ctx
        .http()
        .get(`/livreurs/moi/gains?du=${jour}&au=${jour}`)
        .set(en(INDEPENDANT, 'livreur'))
        .expect(200);
      assert.deepEqual(g.body, {
        total: 1000,
        especesEncaissees: 5500,
        // Le livreur garde ses 500 F sur chaque commande en espèces ; la plateforme n'a rien à verser.
        especesARemettre: 4500,
        verse: 0,
        enAttente: 0,
        parRestaurant: [
          {
            restaurantId: RESTAURANT,
            restaurantNom: 'Chez Mama Dschang',
            courses: 2,
            gains: 1000,
            especesARemettre: 4500,
          },
        ],
      });
      const vide = await ctx
        .http()
        .get('/livreurs/moi/gains?du=2020-01-01&au=2020-01-31')
        .set(en(INDEPENDANT, 'livreur'));
      assert.deepEqual(vide.body, {
        total: 0,
        especesEncaissees: 0,
        especesARemettre: 0,
        verse: 0,
        enAttente: 0,
        parRestaurant: [],
      });
      assert.equal(
        (
          await ctx
            .http()
            .get('/livreurs/moi/gains?du=2026-01-01&au=2027-02-01')
            .set(en(INDEPENDANT))
        ).status,
        400,
      );
      assert.equal(
        (
          await ctx
            .http()
            .get('/livreurs/moi/gains?du=2026-02-01&au=2026-01-01')
            .set(en(INDEPENDANT))
        ).status,
        400,
      );
    });

    test('livraisons.restaurant.livreurs : livreurs validés et rattachés ; livraisons.course.lire', async () => {
      const repondeur = ctx.app.get(RepondeurRequetes);
      await independantRattache(ctx);
      assert.deepEqual(await repondeur.livreursDuRestaurant({ restaurantId: RESTAURANT }), {
        livreurs: [
          { livreurId: INDEPENDANT, nom: 'Paul Livreur', type: 'independant', disponible: true },
        ],
      });
      await ctx
        .http()
        .post(`/admin/livreurs/${INDEPENDANT}/decision`)
        .set(en(ADMIN, 'admin'))
        .send({ decision: 'suspendu', motif: 'x' })
        .expect(200);
      assert.deepEqual(await repondeur.livreursDuRestaurant({ restaurantId: RESTAURANT }), {
        livreurs: [],
      });
      assert.deepEqual(await repondeur.livreursDuRestaurant({ restaurantId: 'x' }), {
        erreur: { code: 'VALIDATION' },
      });
      assert.deepEqual(await repondeur.lireCourse({ courseId: randomUUID() }), {
        erreur: { code: 'COURSE_INTROUVABLE' },
      });
    });
  });
});
