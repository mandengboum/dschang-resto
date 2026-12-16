import 'reflect-metadata';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { get } from 'node:http';
import type { AddressInfo } from 'node:net';
import { Test } from '@nestjs/testing';
import type { INestApplication } from '@nestjs/common';
import request from 'supertest';
import type { Evenement } from '@resto/contracts';
import { AppModule } from '../src/app.module.js';
import { VERIFICATEUR_JETON } from '../src/auth/verificateur-jeton.js';
import { SOURCE_COMMANDES, type SourceCommandes } from '../src/flux/source-commandes.js';

const UTILISATEURS: Record<string, { utilisateurId: string; roles: string[] }> = {
  client: { utilisateurId: 'u-client', roles: ['client'] },
  resto: { utilisateurId: 'u-resto', roles: ['restaurateur'] },
  autre: { utilisateurId: 'u-autre', roles: ['client'] },
};

const commandes: Record<string, Record<string, unknown>> = {
  c1: { id: 'c1', restaurantId: 'r1', clientId: 'u-client', statut: 'recue' },
};
let abonnes: Array<{ depuis?: number; cb: (s: number, e: Evenement) => void }> = [];

const source: SourceCommandes = {
  async suivre(depuis, cb) {
    const a = { depuis, cb };
    abonnes.push(a);
    return async () => {
      abonnes = abonnes.filter((x) => x !== a);
    };
  },
  async lire(id) {
    return commandes[id] ?? null;
  },
  async estProprietaire(restaurantId, utilisateurId) {
    return restaurantId === 'r1' && utilisateurId === 'u-resto';
  },
};

function publier(sequence: number, commandeId: string, restaurantId: string) {
  const e = {
    id: `e${sequence}`,
    sujet: 'commandes.commande.statut_change',
    donnees: { commandeId, restaurantId },
  };
  for (const a of abonnes) a.cb(sequence, e as unknown as Evenement);
}

let app: INestApplication;
let port: number;

before(async () => {
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(VERIFICATEUR_JETON)
    .useValue({ verifier: async (j: string) => UTILISATEURS[j] ?? null })
    .overrideProvider(SOURCE_COMMANDES)
    .useValue(source)
    .compile();
  app = moduleRef.createNestApplication({ bodyParser: false });
  app.setGlobalPrefix('api/v1', { exclude: ['health'] });
  await app.listen(0);
  port = (app.getHttpServer().address() as AddressInfo).port;
});

after(() => app.close());

/** Ouvre un flux SSE et renvoie le texte reçu jusqu'à `attendre` (ou 1 s). */
function ouvrir(chemin: string, jeton: string, enTetes: Record<string, string> = {}) {
  return new Promise<{ statut: number; texte: () => string; fermer: () => void; type?: string }>(
    (ok) => {
      const req = get(
        { port, path: chemin, headers: { authorization: `Bearer ${jeton}`, ...enTetes } },
        (res) => {
          let texte = '';
          res.on('data', (c) => (texte += c));
          ok({
            statut: res.statusCode!,
            type: res.headers['content-type'],
            texte: () => texte,
            fermer: () => req.destroy(),
          });
        },
      );
    },
  );
}

const attendre = (ms: number) => new Promise((r) => setTimeout(r, ms));

test('flux du restaurant : le propriétaire reçoit la commande complète de son restaurant seulement', async () => {
  const flux = await ouvrir('/api/v1/restaurants/r1/commandes/flux', 'resto');
  assert.equal(flux.statut, 200);
  assert.match(flux.type!, /text\/event-stream/);
  publier(7, 'c1', 'r1');
  publier(8, 'c9', 'r2');
  await attendre(50);
  assert.match(flux.texte(), /id: 7\nevent: commande\ndata: \{"id":"c1".*"statut":"recue"\}/);
  assert.doesNotMatch(flux.texte(), /id: 8/);
  flux.fermer();
  await attendre(20);
  assert.equal(abonnes.length, 0, 'abonnement libéré à la fermeture');
});

test('flux du restaurant : un autre utilisateur reçoit 403', async () => {
  const res = await request(app.getHttpServer())
    .get('/api/v1/restaurants/r1/commandes/flux')
    .set('Authorization', 'Bearer client');
  assert.equal(res.status, 403);
  assert.equal(res.body.code, 'NON_PROPRIETAIRE');
});

test('flux : sans jeton 401', async () => {
  const res = await request(app.getHttpServer()).get('/api/v1/commandes/c1/flux');
  assert.equal(res.status, 401);
});

test('flux de commande : le client suit sa commande, reprise avec Last-Event-ID', async () => {
  const flux = await ouvrir('/api/v1/commandes/c1/flux', 'client', { 'last-event-id': '41' });
  assert.equal(flux.statut, 200);
  assert.equal(abonnes.at(-1)?.depuis, 42);
  publier(42, 'c1', 'r1');
  await attendre(50);
  assert.match(flux.texte(), /id: 42\nevent: commande/);
  flux.fermer();
});

test("flux de commande : la commande d'un autre client 403, inconnue 404", async () => {
  const a = await request(app.getHttpServer())
    .get('/api/v1/commandes/c1/flux')
    .set('Authorization', 'Bearer autre');
  assert.equal(a.status, 403);
  const b = await request(app.getHttpServer())
    .get('/api/v1/commandes/zz/flux')
    .set('Authorization', 'Bearer client');
  assert.equal(b.status, 404);
});
