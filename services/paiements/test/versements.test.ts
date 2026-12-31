// Gains des livreurs : jamais payés deux fois, jamais abandonnés. Lancé quand MONGODB_URL est défini.
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { viderOutbox } from '@resto/base-mongo';
import type { Evenement } from '@resto/contracts';
import { Base } from '../src/db/base.js';
import type {
  DemandeVersement,
  FournisseurPaiement,
  StatutFournisseur,
} from '../src/fournisseurs/fournisseur-paiement.js';
import { DepotVersements } from '../src/infra/depot-versements.js';
import { VersementsService, type CompteLivreur } from '../src/versements.service.js';

class Agregateur {
  readonly nom = 'faux';
  demandes: DemandeVersement[] = [];
  statut: StatutFournisseur = { statut: 'reussi' };
  /** Le retrait part, mais la réponse se perd. */
  reponsePerdue = false;
  async verser(d: DemandeVersement) {
    this.demandes.push(d);
    if (this.reponsePerdue) throw new Error('délai dépassé');
    return { referenceAgregateur: `R-${d.referenceId}` };
  }
  async lireStatutVersement() {
    return this.statut;
  }
}

describe('versements', { skip: process.env.MONGODB_URL ? false : 'MONGODB_URL absente' }, () => {
  let base: Base;
  let depot: DepotVersements;
  let agregateur: Agregateur;
  let compte: CompteLivreur | null;
  let service: VersementsService;

  before(async () => {
    base = new Base('paiements_versements_test');
    await base.migrer();
  });
  after(async () => {
    await base.fermer();
  });
  beforeEach(async () => {
    await base.vider();
    depot = new DepotVersements(base);
    agregateur = new Agregateur();
    compte = { operateur: 'mtn', numero: '+237670000001' };
    service = avec(agregateur);
  });

  const avec = (f: object) =>
    new VersementsService(
      depot,
      { compte: async () => compte },
      new Map([['faux', f as FournisseurPaiement]]),
      'faux',
    );
  const gain = () => ({
    courseId: randomUUID(),
    commandeId: randomUUID(),
    restaurantId: randomUUID(),
    livreurId: randomUUID(),
    montant: 500,
  });
  const publies = async () => {
    const r: Evenement[] = [];
    await viderOutbox(
      base,
      async (e: Evenement) => void r.push(e),
      () => {},
    );
    return r;
  };
  const plusTard = (min: number) => new Date(Date.now() + min * 60_000);

  test('versé une seule fois, même si l’événement arrive deux fois ; numéro masqué', async () => {
    const g = gain();
    await service.surGain(g);
    await service.surGain(g);
    await service.traiter(plusTard(600));
    assert.equal(agregateur.demandes.length, 1);
    assert.equal(agregateur.demandes[0]!.montant, 500);
    assert.equal(agregateur.demandes[0]!.telephone, '+237670000001');
    const v = await depot.lire(g.courseId);
    assert.deepEqual([v!.statut, v!.telephone_masque], ['fait', '6****0001']);
    const [e, ...reste] = await publies();
    assert.equal(reste.length, 0);
    assert.equal(e!.sujet, 'paiements.versement.reussi');
    assert.deepEqual(e!.donnees, {
      courseId: g.courseId,
      commandeId: g.commandeId,
      livreurId: g.livreurId,
      montant: 500,
      operateur: 'mtn',
    });
  });

  test('prime : versée une seule fois, avec ses propres événements', async () => {
    compte = null;
    const p = { primeId: randomUUID(), livreurId: randomUUID(), montant: 500, livraisons: 20 };
    await service.surPrime(p);
    compte = { operateur: 'mtn', numero: '+237670000001' };
    await service.surPrime(p);
    await service.traiter(plusTard(6));
    assert.equal(agregateur.demandes.length, 1);
    const charge = { primeId: p.primeId, livreurId: p.livreurId, montant: 500 };
    assert.deepEqual(
      (await publies()).map((e) => [e.sujet, e.donnees]),
      [
        ['paiements.prime.echoue', { ...charge, raison: 'COMPTE_MANQUANT' }],
        ['paiements.prime.reussi', { ...charge, operateur: 'mtn' }],
      ],
    );
  });

  test('sans numéro : livreur prévenu une fois, payé peu après l’avoir ajouté', async () => {
    compte = null;
    const g = gain();
    await service.surGain(g);
    await service.traiter(plusTard(6));
    assert.equal(agregateur.demandes.length, 0);
    const e = await publies();
    assert.deepEqual(
      e.map((x) => [x.sujet, (x.donnees as { raison: string }).raison]),
      [['paiements.versement.echoue', 'COMPTE_MANQUANT']],
    );
    compte = { operateur: 'orange', numero: '+237690000001' };
    await service.traiter(plusTard(12));
    assert.equal((await depot.lire(g.courseId))!.statut, 'fait');
  });

  test('réponse perdue : même référence, pour ne pas payer deux fois', async () => {
    agregateur.reponsePerdue = true;
    const g = gain();
    await service.surGain(g);
    agregateur.reponsePerdue = false;
    await service.traiter(plusTard(5));
    const [a, b] = agregateur.demandes;
    assert.equal(agregateur.demandes.length, 2);
    assert.equal(a!.referenceId, b!.referenceId);
    assert.equal((await depot.lire(g.courseId))!.statut, 'fait');
  });

  test('encore en attente chez l’agrégateur : on relit, on ne renvoie pas', async () => {
    agregateur.statut = { statut: 'en_attente' };
    const g = gain();
    await service.surGain(g);
    await service.traiter(plusTard(5));
    assert.equal(agregateur.demandes.length, 1);
    agregateur.statut = { statut: 'reussi' };
    await service.traiter(plusTard(30));
    assert.equal(agregateur.demandes.length, 1);
    assert.equal((await depot.lire(g.courseId))!.statut, 'fait');
  });

  test('refus confirmé : nouvelle référence, numéro relu', async () => {
    agregateur.statut = { statut: 'echoue', raison: 'NUMERO_INVALIDE' };
    const g = gain();
    await service.surGain(g);
    compte = { operateur: 'orange', numero: '+237690000009' };
    agregateur.statut = { statut: 'reussi' };
    await service.traiter(plusTard(5));
    const [a, b] = agregateur.demandes;
    assert.notEqual(a!.referenceId, b!.referenceId);
    assert.equal(b!.telephone, '+237690000009');
    assert.deepEqual(
      (await publies()).map((x) => x.sujet),
      ['paiements.versement.echoue', 'paiements.versement.reussi'],
    );
  });

  test('agrégateur sans versement sûr : rien n’est envoyé, le gain reste dû', async () => {
    const g = gain();
    await avec({ nom: 'faux' }).surGain(g);
    const v = await depot.lire(g.courseId);
    assert.equal(v!.statut, 'a_faire');
    assert.match(v!.raison!, /ne verse pas/);
  });
});
