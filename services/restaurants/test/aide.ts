import 'reflect-metadata';
import { randomBytes, randomUUID } from 'node:crypto';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import pg from 'pg';
import type { Evenement } from '@resto/contracts';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule, configurerApp } from '../src/app.module.js';
import { Base } from '../src/base/base.js';
import type { Cloudinary } from '../src/medias/cloudinary.js';
import { RestaurantsService } from '../src/restaurants/restaurants.service.js';

/**
 * Tests d'intégration sur le PostgreSQL de Docker Compose (`pnpm infra:up`) ou de la CI
 * (`DATABASE_URL`, ou `TEST_DATABASE_URL` pour viser un autre serveur).
 * Chaque fichier de test crée sa propre base jetable, puis la supprime.
 */
const URL_SERVEUR =
  process.env.TEST_DATABASE_URL ??
  process.env.DATABASE_URL ??
  'postgres://resto:resto_dev@localhost:5432/resto';

export const DEMO = {
  proprietaire: '00000000-0000-4000-8000-000000000101',
  mamaNdole: '10000000-0000-4000-8000-000000000001',
  braiseFoto: '10000000-0000-4000-8000-000000000002',
  campus: '10000000-0000-4000-8000-000000000003',
  terrasse: '10000000-0000-4000-8000-000000000004',
  boulangerie: '10000000-0000-4000-8000-000000000005',
  ndoleCrevettes: '20000000-0000-4000-8000-000000000101',
  ndoleAccompagnement: '20000000-0000-4000-8000-000000000204',
};

export const ADMIN = {
  'x-utilisateur-id': '00000000-0000-4000-8000-000000000001',
  'x-roles': 'admin',
};
export const PROPRIO_DEMO = { 'x-utilisateur-id': DEMO.proprietaire, 'x-roles': 'restaurateur' };
export const AUTRE_RESTO = {
  'x-utilisateur-id': '00000000-0000-4000-8000-000000000202',
  'x-roles': 'restaurateur',
};
export const CLIENT = {
  'x-utilisateur-id': '00000000-0000-4000-8000-000000000303',
  'x-roles': 'client',
};

export interface Contexte {
  app: INestApplication;
  base: Base;
  service: RestaurantsService;
  horloge: { date: Date; maintenant(): Date };
  fermer(): Promise<void>;
}

export async function demarrer(
  options: {
    cloudinary?: Cloudinary;
    natsUrl?: string;
    reessaiAvisMs?: number;
    espaceNats?: string;
  } = {},
): Promise<Contexte> {
  const nomBase = `restaurants_test_${randomBytes(4).toString('hex')}`;
  const admin = new pg.Client({ connectionString: URL_SERVEUR });
  await admin.connect();
  await admin.query(`CREATE DATABASE ${nomBase}`);
  await admin.end();

  const url = new URL(URL_SERVEUR);
  url.pathname = `/${nomBase}`;
  const base = new Base(url.toString());
  await base.migrer();
  await base.chargerDemo();

  // Mercredi 16 décembre 2026, 12 h 00 à Dschang (UTC+1).
  const horloge = {
    date: new Date('2026-12-16T11:00:00Z'),
    maintenant() {
      return this.date;
    },
  };
  const moduleRef = await Test.createTestingModule({
    imports: [AppModule.avec({ base, horloge, ...options })],
  }).compile();
  const app = configurerApp(
    moduleRef.createNestApplication<NestExpressApplication>({ logger: false }),
  );
  await app.init();

  return {
    app,
    base,
    horloge,
    service: app.get(RestaurantsService),
    async fermer() {
      await app.close();
      await base.fermer();
      const c = new pg.Client({ connectionString: URL_SERVEUR });
      await c.connect();
      await c.query(`DROP DATABASE IF EXISTS ${nomBase} WITH (FORCE)`);
      await c.end();
    },
  };
}

export async function evenements(base: Base, sujet?: string) {
  const { rows } = await base.query<{
    sujet: string;
    enveloppe: { donnees: Record<string, unknown> };
  }>(
    `SELECT sujet, enveloppe FROM outbox WHERE ($1::text IS NULL OR sujet = $1) ORDER BY cree_le`,
    [sujet ?? null],
  );
  return rows;
}

/** Enveloppe d'événement du service Avis, pour les tests. */
export function evenementAvis(
  restaurantId: string,
  noteMoyenne: number,
  nombreAvis: number,
  produitLe: string,
  sujet: 'avis.avis.publie' | 'avis.avis.masque' = 'avis.avis.publie',
): Evenement<'avis.avis.publie' | 'avis.avis.masque'> {
  const commun = { avisId: randomUUID(), restaurantId, noteMoyenne, nombreAvis };
  return {
    id: randomUUID(),
    sujet,
    version: 1,
    produitLe,
    donnees:
      sujet === 'avis.avis.publie'
        ? { ...commun, clientId: randomUUID(), note: 4 }
        : { ...commun, adminId: randomUUID(), motif: 'Propos injurieux' },
  } as Evenement<'avis.avis.publie' | 'avis.avis.masque'>;
}
