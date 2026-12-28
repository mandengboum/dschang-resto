import 'reflect-metadata';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { Evenement } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import pg from 'pg';
import { AppModule } from '../src/app.module.js';
import { AbonnementsNats } from '../src/nats/abonnements.js';
import { Base } from '../src/db/base.js';
import { RelaisOutbox } from '../src/evenements/outbox.js';
import { PUBLICATEUR, type Publicateur } from '../src/evenements/publicateur.js';
import { MAGASIN_IDEMPOTENCE, MagasinIdempotenceMemoire } from '../src/idempotence/magasin.js';
import {
  HORLOGE,
  ReservationsService,
  type EvenementPaiementReservation,
} from '../src/reservations/reservations.service.js';
import {
  SOURCE_RESTAURANTS,
  type ConfigReservation,
  type SourceRestaurants,
} from '../src/restaurants/source-restaurants.js';

/** Base de test : DATABASE_URL_TEST, sinon la base `reservations_test` du PostgreSQL de Docker Compose. */
export const URL_TEST =
  process.env.DATABASE_URL_TEST ?? 'postgres://resto:resto_dev@localhost:5432/reservations_test';

// Mercredi 16 décembre 2026, 10 h à Dschang (UTC+1).
export const MAINTENANT = new Date('2026-12-16T09:00:00Z');
/** Horloge des tests ; `horloge.maintenant` peut être avancée dans un test. */
export const horloge = { maintenant: MAINTENANT };
export const RESTAURANT = '11111111-1111-4111-8111-111111111111';
export const AUTRE_RESTAURANT = '22222222-2222-4222-8222-222222222222';
export const PROPRIETAIRE = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
export const CLIENT = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
export const AUTRE_CLIENT = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
export const ADMIN = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';

export const STANDARD = '33333333-3333-4333-8333-333333333333';
export const VIP = '44444444-4444-4444-8444-444444444444';

export const CONFIG: ConfigReservation = {
  nom: 'Chez Mama Dschang',
  statut: 'valide',
  actif: true,
  dureeCreneauMinutes: 60,
  placesParCreneau: 10,
  tranches: [],
  typesTable: [{ id: STANDARD, nom: 'Standard', prix: 500, places: 10 }],
  // Tous les jours 11 h–15 h et 18 h–22 h.
  horaires: [1, 2, 3, 4, 5, 6, 7].flatMap((jour) => [
    { jour, ouverture: '11:00', fermeture: '15:00' },
    { jour, ouverture: '18:00', fermeture: '22:00' },
  ]),
};

export class FausseSourceRestaurants implements SourceRestaurants {
  configs = new Map<string, ConfigReservation>([[RESTAURANT, CONFIG]]);
  proprietaires = new Map<string, string>([[RESTAURANT, PROPRIETAIRE]]);

  async configReservation(id: string) {
    return this.configs.get(id) ?? null;
  }

  async estProprietaire(restaurantId: string, utilisateurId: string) {
    return this.proprietaires.get(restaurantId) === utilisateurId;
  }
}

export class FauxPublicateur implements Publicateur {
  publies: Evenement[] = [];
  preparations = 0;
  /** Nombre d'échecs à simuler avant que `preparer` réussisse (NATS pas encore joignable). */
  echecsAvantPret = 0;
  async preparer() {
    this.preparations++;
    if (this.preparations <= this.echecsAvantPret) throw new Error('NATS injoignable');
  }
  async publier(e: Evenement) {
    this.publies.push(e);
  }
}

async function creerBaseSiAbsente() {
  const url = new URL(URL_TEST);
  const nom = url.pathname.slice(1);
  url.pathname = '/postgres';
  const client = new pg.Client({ connectionString: url.toString() });
  await client.connect();
  const { rowCount } = await client.query('SELECT 1 FROM pg_database WHERE datname = $1', [nom]);
  if (!rowCount) await client.query(`CREATE DATABASE "${nom.replace(/"/g, '')}"`);
  await client.end();
}

export interface Contexte {
  app: INestApplication;
  base: Base;
  restaurants: FausseSourceRestaurants;
  publicateur: FauxPublicateur;
  outbox: RelaisOutbox;
  fermer(): Promise<void>;
}

export async function demarrer(): Promise<Contexte> {
  process.env.OUTBOX_INTERVALLE_MS = '0';
  process.env.CLOTURES_INTERVALLE_MS = '0';
  await creerBaseSiAbsente();
  const base = new Base(URL_TEST);
  await base.migrer();
  await base.pool.query(
    'TRUNCATE reservations, occupation_creneaux, historique_statuts, outbox, evenements_traites RESTART IDENTITY CASCADE',
  );
  const restaurants = new FausseSourceRestaurants();
  const publicateur = new FauxPublicateur();
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(Base)
    .useValue(base)
    .overrideProvider(SOURCE_RESTAURANTS)
    .useValue(restaurants)
    .overrideProvider(PUBLICATEUR)
    .useValue(publicateur)
    .overrideProvider(MAGASIN_IDEMPOTENCE)
    .useValue(new MagasinIdempotenceMemoire())
    // Pas de NATS dans les tests d'API : `surCompteSupprime` et `surPaiement` sont appelés directement.
    .overrideProvider(AbonnementsNats)
    .useValue({})
    .overrideProvider(HORLOGE)
    .useValue(() => horloge.maintenant)
    .compile();
  const app = moduleRef.createNestApplication({ logger: false });
  await app.init();
  return {
    app,
    base,
    restaurants,
    publicateur,
    outbox: app.get(RelaisOutbox),
    fermer: () => app.close(),
  };
}

/** Contact exigé par chaque demande de réservation. */
export const CONTACT = { clientNom: 'Awa Tchoumi', clientTelephone: '+237690000001' };

/** En-têtes posés par la passerelle pour un utilisateur connecté. */
export const en = (utilisateurId: string, ...roles: string[]) => ({
  'x-utilisateur-id': utilisateurId,
  'x-roles': roles.join(','),
});

export function evenementPaiement(
  etape: 'initie' | 'reussi' | 'echoue' | 'rembourse',
  reservationId: string,
  montant = 500,
): EvenementPaiementReservation {
  return {
    id: randomUUID(),
    sujet: `paiements.reservation.${etape}`,
    version: 1,
    produitLe: new Date().toISOString(),
    donnees: {
      paiementId: randomUUID(),
      reservationId,
      montant,
      operateur: 'mtn',
      referenceAgregateur: 'SIM-1',
      raison: 'REFUS_OPERATEUR',
    },
  };
}

/** Le client a payé la réservation (événement de Paiements appliqué). */
export const payer = (ctx: Contexte, reservationId: string) =>
  ctx.app.get(ReservationsService).surPaiement(evenementPaiement('reussi', reservationId));
