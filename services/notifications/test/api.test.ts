import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import request from 'supertest';
import {
  ADMIN,
  AUTRE_CLIENT,
  boite,
  CLIENT,
  demarrer,
  en,
  evt,
  LIVREUR,
  PROPRIETAIRE,
  RESTAURANT,
  type Contexte,
} from './outils.js';

describe('API Notifications', () => {
  let ctx: Contexte;
  const http = () => request(ctx.app.getHttpServer());
  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.vider();
  });

  const notifierClient = async (n: number) => {
    for (let i = 0; i < n; i++) {
      await ctx.traitement.traiter(
        evt('commandes.commande.paiement_change', {
          commandeId: randomUUID(),
          restaurantId: RESTAURANT,
          clientId: CLIENT,
          ancien: 'en_attente',
          nouveau: 'reussi',
        }),
      );
    }
  };

  describe('appareils', () => {
    test('enregistrement idempotent par jeton ; un jeton repris change de propriétaire', async () => {
      await http()
        .post('/appareils')
        .set(en(CLIENT, 'client'))
        .send({ jetonFcm: 'j1', plateforme: 'android' })
        .expect(204);
      await http()
        .post('/appareils')
        .set(en(CLIENT, 'client'))
        .send({ jetonFcm: 'j1', plateforme: 'android' })
        .expect(204);
      await http()
        .post('/appareils')
        .set(en(AUTRE_CLIENT, 'client'))
        .send({ jetonFcm: 'j1', plateforme: 'ios' })
        .expect(204);
      const appareils = await ctx.base.acces
        .col('appareils')
        .trouver({}, { projection: { _id: 0, utilisateur_id: 1, plateforme: 1 } });
      assert.deepEqual(appareils, [{ utilisateur_id: AUTRE_CLIENT, plateforme: 'ios' }]);
    });

    test('corps invalide : 400 VALIDATION ; sans identité : 401', async () => {
      const r = await http()
        .post('/appareils')
        .set(en(CLIENT, 'client'))
        .send({ jetonFcm: '', plateforme: 'windows' });
      assert.equal(r.status, 400);
      assert.equal(r.body.code, 'VALIDATION');
      assert.deepEqual(Object.keys(r.body.details.champs).sort(), ['jetonFcm', 'plateforme']);
      const s = await http()
        .post('/appareils')
        .send({ jetonFcm: 'j', plateforme: 'web' })
        .set('Accept-Language', 'en');
      assert.deepEqual(s.body, { code: 'NON_AUTHENTIFIE', message: 'Authentication required.' });
      assert.equal(s.status, 401);
    });

    test('retrait : seulement son propre jeton', async () => {
      await http()
        .post('/appareils')
        .set(en(CLIENT, 'client'))
        .send({ jetonFcm: 'j:1/a', plateforme: 'web' });
      await http()
        .delete(`/appareils/${encodeURIComponent('j:1/a')}`)
        .set(en(AUTRE_CLIENT, 'client'))
        .expect(204);
      assert.equal(await ctx.base.acces.col('appareils').compter({}), 1);
      await http()
        .delete(`/appareils/${encodeURIComponent('j:1/a')}`)
        .set(en(CLIENT, 'client'))
        .expect(204);
      assert.equal(await ctx.base.acces.col('appareils').compter({}), 0);
    });
  });

  describe('boîte', () => {
    test('plus récentes d’abord, pagination, nonLues ; seulement les siennes', async () => {
      await notifierClient(3);
      const r = await http()
        .get('/notifications?page=1&taillePage=2')
        .set(en(CLIENT, 'client'))
        .expect(200);
      assert.equal(r.body.page, 1);
      assert.equal(r.body.taillePage, 2);
      assert.equal(r.body.total, 3);
      assert.equal(r.body.nonLues, 3);
      assert.equal(r.body.elements.length, 2);
      const [a, b] = r.body.elements;
      assert.ok(a.creeLe >= b.creeLe);
      assert.deepEqual(Object.keys(a).sort(), [
        'creeLe',
        'id',
        'lien',
        'lue',
        'texte',
        'titre',
        'type',
      ]);
      assert.equal(a.lue, false);
      const page2 = await http()
        .get('/notifications?page=2&taillePage=2')
        .set(en(CLIENT, 'client'));
      assert.equal(page2.body.elements.length, 1);
      const autre = await http().get('/notifications').set(en(AUTRE_CLIENT, 'client'));
      assert.deepEqual(autre.body, { elements: [], page: 1, taillePage: 20, total: 0, nonLues: 0 });
    });

    test('taillePage hors bornes : 400', async () => {
      const r = await http().get('/notifications?taillePage=51').set(en(CLIENT, 'client'));
      assert.equal(r.status, 400);
    });

    test('marquer lues : par ids (les siennes seulement), puis toutes', async () => {
      await notifierClient(3);
      const ids = (await http().get('/notifications').set(en(CLIENT, 'client'))).body.elements.map(
        (n: { id: string }) => n.id,
      );
      await http()
        .post('/notifications/lues')
        .set(en(AUTRE_CLIENT, 'client'))
        .send({ ids })
        .expect(204);
      await http()
        .post('/notifications/lues')
        .set(en(CLIENT, 'client'))
        .send({ ids: [ids[0]] })
        .expect(204);
      assert.equal((await http().get('/notifications').set(en(CLIENT, 'client'))).body.nonLues, 2);
      await http().post('/notifications/lues').set(en(CLIENT, 'client')).send({}).expect(204);
      assert.equal((await http().get('/notifications').set(en(CLIENT, 'client'))).body.nonLues, 0);
      const r = await http()
        .post('/notifications/lues')
        .set(en(CLIENT, 'client'))
        .send({ ids: ['x'] });
      assert.equal(r.status, 400);
    });
  });

  describe('annonces', () => {
    const annonce = {
      cible: 'client',
      titre: { fr: 'Fête de la musique', en: 'Music day' },
      texte: { fr: 'Livraison offerte ce soir', en: 'Free delivery tonight' },
    };

    test('réservées à l’admin : 403 ROLE_REQUIS', async () => {
      const r = await http().post('/admin/annonces').set(en(CLIENT, 'client')).send(annonce);
      assert.equal(r.status, 403);
      assert.equal(r.body.code, 'ROLE_REQUIS');
    });

    test('validation : cible et textes bilingues obligatoires', async () => {
      const r = await http()
        .post('/admin/annonces')
        .set(en(ADMIN, 'admin'))
        .send({ cible: 'tout le monde', titre: { fr: 'x' }, texte: 'y' });
      assert.equal(r.status, 400);
      assert.deepEqual(Object.keys(r.body.details.champs).sort(), [
        'cible',
        'texte',
        'texte.en',
        'texte.fr',
        'titre.en',
      ]);
    });

    test('202 { id }, publiée par l’outbox, puis distribuée à la cible dans la langue de chacun', async () => {
      // Utilisateurs connus : par Comptes, par leurs appels (X-Roles), par Livraisons.
      await ctx.traitement.traiter(
        evt('comptes.utilisateur.cree', { utilisateurId: CLIENT, roles: ['client'], langue: 'en' }),
      );
      await http().get('/notifications').set(en(AUTRE_CLIENT, 'client'));
      await ctx.traitement.traiter(
        evt('comptes.utilisateur.cree', {
          utilisateurId: PROPRIETAIRE,
          roles: ['restaurateur'],
          langue: 'fr',
        }),
      );
      await ctx.traitement.traiter(
        evt('livraisons.livreur.inscrit', { livreurId: LIVREUR, type: 'independant' }),
      );
      await http()
        .post('/appareils')
        .set(en(CLIENT, 'client'))
        .send({ jetonFcm: 'jc', plateforme: 'android' });

      const r = await http()
        .post('/admin/annonces')
        .set(en(ADMIN, 'admin'))
        .set('X-Request-Id', 'req-7')
        .send(annonce);
      assert.equal(r.status, 202);
      assert.match(r.body.id, /^[0-9a-f-]{36}$/);

      assert.equal(await ctx.outbox.vider(), 1);
      const publie = ctx.publicateur.publies[0] as Evenement<'notifications.annonce.publiee'>;
      assert.equal(publie.sujet, 'notifications.annonce.publiee');
      assert.equal(publie.correlationId, 'req-7');
      assert.deepEqual(publie.donnees, {
        annonceId: r.body.id,
        adminId: ADMIN,
        cible: 'client',
        titre: annonce.titre,
      });

      // Le consommateur du flux NOTIFICATIONS reçoit l'événement.
      assert.deepEqual(await ctx.traitement.traiter(publie), {
        statut: 'traite',
        notifications: 2,
      });
      assert.deepEqual(await boite(ctx.base, CLIENT), [
        {
          type: 'annonce',
          titre: 'Music day',
          texte: 'Free delivery tonight',
          lien: '/notifications',
        },
      ]);
      assert.equal((await boite(ctx.base, AUTRE_CLIENT))[0]!.titre, 'Fête de la musique');
      assert.deepEqual(await boite(ctx.base, PROPRIETAIRE), []);
      assert.deepEqual(await boite(ctx.base, LIVREUR), []);
      assert.deepEqual(
        ctx.envoyeur.envois.map((e) => [e.jeton, e.message.titre]),
        [['jc', 'Music day']],
      );
      assert.equal((await ctx.traitement.traiter(publie)).statut, 'doublon');
    });

    test('comptes.utilisateur.roles_modifies : la liste publiée remplace les rôles connus', async () => {
      await ctx.traitement.traiter(
        evt('comptes.utilisateur.cree', {
          utilisateurId: LIVREUR,
          roles: ['client'],
          langue: 'fr',
        }),
      );
      await ctx.traitement.traiter(
        evt('comptes.utilisateur.roles_modifies', { utilisateurId: LIVREUR, roles: ['livreur'] }),
      );
      await http()
        .post('/admin/annonces')
        .set(en(ADMIN, 'admin'))
        .send({ ...annonce, cible: 'livreur' })
        .expect(202);
      await http().post('/admin/annonces').set(en(ADMIN, 'admin')).send(annonce).expect(202);
      await ctx.outbox.vider();
      for (const e of ctx.publicateur.publies) await ctx.traitement.traiter(e);
      assert.equal((await boite(ctx.base, LIVREUR)).length, 1, 'l’annonce livreur seulement');
    });

    test('cible « tous » : chaque utilisateur connu, quel que soit son rôle', async () => {
      await ctx.traitement.traiter(
        evt('comptes.utilisateur.cree', { utilisateurId: CLIENT, roles: ['client'], langue: 'fr' }),
      );
      await ctx.traitement.traiter(
        evt('livraisons.livreur.inscrit', {
          livreurId: LIVREUR,
          type: 'restaurant',
          restaurantId: RESTAURANT,
        }),
      );
      await http()
        .post('/admin/annonces')
        .set(en(ADMIN, 'admin'))
        .send({ ...annonce, cible: 'tous' })
        .expect(202);
      await ctx.outbox.vider();
      const r = await ctx.traitement.traiter(ctx.publicateur.publies[0]!);
      assert.equal(r.notifications, 2, 'le client et le livreur');
    });
  });
});
