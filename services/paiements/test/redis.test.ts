import 'reflect-metadata';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { Simulateur } from '../src/fournisseurs/simulateur.js';
import { creerClientRedis, IdempotenceRedis } from '../src/infra/idempotence-redis.js';
import { PaiementsService } from '../src/paiements.service.js';
import { CommandesFaux, DepotMemoire } from './doubles.js';

// Redis injoignable (port fermé) : POST /paiements doit répondre 503 en moins de 2 s, sans rester bloqué.
test('sans Redis, POST /paiements répond 503 SERVICE_INDISPONIBLE en moins de 2 s', async (t) => {
  const redis = creerClientRedis('redis://127.0.0.1:1');
  const depot = new DepotMemoire();
  const commandes = new CommandesFaux();
  const commandeId = randomUUID();
  const client = randomUUID();
  commandes.commandes.set(commandeId, {
    clientId: client,
    reponse: { total: 2000, modePaiement: 'mobile_money', statut: 'recue' },
  });
  const simulateur = new Simulateur({
    secret: 's',
    urlNotification: 'http://x',
    envoyer: async () => 200,
  });
  const service = new PaiementsService(
    depot,
    commandes,
    new Map([[simulateur.nom, simulateur]]),
    'simulateur',
  );
  const moduleRef = await Test.createTestingModule({
    imports: [AppModule.avec({ service, idempotence: new IdempotenceRedis(redis) })],
  }).compile();
  const app = moduleRef.createNestApplication({ rawBody: true });
  await app.init();
  t.after(async () => {
    simulateur.arreter();
    redis.disconnect();
    await app.close();
  });

  for (let i = 0; i < 2; i++) {
    const debut = Date.now();
    const res = await request(app.getHttpServer())
      .post('/paiements')
      .set({ 'x-utilisateur-id': client, 'x-roles': 'client', 'idempotency-key': randomUUID() })
      .send({ commandeId, operateur: 'mtn', telephone: '+237690120123' });
    const duree = Date.now() - debut;
    assert.equal(res.status, 503);
    assert.equal(res.body.code, 'SERVICE_INDISPONIBLE');
    assert.ok(duree < 2000, `réponse en ${duree} ms`);
  }
  assert.equal(depot.paiements.size, 0, 'aucun paiement lancé sans idempotence');
});

// Avec Redis (REDIS_URL en CI et en local) : réservation, rejeu, conflit, libération.
test(
  'IdempotenceRedis sur un vrai Redis',
  { skip: process.env.REDIS_URL ? false : 'REDIS_URL non défini' },
  async (t) => {
    const redis = creerClientRedis(process.env.REDIS_URL!);
    t.after(() => redis.disconnect());
    await new Promise((ok) => redis.once('ready', ok));
    const magasin = new IdempotenceRedis(redis);
    const cle = `test:${randomUUID()}`;
    assert.deepEqual(await magasin.reserver(cle, 'a'), { etat: 'nouvelle' });
    assert.deepEqual(
      await magasin.reserver(cle, 'a'),
      { etat: 'conflit' },
      'première demande en cours',
    );
    await magasin.enregistrer(cle, 'a', { statut: 202, corps: { id: 1 } });
    assert.deepEqual(await magasin.reserver(cle, 'a'), {
      etat: 'rejeu',
      reponse: { statut: 202, corps: { id: 1 } },
    });
    assert.deepEqual(await magasin.reserver(cle, 'b'), { etat: 'conflit' });
    const ttl = await redis.ttl(`idem:${cle}`);
    assert.ok(ttl > 86_000 && ttl <= 86_400, `TTL ${ttl} s`);
    await magasin.liberer(cle);
    assert.deepEqual(await magasin.reserver(cle, 'b'), { etat: 'nouvelle' });
    await magasin.liberer(cle);
  },
);
