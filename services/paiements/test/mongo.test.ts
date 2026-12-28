// Intégration MongoDB : règle « un seul paiement actif », finalisation idempotente, outbox, remboursements.
// Lancé quand MONGODB_URL est défini (CI et Docker Compose local).
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { viderOutbox, type DocOutbox } from '@resto/base-mongo';
import type { Evenement } from '@resto/contracts';
import { Base } from '../src/db/base.js';
import { evenement } from '../src/domaine/evenements.js';
import type { PaiementEnregistre } from '../src/domaine/modele.js';
import { DepotMongo } from '../src/infra/depot-mongo.js';
import { ConflitPaiementActif } from '../src/ports.js';

describe('DepotMongo', { skip: process.env.MONGODB_URL ? false : 'MONGODB_URL absente' }, () => {
  let base: Base;
  let depot: DepotMongo;

  before(async () => {
    base = new Base('paiements_test');
    await base.migrer();
    await base.vider();
    depot = new DepotMongo(base);
  });

  after(async () => {
    await base?.fermer();
  });

  const publier = (f: (e: Evenement) => Promise<void>) => viderOutbox(base, f, () => {});

  const paiement = (commandeId = randomUUID()): PaiementEnregistre => ({
    id: randomUUID(),
    commandeId,
    clientId: randomUUID(),
    montant: 4500,
    operateur: 'orange',
    fournisseur: 'simulateur',
    statut: 'en_attente',
    telephoneMasque: '6****3322',
    creeLe: new Date(),
  });
  const initie = (p: PaiementEnregistre) =>
    evenement('paiements.paiement.initie', {
      paiementId: p.id,
      commandeId: p.commandeId,
      montant: p.montant,
      operateur: p.operateur,
    });
  const reussi = (p: PaiementEnregistre): Evenement =>
    evenement('paiements.paiement.reussi', {
      paiementId: p.id,
      commandeId: p.commandeId,
      montant: p.montant,
      operateur: p.operateur,
      referenceAgregateur: p.referenceAgregateur ?? '',
    });

  test('créer, lire, référence, finaliser une seule fois, publier l’outbox dans l’ordre', async () => {
    const p = paiement();
    await depot.creer(p, initie(p));
    await depot.definirReference(p.id, 'SIM-1');
    const lu = await depot.lire(p.id);
    assert.equal(lu?.referenceAgregateur, 'SIM-1');
    assert.equal(lu?.telephoneMasque, '6****3322');
    assert.equal((await depot.actifPourCommande(p.commandeId))?.id, p.id);

    const [a, b] = await Promise.all([
      depot.finaliser(p.id, { statut: 'reussi' }, reussi),
      depot.finaliser(p.id, { statut: 'reussi' }, reussi),
    ]);
    assert.equal(Number(a) + Number(b), 1, 'une seule finalisation, même en concurrence');

    const publies: Evenement[] = [];
    assert.equal(await publier(async (e) => void publies.push(e)), 2);
    assert.deepEqual(
      publies.map((e) => e.sujet),
      ['paiements.paiement.initie', 'paiements.paiement.reussi'],
    );
    assert.equal(
      (publies[1]!.donnees as { referenceAgregateur: string }).referenceAgregateur,
      'SIM-1',
    );
    assert.equal(await publier(async () => {}), 0, 'déjà publiés');
  });

  test('deux paiements actifs pour une commande : ConflitPaiementActif ; possible après un échec', async () => {
    const commandeId = randomUUID();
    const p1 = paiement(commandeId);
    await depot.creer(p1, initie(p1));
    const p2 = paiement(commandeId);
    await assert.rejects(depot.creer(p2, initie(p2)), ConflitPaiementActif);
    await depot.finaliser(p1.id, { statut: 'echoue', raison: 'REFUS_OPERATEUR' }, reussi);
    await depot.creer(p2, initie(p2));
  });

  test('une publication NATS en échec laisse l’événement dans l’outbox', async () => {
    const p = paiement();
    await depot.creer(p, initie(p));
    const echecs: string[] = [];
    await viderOutbox(
      base,
      async () => {
        throw new Error('NATS indisponible');
      },
      (_, erreur) => echecs.push(erreur.message),
    );
    assert.deepEqual(echecs, ['NATS indisponible']);
    let n = 0;
    await publier(async () => void n++);
    assert.ok(n >= 1);
  });

  test('enAttenteDepuis renvoie les paiements en attente plus anciens que la date', async () => {
    const p = paiement();
    p.creeLe = new Date(Date.now() - 10 * 60_000);
    await depot.creer(p, initie(p));
    const ids = (await depot.enAttenteDepuis(new Date(Date.now() - 60_000), 100)).map((x) => x.id);
    assert.ok(ids.includes(p.id));
  });

  test('remboursement : ouvert une fois, réservé, repris après échec, terminé avec événement', async () => {
    const p = paiement();
    await depot.creer(p, initie(p));
    await depot.clore(p.commandeId);
    await depot.clore(p.commandeId);
    const dans = (ms: number) => new Date(Date.now() + ms);
    const mien = async () =>
      (await depot.prendreRemboursements(dans(60_000), 50)).filter((r) => r.paiement.id === p.id);
    assert.equal((await mien()).length, 0, 'pas encore payé');
    await depot.finaliser(p.id, { statut: 'reussi', referenceAgregateur: 'REF' }, reussi);

    const pris = await Promise.all([mien(), mien()]);
    assert.equal(pris.flat().length, 1, 'une seule instance le prend');
    const premier = pris.flat()[0]!;
    assert.equal(premier.paiement.montant, 4500);
    assert.equal(premier.essais, 1);
    assert.equal(premier.referenceAgregateur, undefined);

    await depot.remboursementEnvoye(p.id, 'R-1');
    await depot.reporterRemboursement(p.id, { prochainEssai: dans(-1000) });
    const [envoye] = await mien();
    assert.equal(envoye!.referenceAgregateur, 'R-1');
    assert.equal(envoye!.referenceId, premier.referenceId);

    const nouvelleReference = randomUUID();
    await depot.reporterRemboursement(p.id, {
      prochainEssai: dans(-1000),
      raison: 'refusé',
      nouvelleReference,
    });
    const [repris] = await mien();
    assert.equal(repris!.referenceId, nouvelleReference);
    assert.equal(repris!.referenceAgregateur, undefined);

    const rembourse = (x: PaiementEnregistre): Evenement =>
      evenement('paiements.paiement.rembourse', {
        paiementId: x.id,
        commandeId: x.commandeId,
        montant: x.montant,
        operateur: x.operateur,
      });
    assert.equal(await depot.terminerRemboursement(p.id, rembourse), true);
    assert.equal(await depot.terminerRemboursement(p.id, rembourse), false);
    assert.equal((await depot.lire(p.id))!.statut, 'rembourse');
    assert.equal(
      await base.acces.col<DocOutbox>('outbox').compter({ sujet: 'paiements.paiement.rembourse' }),
      1,
    );
  });

  test('commande annulée pendant que le paiement aboutit : toujours un remboursement', async () => {
    for (let i = 0; i < 20; i++) {
      const p = paiement();
      await depot.creer(p, initie(p));
      await Promise.all([
        depot.clore(p.commandeId),
        depot.finaliser(p.id, { statut: 'reussi' }, reussi),
      ]);
      const pris = await depot.prendreRemboursements(new Date(Date.now() + 60_000), 50);
      assert.deepEqual(
        pris.map((r) => r.paiement.id),
        [p.id],
      );
    }
  });
});
