import 'reflect-metadata';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHmac, randomUUID } from 'node:crypto';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { lireConfig } from '../src/config.js';
import { Campay, jwtHs256Valide, signerJwtHs256 } from '../src/fournisseurs/campay.js';
import type { AppelHttp } from '../src/fournisseurs/http.js';
import { NotchPay } from '../src/fournisseurs/notchpay.js';
import { creerFournisseurs } from '../src/fournisseurs/registre.js';
import { PaiementsService } from '../src/paiements.service.js';
import { CommandesFaux, DepotMemoire, IdempotenceMemoire } from './doubles.js';

interface Appel {
  url: string;
  method: string;
  headers: Record<string, string>;
  body?: unknown;
}

/** Faux agrégateur : enregistre les appels et répond selon le chemin. */
function fauxHttp(reponses: Record<string, (a: Appel) => { status?: number; corps: unknown }>) {
  const appels: Appel[] = [];
  const http: AppelHttp = async (url, init) => {
    const a: Appel = {
      url,
      method: init.method,
      headers: init.headers,
      ...(init.body ? { body: JSON.parse(init.body) } : {}),
    };
    appels.push(a);
    const cle = `${init.method} ${new URL(url).pathname}`;
    const f = reponses[cle];
    const r = f ? f(a) : { status: 404, corps: { erreur: cle } };
    return { status: r.status ?? 200, text: async () => JSON.stringify(r.corps) };
  };
  return { http, appels };
}

const demande = (operateur: 'mtn' | 'orange' = 'mtn') => ({
  paiementId: randomUUID(),
  montant: 3500,
  operateur,
  telephone: '+237690120123',
});

// --- CamPay ---------------------------------------------------------------

const CLE_WEBHOOK = 'cle-webhook-test';

function campay(reponses: Parameters<typeof fauxHttp>[0] = {}) {
  let jetons = 0;
  const f = fauxHttp({
    'POST /api/token/': () => ({ corps: { token: `jeton-${++jetons}`, expires_in: 3600 } }),
    ...reponses,
  });
  const c = new Campay({
    utilisateur: 'app-user',
    motDePasse: 'app-pass',
    cleWebhook: CLE_WEBHOOK,
    urlBase: 'https://demo.campay.net/',
    http: f.http,
  });
  return { c, ...f };
}

test('CamPay : jeton puis collect, référence externe = paiementId, numéro sans +', async () => {
  const { c, appels } = campay({
    'POST /api/collect/': () => ({
      corps: { reference: 'CP-123', ussd_code: '*126#', operator: 'MTN' },
    }),
  });
  const d = demande();
  assert.deepEqual(await c.initier(d), { referenceAgregateur: 'CP-123' });
  assert.equal(appels[0]!.url, 'https://demo.campay.net/api/token/');
  assert.deepEqual(appels[0]!.body, { username: 'app-user', password: 'app-pass' });
  const collect = appels[1]!;
  assert.equal(collect.headers.authorization, 'Token jeton-1');
  assert.deepEqual(
    { ...(collect.body as object), description: undefined },
    {
      amount: '3500',
      currency: 'XAF',
      from: '237690120123',
      external_reference: d.paiementId,
      description: undefined,
    },
  );
  // Le jeton est réutilisé tant qu'il est valide.
  await c.initier(demande());
  assert.equal(appels.filter((a) => a.url.endsWith('/token/')).length, 1);
});

test('CamPay : jeton refusé (401) → un nouveau jeton, un seul réessai', async () => {
  let n = 0;
  const { c, appels } = campay({
    'GET /api/transaction/CP-1/': () =>
      ++n === 1 ? { status: 401, corps: {} } : { corps: { status: 'SUCCESSFUL' } },
  });
  assert.deepEqual(await c.lireStatut('CP-1'), { statut: 'reussi' });
  assert.equal(appels.filter((a) => a.url.endsWith('/token/')).length, 2);
});

test('CamPay : statuts PENDING, SUCCESSFUL, FAILED', async () => {
  const statuts: Record<string, string> = { A: 'PENDING', B: 'SUCCESSFUL', C: 'FAILED' };
  const { c } = campay(
    Object.fromEntries(
      Object.entries(statuts).map(([r, s]) => [
        `GET /api/transaction/${r}/`,
        () => ({ corps: { status: s } }),
      ]),
    ),
  );
  assert.deepEqual(await c.lireStatut('A'), { statut: 'en_attente' });
  assert.deepEqual(await c.lireStatut('B'), { statut: 'reussi' });
  assert.equal((await c.lireStatut('C')).statut, 'echoue');
});

test('CamPay : rappel GET signé (JWT HS256) accepté, signature fausse ou expirée refusée', () => {
  const { c } = campay();
  const id = randomUUID();
  const params = (signature: string, status = 'SUCCESSFUL') =>
    Buffer.from(
      new URLSearchParams({
        status,
        reference: 'CP-9',
        amount: '3500',
        currency: 'XAF',
        operator: 'MTN',
        external_reference: id,
        signature,
      }).toString(),
    );
  assert.deepEqual(c.verifierNotification(params(signerJwtHs256({ ok: 1 }, CLE_WEBHOOK)), {}), {
    paiementId: id,
    referenceAgregateur: 'CP-9',
    statut: 'reussi',
    montant: 3500,
  });
  const echec = c.verifierNotification(params(signerJwtHs256({}, CLE_WEBHOOK), 'FAILED'), {});
  assert.equal(echec?.statut, 'echoue');
  assert.equal(c.verifierNotification(params(signerJwtHs256({}, 'autre-cle')), {}), null);
  assert.equal(c.verifierNotification(params(signerJwtHs256({ exp: 1 }, CLE_WEBHOOK)), {}), null);
  assert.equal(c.verifierNotification(params('pas.un.jwt'), {}), null);
  // Même rappel en JSON (POST).
  const json = Buffer.from(
    JSON.stringify({
      status: 'SUCCESSFUL',
      reference: 'CP-9',
      external_reference: id,
      signature: signerJwtHs256({}, CLE_WEBHOOK),
    }),
  );
  assert.equal(c.verifierNotification(json, {})?.statut, 'reussi');
});

test('JWT HS256 : alg none refusé', () => {
  const b = (o: object) => Buffer.from(JSON.stringify(o)).toString('base64url');
  assert.equal(jwtHs256Valide(`${b({ alg: 'none' })}.${b({})}.`, CLE_WEBHOOK), false);
});

test('CamPay : remboursement = retrait vers le numéro relu, référence externe idempotente', async () => {
  const id = randomUUID();
  const { c, appels } = campay({
    'GET /api/transaction/CP-1/': () => ({
      corps: { status: 'SUCCESSFUL', phone_number: '237690120123' },
    }),
    'POST /api/withdraw/': () => ({ corps: { reference: 'CW-1', status: 'PENDING' } }),
    'GET /api/transaction/CW-1/': () => ({ corps: { status: 'SUCCESSFUL' } }),
  });
  const r = await c.rembourser({ remboursementId: id, referencePaiement: 'CP-1', montant: 3500 });
  assert.equal(r.referenceAgregateur, 'CW-1');
  const corps = appels.at(-1)!.body as Record<string, string>;
  assert.equal(corps.amount, '3500');
  assert.equal(corps.to, '237690120123');
  assert.equal(corps.external_reference, id);
  assert.equal((await c.lireStatutRemboursement('CW-1')).statut, 'reussi');
});

test('CamPay : gain d’un livreur = retrait vers son numéro, avec notre référence', async () => {
  const referenceId = randomUUID();
  const { c, appels } = campay({
    'POST /api/withdraw/': () => ({ corps: { reference: 'CW-2', status: 'PENDING' } }),
    'GET /api/transaction/CW-2/': () => ({ corps: { status: 'FAILED', reason: 'Solde' } }),
  });
  const r = await c.verser({
    referenceId,
    montant: 500,
    operateur: 'mtn',
    telephone: '+237670000001',
  });
  assert.equal(r.referenceAgregateur, 'CW-2');
  const corps = appels.at(-1)!.body as Record<string, string>;
  assert.deepEqual(
    [corps.amount, corps.to, corps.external_reference],
    ['500', '237670000001', referenceId],
  );
  assert.deepEqual(await c.lireStatutVersement('CW-2'), { statut: 'echoue', raison: 'Solde' });
});

test('CamPay : numéro du payeur illisible → aucun retrait', async () => {
  const { c, appels } = campay({
    'GET /api/transaction/CP-1/': () => ({ corps: { status: 'SUCCESSFUL' } }),
  });
  await assert.rejects(
    c.rembourser({ remboursementId: randomUUID(), referencePaiement: 'CP-1', montant: 3500 }),
    /numéro du payeur/,
  );
  assert.ok(!appels.some((a) => a.url.includes('withdraw')));
});

// --- Notch Pay ------------------------------------------------------------

const HASH = 'hash-webhook-test';

test("Notch Pay : initialisation puis débit sur le canal de l'opérateur", async () => {
  const f = fauxHttp({
    'POST /payments': () => ({ status: 201, corps: { transaction: { reference: 'trx.abc' } } }),
    'POST /payments/trx.abc': () => ({ status: 202, corps: { status: 'Accepted' } }),
  });
  const n = new NotchPay({
    clePublique: 'pk_test_x',
    clePrivee: 'sk_test_y',
    hashWebhook: HASH,
    http: f.http,
  });
  const d = demande('orange');
  assert.deepEqual(await n.initier(d), { referenceAgregateur: 'trx.abc' });
  assert.equal(f.appels[0]!.headers.authorization, 'pk_test_x');
  assert.equal(f.appels[0]!.headers['x-grant'], 'sk_test_y');
  assert.equal((f.appels[0]!.body as { reference: string }).reference, d.paiementId);
  assert.deepEqual(f.appels[1]!.body, { channel: 'cm.orange', data: { phone: '+237690120123' } });
});

test("Notch Pay : erreur HTTP de l'agrégateur → exception (le service marque le paiement échoué)", async () => {
  const f = fauxHttp({
    'POST /payments': () => ({ status: 422, corps: { message: 'invalid phone' } }),
  });
  const n = new NotchPay({ clePublique: 'pk', hashWebhook: HASH, http: f.http });
  await assert.rejects(n.initier(demande()), /422/);
});

test('Notch Pay : webhook signé HMAC-SHA256 du corps brut', () => {
  const n = new NotchPay({ clePublique: 'pk', hashWebhook: HASH, http: fauxHttp({}).http });
  const id = randomUUID();
  const corps = Buffer.from(
    JSON.stringify({
      event: 'payment.complete',
      data: { reference: 'trx.abc', merchant_reference: id, amount: 3500, status: 'complete' },
    }),
  );
  const sig = createHmac('sha256', HASH).update(corps).digest('hex');
  assert.deepEqual(n.verifierNotification(corps, { 'x-notch-signature': sig }), {
    paiementId: id,
    referenceAgregateur: 'trx.abc',
    statut: 'reussi',
    montant: 3500,
  });
  assert.equal(n.verifierNotification(corps, { 'x-notch-signature': '0'.repeat(64) }), null);
  assert.equal(n.verifierNotification(corps, {}), null);
  const echec = Buffer.from(
    JSON.stringify({
      event: 'payment.failed',
      data: { reference: 'trx.abc', merchant_reference: id },
    }),
  );
  const r = n.verifierNotification(echec, {
    'x-notch-signature': createHmac('sha256', HASH).update(echec).digest('hex'),
  });
  assert.equal(r?.statut, 'echoue');
});

test('Notch Pay : lecture du statut', async () => {
  const f = fauxHttp({
    'GET /payments/trx.1': () => ({ corps: { transaction: { status: 'complete' } } }),
  });
  const n = new NotchPay({ clePublique: 'pk', hashWebhook: HASH, http: f.http });
  assert.deepEqual(await n.lireStatut('trx.1'), { statut: 'reussi' });
});

test('Notch Pay : remboursement créé une fois, repris s’il existe déjà, bloqué si la liste est illisible', async () => {
  let liste: unknown = { data: { refunds: [{ id: 'ref_0', status: 'failed' }] } };
  const f = fauxHttp({
    'GET /payments/trx.1/refunds': () => ({ corps: liste }),
    'POST /refunds': () => ({ corps: { data: { refund: { id: 'ref_1', status: 'pending' } } } }),
    'GET /refunds/ref_1': () => ({ corps: { data: { refund: { status: 'complete' } } } }),
  });
  const n = new NotchPay({ clePublique: 'pk', clePrivee: 'sk', hashWebhook: HASH, http: f.http });
  const d = { remboursementId: randomUUID(), referencePaiement: 'trx.1', montant: 3500 };
  const envois = () => f.appels.filter((a) => a.method === 'POST');
  assert.equal((await n.rembourser(d)).referenceAgregateur, 'ref_1');
  assert.equal(envois()[0]!.headers['x-grant'], 'sk');
  assert.equal((envois()[0]!.body as { amount: number }).amount, 3500);
  assert.equal((await n.lireStatutRemboursement('ref_1')).statut, 'reussi');
  liste = { data: [{ id: 'ref_1', status: 'processing' }] };
  assert.equal((await n.rembourser(d)).referenceAgregateur, 'ref_1');
  liste = { message: 'inattendu' };
  await assert.rejects(n.rembourser(d), /illisible/);
  assert.equal(envois().length, 1);
});

// --- Configuration --------------------------------------------------------

test('config : simulateur par défaut ; agrégateur réel incomplet refusé au démarrage', () => {
  assert.equal(lireConfig({ PAIEMENTS_SIMULATEUR_SECRET: 's' }).fournisseur, 'simulateur');
  assert.throws(() => lireConfig({}), /PAIEMENTS_SIMULATEUR_SECRET/);
  assert.throws(() => lireConfig({ PAIEMENTS_FOURNISSEUR: 'paypal' }), /inconnu/);
  const c = lireConfig({ PAIEMENTS_FOURNISSEUR: 'campay' });
  assert.throws(() => creerFournisseurs(c), /CAMPAY_UTILISATEUR/);
  const ok = lireConfig({
    PAIEMENTS_FOURNISSEUR: 'campay',
    CAMPAY_UTILISATEUR: 'u',
    CAMPAY_MOT_DE_PASSE: 'p',
    CAMPAY_CLE_WEBHOOK: 'k',
  });
  const { fournisseurs, simulateur } = creerFournisseurs(ok);
  assert.deepEqual([...fournisseurs.keys()], ['campay']);
  assert.equal(simulateur, undefined);
  assert.equal(ok.campay?.urlBase, 'https://demo.campay.net');
});

// --- Bout en bout HTTP avec CamPay ---------------------------------------

test('HTTP : paiement CamPay puis rappel GET → paiement réussi', async (t) => {
  const depot = new DepotMemoire();
  const commandes = new CommandesFaux();
  const { c } = campay({ 'POST /api/collect/': () => ({ corps: { reference: 'CP-777' } }) });
  const service = new PaiementsService(depot, commandes, new Map([[c.nom, c]]), 'campay');
  const moduleRef = await Test.createTestingModule({
    imports: [AppModule.avec({ service, idempotence: new IdempotenceMemoire() })],
  }).compile();
  const app = moduleRef.createNestApplication({ rawBody: true });
  await app.init();
  t.after(() => app.close());

  const client = randomUUID();
  const commandeId = randomUUID();
  commandes.commandes.set(commandeId, {
    clientId: client,
    reponse: { total: 3500, modePaiement: 'mobile_money', statut: 'recue' },
  });
  const entetes = { 'x-utilisateur-id': client, 'x-roles': 'client' };
  const cree = await request(app.getHttpServer())
    .post('/paiements')
    .set(entetes)
    .set('idempotency-key', randomUUID())
    .send({ commandeId, operateur: 'mtn', telephone: '+237690120123' });
  assert.equal(cree.status, 202, JSON.stringify(cree.body));
  assert.equal(cree.body.referenceAgregateur, 'CP-777');

  const qs = new URLSearchParams({
    status: 'SUCCESSFUL',
    reference: 'CP-777',
    amount: '3500',
    external_reference: cree.body.id,
    signature: signerJwtHs256({}, CLE_WEBHOOK),
  });
  const rappel = await request(app.getHttpServer()).get(`/paiements/notifications/campay?${qs}`);
  assert.equal(rappel.status, 200);
  const lu = await request(app.getHttpServer()).get(`/paiements/${cree.body.id}`).set(entetes);
  assert.equal(lu.body.statut, 'reussi');

  const faux = await request(app.getHttpServer()).get(
    `/paiements/notifications/campay?${new URLSearchParams({ ...Object.fromEntries(qs), signature: 'x.y.z' })}`,
  );
  assert.equal(faux.status, 401);
});
