import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import type { ModeCommande, StatutCommande } from '@resto/contracts';
import {
  refusTransition,
  statutPaiementInitial,
  type EtatCommande,
} from '../src/domaine/statuts.js';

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
      assert.equal(
        refusTransition('gestionnaire', etat(chemin[i - 1]!, 'livraison'), chemin[i]!),
        null,
      );
    }
  });

  test('parcours complet sur place et à emporter : prete → servie', () => {
    for (const mode of ['sur_place', 'emporter'] as const) {
      assert.equal(refusTransition('gestionnaire', etat('prete', mode), 'servie'), null);
      assert.equal(
        refusTransition('gestionnaire', etat('prete', mode), 'en_route'),
        'TRANSITION_INTERDITE',
      );
    }
  });

  test('en livraison, une commande prête ne peut pas être « servie »', () => {
    assert.equal(
      refusTransition('gestionnaire', etat('prete', 'livraison'), 'servie'),
      'TRANSITION_INTERDITE',
    );
  });

  test('pas de saut d’étape ni de retour en arrière', () => {
    assert.equal(refusTransition('gestionnaire', etat('recue'), 'prete'), 'TRANSITION_INTERDITE');
    assert.equal(
      refusTransition('gestionnaire', etat('en_preparation'), 'acceptee'),
      'TRANSITION_INTERDITE',
    );
    assert.equal(
      refusTransition('gestionnaire', etat('acceptee'), 'acceptee'),
      'TRANSITION_INTERDITE',
    );
  });

  test('les statuts finaux ne bougent plus', () => {
    for (const fin of ['refusee', 'livree', 'servie', 'annulee'] as const) {
      assert.equal(
        refusTransition('gestionnaire', etat(fin, 'livraison'), 'annulee'),
        'TRANSITION_INTERDITE',
      );
    }
  });

  test('le restaurateur peut refuser une commande reçue et annuler une commande acceptée', () => {
    assert.equal(refusTransition('gestionnaire', etat('recue'), 'refusee'), null);
    assert.equal(refusTransition('gestionnaire', etat('acceptee'), 'annulee'), null);
    assert.equal(
      refusTransition('gestionnaire', etat('en_preparation'), 'annulee'),
      'TRANSITION_INTERDITE',
    );
  });

  test('le client ne peut qu’annuler, et seulement une commande reçue', () => {
    assert.equal(refusTransition('client', etat('recue'), 'annulee'), null);
    assert.equal(refusTransition('client', etat('acceptee'), 'annulee'), 'TRANSITION_INTERDITE');
    assert.equal(refusTransition('client', etat('recue'), 'acceptee'), 'ROLE_REQUIS');
    assert.equal(refusTransition('client', etat('prete'), 'servie'), 'ROLE_REQUIS');
  });

  test('Mobile Money : acceptation seulement après paiement réussi', () => {
    const mm = (statutPaiement: EtatCommande['statutPaiement']): EtatCommande => ({
      statut: 'recue',
      mode: 'emporter',
      modePaiement: 'mobile_money',
      statutPaiement,
    });
    assert.equal(
      refusTransition('gestionnaire', mm('en_attente'), 'acceptee'),
      'PAIEMENT_EN_ATTENTE',
    );
    assert.equal(refusTransition('gestionnaire', mm('echoue'), 'acceptee'), 'PAIEMENT_EN_ATTENTE');
    assert.equal(refusTransition('gestionnaire', mm('reussi'), 'acceptee'), null);
    // Refuser ou annuler reste possible sans paiement.
    assert.equal(refusTransition('gestionnaire', mm('en_attente'), 'refusee'), null);
    assert.equal(refusTransition('client', mm('en_attente'), 'annulee'), null);
  });

  test('statut de paiement initial', () => {
    assert.equal(statutPaiementInitial('especes'), 'a_encaisser');
    assert.equal(statutPaiementInitial('mobile_money'), 'en_attente');
  });
});
