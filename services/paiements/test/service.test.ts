import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { versApi } from '../src/domaine/modele.js';
import { signer } from '../src/domaine/signature.js';
import { ErreurMetier } from '../src/erreurs.js';
import type {
  DemandePaiement,
  DemandeRemboursement,
  FournisseurPaiement,
} from '../src/fournisseurs/fournisseur-paiement.js';
import { Simulateur } from '../src/fournisseurs/simulateur.js';
import { DELAI_EXPIRATION_MS, PaiementsService } from '../src/paiements.service.js';
import { CommandesFaux, DepotMemoire } from './doubles.js';

const SECRET = 'secret';
const CLIENT = randomUUID();

function monter(options: { fournisseur?: FournisseurPaiement } = {}) {
  const depot = new DepotMemoire();
  const commandes = new CommandesFaux();
  const envois: { corps: string; enTetes: Record<string, string> }[] = [];
  const simulateur = new Simulateur({
    secret: SECRET,
    urlNotification: 'http://x',
    delaiMs: 60_000,
    envoyer: async (_u, corps, enTetes) => (envois.push({ corps, enTetes }), 200),
  });
  const f = options.fournisseur ?? simulateur;
  const reservations = new Map<string, { total: number; payable: boolean }>();
  const service = new PaiementsService(depot, commandes, new Map([[f.nom, f]]), f.nom, {
    montant: async (id, clientId) =>
      (clientId === CLIENT && reservations.get(id)) || ('introuvable' as const),
  });
  const commande = (
    reponse: Partial<{
      total: number;
      modePaiement: 'especes' | 'mobile_money';
      statut: string;
    }> = {},
  ) => {
    const id = randomUUID();
    commandes.commandes.set(id, {
      clientId: CLIENT,
      reponse: { total: 4200, modePaiement: 'mobile_money', statut: 'recue', ...reponse } as never,
    });
    return id;
  };
  return { depot, commandes, reservations, service, commande, simulateur, envois };
}

const sansRemboursement = {
  rembourser: async () => assert.fail('aucun remboursement attendu'),
  lireStatutRemboursement: async () => assert.fail('aucun remboursement attendu'),
};

async function rejette(p: Promise<unknown>, code: string) {
  await assert.rejects(p, (e) => e instanceof ErreurMetier && e.code === code);
}

const saisie = (commandeId: string, telephone = '+237690120123') => ({
  commandeId,
  operateur: 'mtn' as const,
  telephone,
});

test('initier : montant lu chez Commandes, numéro masqué, événement initie', async (t) => {
  const { service, commande, depot, simulateur } = monter();
  t.after(() => simulateur.arreter());
  const p = await service.initier(CLIENT, saisie(commande({ total: 7300 })), 'req-1');
  assert.equal(p.statut, 'en_attente');
  assert.equal(p.montant, 7300);
  assert.equal(p.telephoneMasque, '6****0123');
  assert.match(p.referenceAgregateur!, /^SIM-/);
  assert.deepEqual(depot.sujets(), ['paiements.paiement.initie']);
  assert.equal(depot.outbox[0]!.correlationId, 'req-1');
  assert.ok(
    !JSON.stringify([...depot.paiements.values()]).includes('690120123'),
    'numéro complet jamais stocké',
  );
});

test('initier : règles métier', async (t) => {
  const { service, commande, commandes, simulateur } = monter();
  t.after(() => simulateur.arreter());
  await rejette(service.initier(CLIENT, saisie(randomUUID())), 'COMMANDE_INTROUVABLE');
  await rejette(service.initier(randomUUID(), saisie(commande())), 'COMMANDE_INTROUVABLE');
  await rejette(
    service.initier(CLIENT, saisie(commande({ modePaiement: 'especes' }))),
    'MODE_PAIEMENT_ESPECES',
  );
  await rejette(
    service.initier(CLIENT, saisie(commande({ statut: 'annulee' }))),
    'COMMANDE_NON_PAYABLE',
  );
  await rejette(
    service.initier(CLIENT, saisie(commande({ statut: 'refusee' }))),
    'COMMANDE_NON_PAYABLE',
  );
  commandes.indisponible = true;
  await rejette(service.initier(CLIENT, saisie(commande())), 'SERVICE_INDISPONIBLE');
});

test('initier : paiement en cours puis déjà réussi ; un échec permet de réessayer', async (t) => {
  const { service, commande, simulateur, depot } = monter();
  t.after(() => simulateur.arreter());
  const c = commande();
  const p = await service.initier(CLIENT, saisie(c, '+237690120120'));
  await rejette(service.initier(CLIENT, saisie(c)), 'PAIEMENT_EN_COURS');

  await depot.finaliser(p.id, { statut: 'echoue', raison: 'X' }, () => ({}) as never);
  const p2 = await service.initier(CLIENT, saisie(c));
  await depot.finaliser(p2.id, { statut: 'reussi' }, () => ({}) as never);
  await rejette(service.initier(CLIENT, saisie(c)), 'PAIEMENT_DEJA_REUSSI');
});

test('initier : agrégateur en panne → paiement échoué, événement echoue, 503', async () => {
  const enPanne: FournisseurPaiement = {
    nom: 'panne',
    initier: async () => {
      throw new Error('timeout');
    },
    verifierNotification: () => null,
    lireStatut: async () => ({ statut: 'en_attente' }),
    ...sansRemboursement,
  };
  const { service, commande, depot } = monter({ fournisseur: enPanne });
  await rejette(service.initier(CLIENT, saisie(commande())), 'SERVICE_INDISPONIBLE');
  assert.deepEqual(depot.sujets(), ['paiements.paiement.initie', 'paiements.paiement.echoue']);
});

function notificationSignee(c: object) {
  const corps = JSON.stringify(c);
  return { brut: Buffer.from(corps), enTetes: { 'x-signature': signer(corps, SECRET) } };
}

test('notification : signature invalide ou agrégateur inconnu → SIGNATURE_INVALIDE', async (t) => {
  const { service, simulateur } = monter();
  t.after(() => simulateur.arreter());
  const n = notificationSignee({
    reference: 'SIM-1',
    referenceMarchand: randomUUID(),
    statut: 'reussi',
  });
  await rejette(
    service.notifier('simulateur', n.brut, { 'x-signature': 'sha256=' + '0'.repeat(64) }),
    'SIGNATURE_INVALIDE',
  );
  await rejette(service.notifier('campay', n.brut, n.enTetes), 'SIGNATURE_INVALIDE');
});

test('notification : idempotente, un seul événement reussi même si elle arrive trois fois', async (t) => {
  const { service, commande, depot, simulateur } = monter();
  t.after(() => simulateur.arreter());
  const p = await service.initier(CLIENT, saisie(commande({ total: 5000 })));
  const n = notificationSignee({
    reference: p.referenceAgregateur,
    referenceMarchand: p.id,
    statut: 'reussi',
    montant: 5000,
  });
  assert.equal(await service.notifier('simulateur', n.brut, n.enTetes), true);
  assert.equal(await service.notifier('simulateur', n.brut, n.enTetes), false);
  assert.equal(await service.notifier('simulateur', n.brut, n.enTetes), false);
  assert.deepEqual(depot.sujets(), ['paiements.paiement.initie', 'paiements.paiement.reussi']);
  const reussi = depot.outbox[1]!;
  assert.deepEqual(reussi.donnees, {
    paiementId: p.id,
    commandeId: p.commandeId,
    montant: 5000,
    operateur: 'mtn',
    referenceAgregateur: p.referenceAgregateur,
  });
  assert.equal((await depot.lire(p.id))!.statut, 'reussi');

  // Un « echoue » tardif ne défait pas un paiement réussi.
  const tardif = notificationSignee({
    reference: p.referenceAgregateur,
    referenceMarchand: p.id,
    statut: 'echoue',
  });
  assert.equal(await service.notifier('simulateur', tardif.brut, tardif.enTetes), false);
  assert.equal((await depot.lire(p.id))!.statut, 'reussi');
});

test('notification : échec avec raison → événement echoue', async (t) => {
  const { service, commande, depot, simulateur } = monter();
  t.after(() => simulateur.arreter());
  const p = await service.initier(CLIENT, saisie(commande()));
  const n = notificationSignee({
    reference: p.referenceAgregateur,
    referenceMarchand: p.id,
    statut: 'echoue',
    raison: 'REFUS_OPERATEUR',
  });
  await service.notifier('simulateur', n.brut, n.enTetes);
  assert.deepEqual(depot.outbox[1]!.donnees, {
    paiementId: p.id,
    commandeId: p.commandeId,
    operateur: 'mtn',
    raison: 'REFUS_OPERATEUR',
  });
});

test('notification : montant différent du montant attendu → échec MONTANT_INCOHERENT', async (t) => {
  const { service, commande, depot, simulateur } = monter();
  t.after(() => simulateur.arreter());
  const p = await service.initier(CLIENT, saisie(commande({ total: 5000 })));
  const n = notificationSignee({
    reference: p.referenceAgregateur,
    referenceMarchand: p.id,
    statut: 'reussi',
    montant: 50,
  });
  await service.notifier('simulateur', n.brut, n.enTetes);
  const lu = await depot.lire(p.id);
  assert.equal(lu!.statut, 'echoue');
  assert.equal(lu!.raison, 'MONTANT_INCOHERENT');
});

test('notification pour un paiement inconnu : ignorée sans erreur', async (t) => {
  const { service, depot, simulateur } = monter();
  t.after(() => simulateur.arreter());
  const n = notificationSignee({
    reference: 'SIM-x',
    referenceMarchand: randomUUID(),
    statut: 'reussi',
  });
  assert.equal(await service.notifier('simulateur', n.brut, n.enTetes), false);
  assert.equal(depot.outbox.length, 0);
});

test('lire : client propriétaire et admin seulement', async (t) => {
  const { service, commande, simulateur } = monter();
  t.after(() => simulateur.arreter());
  const p = await service.initier(CLIENT, saisie(commande()));
  assert.equal((await service.lire(p.id, CLIENT, ['client'])).id, p.id);
  assert.equal((await service.lire(p.id, randomUUID(), ['admin'])).id, p.id);
  await rejette(service.lire(p.id, randomUUID(), ['client']), 'PAIEMENT_INTROUVABLE');
  await rejette(service.lire(randomUUID(), CLIENT, ['client']), 'PAIEMENT_INTROUVABLE');
});

test('rattrapage : relit le statut chez l’agrégateur, puis expire les paiements trop anciens', async () => {
  let statut: 'en_attente' | 'reussi' = 'en_attente';
  const lent: FournisseurPaiement = {
    nom: 'lent',
    initier: async (d) => ({ referenceAgregateur: `L-${d.paiementId}` }),
    verifierNotification: () => null,
    lireStatut: async () => ({ statut }),
    ...sansRemboursement,
  };
  const { service, commande, depot } = monter({ fournisseur: lent });
  const a = await service.initier(CLIENT, saisie(commande()));
  const b = await service.initier(CLIENT, saisie(commande()));
  const plusTard = new Date(Date.now() + 2 * 60_000);

  await service.rattraper(60_000, plusTard);
  assert.equal(
    (await depot.lire(a.id))!.statut,
    'en_attente',
    'toujours en attente chez l’agrégateur',
  );

  statut = 'reussi';
  depot.paiements.get(b.id)!.referenceAgregateur = undefined; // aucune référence : seul le délai joue
  await service.rattraper(60_000, plusTard);
  assert.equal((await depot.lire(a.id))!.statut, 'reussi');
  assert.equal((await depot.lire(b.id))!.statut, 'en_attente');

  await service.rattraper(60_000, new Date(Date.now() + DELAI_EXPIRATION_MS + 1000));
  assert.equal((await depot.lire(b.id))!.raison, 'DELAI_DEPASSE');
});

// --- Remboursements -------------------------------------------------------

/** Agrégateur factice : paiement réussi d'emblée, remboursements réglés par le test. */
function agregateurRemboursant() {
  const demandes: DemandeRemboursement[] = [];
  const f = {
    nom: 'faux',
    initier: async (d: DemandePaiement) => ({ referenceAgregateur: `P-${d.paiementId}` }),
    verifierNotification: () => null,
    lireStatut: async () => ({ statut: 'reussi' as const }),
    rembourser: async (d: DemandeRemboursement) => {
      demandes.push(d);
      if (f.panne) throw new Error('réponse perdue');
      return { referenceAgregateur: `R-${demandes.length}` };
    },
    lireStatutRemboursement: async () => ({ statut: f.statut }),
    panne: false,
    statut: 'reussi' as 'reussi' | 'echoue' | 'en_attente',
  };
  return { f, demandes };
}

async function payer(m: ReturnType<typeof monter>, total = 4200) {
  const id = m.commande({ total });
  const p = await m.service.initier(CLIENT, saisie(id));
  await m.service.rattraper(-1000);
  assert.equal(m.depot.paiements.get(p.id)!.statut, 'reussi');
  return { commandeId: id, paiementId: p.id };
}

test('commande payée puis refusée : remboursée en entier, une seule fois', async () => {
  const { f, demandes } = agregateurRemboursant();
  const m = monter({ fournisseur: f });
  const { commandeId, paiementId } = await payer(m, 7300);
  await m.service.commandeClose(commandeId);
  await m.service.commandeClose(commandeId);
  await m.service.traiterRemboursements();
  assert.equal(demandes.length, 1);
  assert.equal(demandes[0]!.montant, 7300);
  assert.equal(demandes[0]!.referencePaiement, `P-${paiementId}`);
  assert.equal(m.depot.paiements.get(paiementId)!.statut, 'rembourse');
  assert.deepEqual(m.depot.sujets().slice(-2), [
    'paiements.paiement.reussi',
    'paiements.paiement.rembourse',
  ]);
});

test('commande annulée avant que le paiement aboutisse : remboursée après coup', async () => {
  const { f, demandes } = agregateurRemboursant();
  const m = monter({ fournisseur: f });
  const id = m.commande();
  const p = await m.service.initier(CLIENT, saisie(id));
  await m.service.commandeClose(id);
  assert.equal(demandes.length, 0, 'rien à rendre tant que rien n’est payé');
  await m.service.rattraper(-1000);
  await m.service.traiterRemboursements();
  assert.equal(m.depot.paiements.get(p.id)!.statut, 'rembourse');
});

test('réponse perdue : même référence au nouvel essai ; échec confirmé : nouvelle référence', async () => {
  const { f, demandes } = agregateurRemboursant();
  const m = monter({ fournisseur: f });
  const { commandeId, paiementId } = await payer(m);
  const plusTard = () => {
    const t = new Date(m.depot.maintenant().getTime() + 24 * 3600_000);
    m.depot.maintenant = () => t;
    return m.service.traiterRemboursements(t);
  };
  f.panne = true;
  await m.service.commandeClose(commandeId);
  await m.service.traiterRemboursements();
  assert.equal(demandes.length, 1, 'pas de nouvel essai avant le délai');
  f.panne = false;
  f.statut = 'echoue';
  await plusTard();
  assert.equal(demandes[1]!.remboursementId, demandes[0]!.remboursementId);
  assert.equal(m.depot.paiements.get(paiementId)!.statut, 'reussi');
  f.statut = 'en_attente';
  await plusTard();
  assert.notEqual(demandes[2]!.remboursementId, demandes[1]!.remboursementId);
  f.statut = 'reussi';
  await plusTard();
  assert.equal(demandes.length, 3, 'en attente : on relit le statut, on ne renvoie rien');
  assert.equal(m.depot.paiements.get(paiementId)!.statut, 'rembourse');
});

test('réservation : prix lu chez Réservations, sujets séparés, remboursement sur demande', async (t) => {
  const { service, reservations, depot, simulateur, envois } = monter();
  t.after(() => simulateur.arreter());
  const id = randomUUID();
  const demande = { ...saisie(id), objet: 'reservation' as const };
  await rejette(service.initier(CLIENT, demande), 'RESERVATION_INTROUVABLE');
  reservations.set(id, { total: 2000, payable: false });
  await rejette(service.initier(CLIENT, demande), 'RESERVATION_NON_PAYABLE');
  reservations.set(id, { total: 2000, payable: true });
  const p = await service.initier(CLIENT, demande);
  assert.equal(p.montant, 2000);
  assert.equal(versApi(p).reservationId, id);
  assert.equal(versApi(p).commandeId, undefined);

  const corps = JSON.stringify({
    reference: p.referenceAgregateur,
    referenceMarchand: p.id,
    statut: 'reussi',
    montant: 2000,
  });
  await service.notifier('simulateur', Buffer.from(corps), {
    'x-signature': signer(corps, SECRET),
  });
  reservations.set(id, { total: 2000, payable: false });
  await rejette(service.initier(CLIENT, demande), 'PAIEMENT_DEJA_REUSSI');
  await service.commandeClose(id);
  assert.deepEqual(depot.sujets(), [
    'paiements.reservation.initie',
    'paiements.reservation.reussi',
    'paiements.reservation.rembourse',
  ]);
  assert.equal((depot.outbox.at(-1)!.donnees as { reservationId: string }).reservationId, id);
  assert.equal(envois.length, 0);
});
