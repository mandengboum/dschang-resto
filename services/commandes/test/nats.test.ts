import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import type { Evenement } from '@resto/contracts';
import request from 'supertest';
import { RepondeurRequetes } from '../src/nats/repondeur.js';
import {
  TraitementPaiements,
  type EvenementPaiement,
} from '../src/paiements/traitement-paiements.js';
import {
  AUTRE_CLIENT,
  CLIENT,
  demarrer,
  en,
  NDOLE,
  RESTAURANT,
  VIDER,
  type Contexte,
} from './outils.js';

const evenement = (
  sujet: EvenementPaiement['sujet'],
  commandeId: string,
  id = randomUUID(),
): EvenementPaiement =>
  ({
    id,
    sujet,
    version: 1,
    produitLe: new Date().toISOString(),
    donnees:
      sujet === 'paiements.paiement.reussi'
        ? {
            paiementId: randomUUID(),
            commandeId,
            montant: 2500,
            operateur: 'mtn',
            referenceAgregateur: 'TEST-1',
          }
        : {
            paiementId: randomUUID(),
            commandeId,
            operateur: 'orange',
            raison: 'solde insuffisant',
          },
  }) as Evenement as EvenementPaiement;

describe('requêtes internes et événements de paiement', () => {
  let ctx: Contexte;
  let repondeur: RepondeurRequetes;
  let paiements: TraitementPaiements;

  before(async () => {
    ctx = await demarrer();
    repondeur = ctx.app.get(RepondeurRequetes);
    paiements = ctx.app.get(TraitementPaiements);
  });
  after(async () => {
    await ctx.fermer();
  });
  beforeEach(async () => {
    await ctx.base.pool.query(VIDER);
  });

  const commander = async (modePaiement = 'mobile_money') =>
    (
      await request(ctx.app.getHttpServer())
        .post('/commandes')
        .set(en(CLIENT, 'client'))
        .set('Idempotency-Key', randomUUID())
        .send({
          restaurantId: RESTAURANT,
          mode: 'emporter',
          modePaiement,
          lignes: [{ platId: NDOLE, quantite: 1 }],
        })
    ).body;

  const statutPaiement = async (id: string) =>
    (await ctx.base.pool.query('SELECT statut_paiement FROM commandes WHERE id = $1', [id])).rows[0]
      .statut_paiement;

  test('commandes.commande.lire renvoie la même Commande que l’API', async () => {
    const creee = await commander();
    const lue = await request(ctx.app.getHttpServer())
      .get(`/commandes/${creee.id}`)
      .set(en(CLIENT, 'client'));
    assert.deepEqual(await repondeur.lire({ commandeId: creee.id }), lue.body);
  });

  test('commandes.commande.lire : COMMANDE_INTROUVABLE et VALIDATION', async () => {
    assert.deepEqual(await repondeur.lire({ commandeId: randomUUID() }), {
      erreur: { code: 'COMMANDE_INTROUVABLE' },
    });
    assert.deepEqual(await repondeur.lire({ commandeId: 'pas-un-uuid' }), {
      erreur: { code: 'VALIDATION' },
    });
  });

  test('commandes.commande.montant : total pour le bon client seulement', async () => {
    const c = await commander();
    assert.deepEqual(await repondeur.montant({ commandeId: c.id, clientId: CLIENT }), {
      total: 2500,
      modePaiement: 'mobile_money',
      statut: 'recue',
    });
    assert.deepEqual(await repondeur.montant({ commandeId: c.id, clientId: AUTRE_CLIENT }), {
      erreur: { code: 'COMMANDE_INTROUVABLE' },
    });
  });

  test('paiement réussi : statutPaiement passe à reussi, une seule fois par id', async () => {
    const c = await commander();
    const e = evenement('paiements.paiement.reussi', c.id);
    assert.equal(await paiements.traiter(e), 'applique');
    assert.equal(await statutPaiement(c.id), 'reussi');
    assert.equal(await paiements.traiter(e), 'doublon');
  });

  test('chaque changement de statutPaiement publie commandes.commande.paiement_change', async () => {
    const c = await commander();
    await ctx.outbox.vider();
    ctx.publicateur.publies = [];
    const e = { ...evenement('paiements.paiement.echoue', c.id), correlationId: 'req-42' };
    await paiements.traiter(e);
    await paiements.traiter(e); // doublon : rien de plus
    await paiements.traiter(evenement('paiements.paiement.reussi', c.id));
    await paiements.traiter(evenement('paiements.paiement.echoue', c.id)); // ignoré : rien de plus
    await ctx.outbox.vider();
    assert.deepEqual(
      ctx.publicateur.publies.map((p) => [p.sujet, p.donnees, p.correlationId]),
      [
        [
          'commandes.commande.paiement_change',
          {
            commandeId: c.id,
            restaurantId: RESTAURANT,
            clientId: CLIENT,
            ancien: 'en_attente',
            nouveau: 'echoue',
          },
          'req-42',
        ],
        [
          'commandes.commande.paiement_change',
          {
            commandeId: c.id,
            restaurantId: RESTAURANT,
            clientId: CLIENT,
            ancien: 'echoue',
            nouveau: 'reussi',
          },
          undefined,
        ],
      ],
    );
  });

  test('paiement échoué puis réussi ; un échec tardif n’écrase pas un succès', async () => {
    const c = await commander();
    assert.equal(await paiements.traiter(evenement('paiements.paiement.echoue', c.id)), 'applique');
    assert.equal(await statutPaiement(c.id), 'echoue');
    assert.equal(await paiements.traiter(evenement('paiements.paiement.reussi', c.id)), 'applique');
    assert.equal(await paiements.traiter(evenement('paiements.paiement.echoue', c.id)), 'ignore');
    assert.equal(await statutPaiement(c.id), 'reussi');
  });

  test('remboursement : remplace un paiement réussi, et plus rien ne le remplace', async () => {
    const c = await commander();
    await paiements.traiter(evenement('paiements.paiement.reussi', c.id));
    assert.equal(
      await paiements.traiter(evenement('paiements.paiement.rembourse', c.id)),
      'applique',
    );
    assert.equal(await paiements.traiter(evenement('paiements.paiement.reussi', c.id)), 'ignore');
    assert.equal(await paiements.traiter(evenement('paiements.paiement.echoue', c.id)), 'ignore');
    assert.equal(await statutPaiement(c.id), 'rembourse');
  });

  test('commande inconnue ou en espèces : événement ignoré', async () => {
    assert.equal(
      await paiements.traiter(evenement('paiements.paiement.reussi', randomUUID())),
      'ignore',
    );
    const c = await commander('especes');
    assert.equal(await paiements.traiter(evenement('paiements.paiement.reussi', c.id)), 'ignore');
    assert.equal(await statutPaiement(c.id), 'a_encaisser');
  });
});
