import 'reflect-metadata';
import { randomUUID } from 'node:crypto';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { DocOutbox } from '@resto/base-mongo';
import type { Evenement } from '@resto/contracts';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule, configurerApp } from '../src/app.module.js';
import { Base } from '../src/db/base.js';
import type { Cloudinary } from '../src/medias/cloudinary.js';
import { RestaurantsService } from '../src/restaurants/restaurants.service.js';

/**
 * Tests d'intégration sur le MongoDB de Docker Compose (`pnpm infra:up`) ou de la CI (`MONGODB_URL`),
 * dans la base jetable `restaurants_test`, vidée avant chaque fichier de test.
 */
const BASE_TEST = 'restaurants_test';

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
  const base = new Base(BASE_TEST);
  await base.migrer();
  await base.vider();
  await base.migrer(); // Quartiers et types de cuisine.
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
    },
  };
}

export async function evenements(base: Base, sujet?: string) {
  return base.acces
    .col<Omit<DocOutbox, 'enveloppe'> & { enveloppe: { donnees: Record<string, unknown> } }>(
      'outbox',
    )
    .trouver(sujet ? { sujet } : {}, { sort: { cree_le: 1, ordre: 1 } });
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
