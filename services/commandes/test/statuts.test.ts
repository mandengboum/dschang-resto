import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import type { ModeCommande, StatutCommande } from '@resto/contracts';
import {
  refusTransition,
  statutPaiementInitial,
  type EtatCommande,
} from '../src/domaine/statuts.js';

const code = (...args: Parameters<typeof refusTransition>) =>
  refusTransition(...args)?.code ?? null;

const etat = (statut: StatutCommande, mode: ModeCommande = 'sur_place'): EtatCommande => ({
  statut,
  mode,
  modePaiement: 'especes',
  statutPaiement: 'a_encaisser',
});

describe('machine à états des commandes', () => {
  test('parcours complet en livraison', () => {
    const chemin: StatutCommande[] = [
      'recue',
      'acceptee',
      'en_preparation',
      'prete',
      'en_route',
      'livree',
    ];
    for (let i = 1; i < chemin.length; i++) {
      assert.equal(code('gestionnaire', etat(chemin[i - 1]!, 'livraison'), chemin[i]!), null);
    }
  });

  test('parcours complet sur place et à emporter : prete → servie', () => {
    for (const mode of ['sur_place', 'emporter'] as const) {
      assert.equal(code('gestionnaire', etat('prete', mode), 'servie'), null);
      assert.equal(code('gestionnaire', etat('prete', mode), 'en_route'), 'TRANSITION_INTERDITE');
    }
  });

  test('en livraison, une commande prête ne peut pas être « servie »', () => {
    assert.equal(
      code('gestionnaire', etat('prete', 'livraison'), 'servie'),
      'TRANSITION_INTERDITE',
    );
  });

  test('pas de saut d’étape ni de retour en arrière', () => {
    assert.equal(code('gestionnaire', etat('recue'), 'prete'), 'TRANSITION_INTERDITE');
    assert.equal(code('gestionnaire', etat('en_preparation'), 'acceptee'), 'TRANSITION_INTERDITE');
    assert.equal(code('gestionnaire', etat('acceptee'), 'acceptee'), 'TRANSITION_INTERDITE');
  });

  test('les statuts finaux ne bougent plus', () => {
    for (const fin of ['refusee', 'livree', 'servie', 'annulee'] as const) {
      assert.equal(code('gestionnaire', etat(fin, 'livraison'), 'annulee'), 'TRANSITION_INTERDITE');
    }
  });

  test('le restaurateur peut refuser une commande reçue et annuler une commande acceptée', () => {
    assert.equal(code('gestionnaire', etat('recue'), 'refusee'), null);
    assert.equal(code('gestionnaire', etat('acceptee'), 'annulee'), null);
    assert.equal(code('gestionnaire', etat('en_preparation'), 'annulee'), 'TRANSITION_INTERDITE');
  });

  test('le client ne peut qu’annuler, et seulement une commande reçue', () => {
    assert.equal(code('client', etat('recue'), 'annulee'), null);
    assert.equal(code('client', etat('acceptee'), 'annulee'), 'TRANSITION_INTERDITE');
    assert.equal(code('client', etat('recue'), 'acceptee'), 'ROLE_REQUIS');
    assert.equal(code('client', etat('prete'), 'servie'), 'ROLE_REQUIS');
  });

  test('Mobile Money : acceptation seulement après paiement réussi', () => {
    const mm = (statutPaiement: EtatCommande['statutPaiement']): EtatCommande => ({
      statut: 'recue',
      mode: 'emporter',
      modePaiement: 'mobile_money',
      statutPaiement,
    });
    assert.equal(code('gestionnaire', mm('en_attente'), 'acceptee'), 'PAIEMENT_EN_ATTENTE');
    assert.equal(code('gestionnaire', mm('echoue'), 'acceptee'), 'PAIEMENT_EN_ATTENTE');
    assert.equal(code('gestionnaire', mm('reussi'), 'acceptee'), null);
    // Refuser ou annuler reste possible sans paiement.
    assert.equal(code('gestionnaire', mm('en_attente'), 'refusee'), null);
    assert.equal(code('client', mm('en_attente'), 'annulee'), null);
  });

  test('statut de paiement initial', () => {
    assert.equal(statutPaiementInitial('especes'), 'a_encaisser');
    assert.equal(statutPaiementInitial('mobile_money'), 'en_attente');
  });
});

describe('livraison et course (sprint 2)', () => {
  const LIVREUR = '0b000000-0000-4000-8000-000000000001';
  const AUTRE_LIVREUR = '0b000000-0000-4000-8000-000000000002';
  const enLivraison = (statut: StatutCommande, course?: EtatCommande['course']): EtatCommande => ({
    ...etat(statut, 'livraison'),
    ...(course ? { course } : {}),
  });

  test('le livreur de la course fait en_route puis livree, rien d’autre', () => {
    const c = { livreurId: LIVREUR, statut: 'acceptee' as const };
    assert.equal(code('livreur', enLivraison('prete', c), 'en_route', LIVREUR), null);
    assert.equal(
      code('livreur', enLivraison('en_route', { ...c, statut: 'recuperee' }), 'livree', LIVREUR),
      null,
    );
    assert.equal(code('livreur', enLivraison('recue', c), 'acceptee', LIVREUR), 'ROLE_REQUIS');
    assert.equal(code('livreur', enLivraison('prete', c), 'annulee', LIVREUR), 'ROLE_REQUIS');
  });

  test('un autre livreur, ou une course sans livreur, est refusé', () => {
    const c = { livreurId: LIVREUR, statut: 'acceptee' as const };
    assert.deepEqual(
      refusTransition('livreur', enLivraison('prete', c), 'en_route', AUTRE_LIVREUR),
      {
        code: 'TRANSITION_INTERDITE',
        raison: 'pas_le_livreur_de_la_course',
      },
    );
    const sansLivreur = enLivraison('prete', { statut: 'a_attribuer' });
    assert.equal(code('livreur', sansLivreur, 'en_route', LIVREUR), 'TRANSITION_INTERDITE');
    assert.equal(
      code('livreur', enLivraison('prete'), 'en_route', LIVREUR),
      'TRANSITION_INTERDITE',
    );
  });

  test('le restaurateur garde en_route/livree sans course attribuée (livreur hors application)', () => {
    assert.equal(code('gestionnaire', enLivraison('prete'), 'en_route'), null);
    assert.equal(
      code('gestionnaire', enLivraison('prete', { statut: 'a_attribuer' }), 'en_route'),
      null,
    );
    assert.equal(
      code('gestionnaire', enLivraison('prete', { statut: 'annulee' }), 'en_route'),
      null,
    );
  });

  test('course attribuée : le restaurateur ne fait plus avancer la livraison lui-même', () => {
    for (const statut of ['proposee', 'acceptee', 'recuperee'] as const) {
      const cmd = enLivraison('prete', { livreurId: LIVREUR, statut });
      assert.deepEqual(refusTransition('gestionnaire', cmd, 'en_route'), {
        code: 'TRANSITION_INTERDITE',
        raison: 'course_attribuee',
      });
    }
    // Il peut toujours annuler une commande acceptée, même avec une course proposée.
    const proposee = enLivraison('acceptee', { livreurId: LIVREUR, statut: 'proposee' });
    assert.equal(code('gestionnaire', proposee, 'annulee'), null);
  });
});
