import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { MAX_PAR_HEURE } from '../src/avis/commentaires.service.js';
import {
  ADMIN,
  AUTRE_CLIENT,
  CLIENT,
  commentaires,
  demarrer,
  en,
  evenement,
  JUS_FOLERE,
  NDOLE,
  PROPRIETAIRE,
  RESTAURANT,
  venteTerminee,
  type Contexte,
} from './outils.js';

describe('commentaires', () => {
  let ctx: Contexte;
  const http = () => request(ctx.app.getHttpServer());
  const url = `/restaurants/${RESTAURANT}/commentaires`;

  before(async () => {
    ctx = await demarrer();
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.vider();
    await venteTerminee(ctx, CLIENT, { id: NDOLE, nom: 'Ndolé' });
  });

  const publier = (corps: object, qui = CLIENT, ...roles: string[]) =>
    http()
      .post(url)
      .set(en(qui, 'client', ...roles))
      .send(corps);
  const surPlat = (texte = 'Très bon', platId = NDOLE) => ({ cible: 'plat', platId, texte });
  const lister = (q = '', qui?: string) => {
    const r = http().get(url + q);
    return qui ? r.set(en(qui, 'client')) : r;
  };
  const sujets = async () => (await ctx.evenements()).map((e) => e.sujet);

  test('un client commente un plat commandé ; pas un plat jamais commandé', async () => {
    const res = await publier(surPlat());
    assert.equal(res.status, 201, JSON.stringify(res.body));
    assert.equal(res.body.platNom, 'Ndolé');
    assert.equal(res.body.auteurNom, 'Amina N.');
    assert.equal(res.body.auteurType, 'client');
    assert.equal((await publier(surPlat('x', JUS_FOLERE))).body.code, 'COMMANDE_REQUISE');
    assert.equal((await publier(surPlat(), AUTRE_CLIENT)).body.code, 'COMMANDE_REQUISE');

    const liste = await lister(`?cible=plat&platId=${NDOLE}`, CLIENT);
    assert.equal(liste.body.total, 1);
    assert.equal(liste.body.peutCommenter, true);
    assert.equal((await lister(`?cible=plat&platId=${NDOLE}`)).body.peutCommenter, false);
    assert.equal((await lister(`?cible=plat&platId=${JUS_FOLERE}`)).body.total, 0);
  });

  test('la livraison se commente après une livraison, pas après un repas sur place', async () => {
    assert.equal((await publier({ cible: 'livraison', texte: 'Rapide' })).status, 201);
    await venteTerminee(ctx, AUTRE_CLIENT, { id: NDOLE, nom: 'Ndolé' }, 'sur_place');
    const refus = await publier({ cible: 'livraison', texte: 'Lent' }, AUTRE_CLIENT);
    assert.equal(refus.body.code, 'COMMANDE_REQUISE');
    // Une commande pas encore terminée ne suffit pas.
    await venteTerminee(ctx, PROPRIETAIRE, { id: NDOLE, nom: 'Ndolé' }, 'livraison', 'en_route');
    assert.equal((await publier(surPlat(), PROPRIETAIRE)).body.code, 'COMMANDE_REQUISE');
  });

  test('réponses sur un seul niveau ; le restaurant répond sous son nom', async () => {
    const racine = (await publier(surPlat())).body.id;
    const r1 = await publier({ parentId: racine, texte: 'Merci !' }, PROPRIETAIRE, 'restaurateur');
    assert.equal(r1.status, 201, JSON.stringify(r1.body));
    assert.equal(r1.body.auteurType, 'restaurant');
    assert.equal(r1.body.auteurNom, 'Chez Mama Dschang');
    // Répondre sans avoir commandé, à une réponse : même conversation.
    const r2 = await publier({ parentId: r1.body.id, texte: 'Il y en a ?' }, AUTRE_CLIENT);
    assert.equal(r2.body.parentId, racine);
    const e = (await ctx.evenements()).at(-1)!.donnees as { parentAuteurId: string };
    assert.equal(e.parentAuteurId, PROPRIETAIRE);

    const { body } = await lister();
    assert.equal(body.total, 1);
    assert.deepEqual(
      body.elements[0].reponses.map((r: { texte: string }) => r.texte),
      ['Merci !', 'Il y en a ?'],
    );
  });

  test('le restaurateur ne lance pas de commentaire sur son propre restaurant', async () => {
    await venteTerminee(ctx, PROPRIETAIRE, { id: NDOLE, nom: 'Ndolé' });
    const res = await publier(surPlat(), PROPRIETAIRE, 'restaurateur');
    assert.equal(res.body.code, 'PROPRE_RESTAURANT');
  });

  test('« J’aime » : un par personne, retirable', async () => {
    const { id } = (await publier(surPlat())).body;
    const aimer = (qui: string) =>
      http().put(`/commentaires/${id}/jaime`).set(en(qui, 'client')).expect(204);
    await aimer(CLIENT);
    await aimer(AUTRE_CLIENT);
    await aimer(AUTRE_CLIENT);
    const lu = (await lister('', AUTRE_CLIENT)).body.elements[0];
    assert.deepEqual([lu.nombreJaime, lu.jaime], [2, true]);
    await http().delete(`/commentaires/${id}/jaime`).set(en(AUTRE_CLIENT, 'client')).expect(204);
    const apres = (await lister('', AUTRE_CLIENT)).body.elements[0];
    assert.deepEqual([apres.nombreJaime, apres.jaime], [1, false]);
  });

  test('seul l’auteur corrige ou supprime ; supprimer efface le texte', async () => {
    const { id } = (await publier(surPlat())).body;
    const corriger = (qui: string) =>
      http().put(`/commentaires/${id}`).set(en(qui, 'client')).send({ texte: 'Excellent' });
    assert.equal((await corriger(AUTRE_CLIENT)).body.code, 'NON_AUTEUR');
    const ok = await corriger(CLIENT);
    assert.deepEqual([ok.body.texte, ok.body.modifie], ['Excellent', true]);
    const refus = await http().delete(`/commentaires/${id}`).set(en(AUTRE_CLIENT, 'client'));
    assert.equal(refus.status, 403);
    await http().delete(`/commentaires/${id}`).set(en(CLIENT, 'client')).expect(204);
    assert.equal((await lister()).body.total, 0);
    assert.equal((await commentaires(ctx).un({ _id: id }))!.texte, '');
  });

  test('signalement puis retrait par l’admin : motif, conversation cachée, auteur prévenu', async () => {
    const { id } = (await publier(surPlat('insulte'))).body;
    await publier({ parentId: id, texte: 'oh' }, AUTRE_CLIENT);
    const signaler = (qui: string) =>
      http()
        .post('/signalements')
        .set(en(qui, 'client'))
        .send({ type: 'commentaire', contenuId: id, motif: 'insulte' })
        .expect(204);
    await signaler(AUTRE_CLIENT);
    await signaler(AUTRE_CLIENT);
    await signaler(PROPRIETAIRE);
    assert.equal((await sujets()).filter((s) => s === 'avis.contenu.signale').length, 1);

    const signales = () => http().get('/admin/commentaires?signales=true').set(en(ADMIN, 'admin'));
    assert.deepEqual((await signales()).body[0].signalements, ['insulte', 'insulte']);
    const moderer = (corps: object, role = 'admin') =>
      http().post(`/admin/commentaires/${id}/moderation`).set(en(ADMIN, role)).send(corps);
    assert.equal((await moderer({ statut: 'masque' })).body.code, 'MOTIF_REQUIS');
    assert.equal((await moderer({ statut: 'masque', motif: 'x' }, 'client')).status, 403);
    assert.equal((await moderer({ statut: 'masque', motif: 'Insultes' })).status, 200);
    assert.equal((await lister()).body.total, 0);
    assert.equal((await signales()).body.length, 0);
    const retire = (await ctx.evenements()).at(-1)!;
    assert.equal(retire.sujet, 'avis.contenu.retire');
    assert.equal((retire.donnees as { auteurId: string }).auteurId, CLIENT);
    // Ni l'auteur ni un lecteur n'agit plus sur un commentaire retiré.
    const corrige = await http()
      .put(`/commentaires/${id}`)
      .set(en(CLIENT, 'client'))
      .send({ texte: 'autre' });
    assert.equal(corrige.status, 404);
    assert.equal((await publier({ parentId: id, texte: 'x' }, AUTRE_CLIENT)).status, 404);

    await moderer({ statut: 'publie' });
    assert.equal((await lister()).body.total, 1);
  });

  test('limite par heure', async () => {
    for (let i = 0; i < MAX_PAR_HEURE; i++) await publier(surPlat(`n° ${i}`)).expect(201);
    assert.equal((await publier(surPlat())).status, 429);
  });

  test('texte vide, cible inconnue, plat manquant : 400 ; sans identité : 401', async () => {
    assert.equal((await publier(surPlat('  '))).status, 400);
    assert.equal((await publier({ cible: 'autre', texte: 'x' })).status, 400);
    assert.equal((await publier({ cible: 'plat', texte: 'x' })).status, 400);
    assert.equal((await http().post(url).send(surPlat())).status, 401);
  });

  test('compte supprimé : ses commentaires et ses « J’aime » disparaissent', async () => {
    const { id } = (await publier(surPlat())).body;
    await venteTerminee(ctx, AUTRE_CLIENT, { id: NDOLE, nom: 'Ndolé' });
    const autre = (await publier(surPlat('Bien'), AUTRE_CLIENT)).body.id;
    await http().put(`/commentaires/${autre}/jaime`).set(en(CLIENT, 'client')).expect(204);
    await ctx.projection.appliquer(
      evenement('comptes.utilisateur.supprime', { utilisateurId: CLIENT, restaurantIds: [] }),
    );
    const { elements } = (await lister()).body;
    assert.equal(elements.length, 1);
    assert.equal(elements[0].nombreJaime, 0);
    const efface = (await commentaires(ctx).un({ _id: id }))!;
    assert.deepEqual([efface.texte, efface.auteur_nom], ['', null]);
  });
});
