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
  test('parcours du restaurateur en livraison, jusqu’à prete', () => {
    const chemin: StatutCommande[] = ['recue', 'acceptee', 'en_preparation', 'prete'];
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
    for (const fin of ['refusee', 'livree', 'servie', 'annulee', 'non_remise'] as const) {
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

describe('livraison : seule la course fait partir et livrer une commande', () => {
  test('ni le livreur, ni le restaurateur, ni l’admin ne passent en_route, livree ou non_remise', () => {
    for (const acteur of ['livreur', 'gestionnaire'] as const) {
      for (const [de, vers] of [
        ['prete', 'en_route'],
        ['en_route', 'livree'],
        ['en_route', 'non_remise'],
      ] as const) {
        assert.deepEqual(refusTransition(acteur, etat(de, 'livraison'), vers), {
          code: 'TRANSITION_INTERDITE',
          raison: 'passer_par_la_course',
        });
      }
    }
  });

  test('le livreur ne fait aucune autre transition ; le restaurateur garde les siennes', () => {
    assert.equal(code('livreur', etat('recue', 'livraison'), 'acceptee'), 'ROLE_REQUIS');
    assert.equal(code('livreur', etat('prete', 'livraison'), 'annulee'), 'ROLE_REQUIS');
    assert.equal(code('gestionnaire', etat('acceptee', 'livraison'), 'annulee'), null);
  });
});
