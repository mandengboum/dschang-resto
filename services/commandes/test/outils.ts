import 'reflect-metadata';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { Evenement } from '@resto/contracts';
import pg from 'pg';
import { AppModule } from '../src/app.module.js';
import { Base } from '../src/db/base.js';
import type { Carte } from '../src/domaine/prix.js';
import { RelaisOutbox } from '../src/evenements/outbox.js';
import { PUBLICATEUR, type Publicateur } from '../src/evenements/publicateur.js';
import { MAGASIN_IDEMPOTENCE, MagasinIdempotenceMemoire } from '../src/idempotence/magasin.js';
import { AbonnementsNats } from '../src/nats/abonnements.js';
import {
  SOURCE_RESTAURANTS,
  type SourceRestaurants,
} from '../src/restaurants/source-restaurants.js';

/** Base de test : DATABASE_URL_TEST, sinon la base `commandes_test` du PostgreSQL de Docker Compose. */
export const URL_TEST =
  process.env.DATABASE_URL_TEST ?? 'postgres://resto:resto_dev@localhost:5432/commandes_test';

export const RESTAURANT = '11111111-1111-4111-8111-111111111111';
export const AUTRE_RESTAURANT = '22222222-2222-4222-8222-222222222222';
export const PROPRIETAIRE = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
export const AUTRE_PROPRIETAIRE = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
export const CLIENT = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
export const AUTRE_CLIENT = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
export const ADMIN = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';

export const NDOLE = '0a000000-0000-4000-8000-000000000001';
export const POULET_DG = '0a000000-0000-4000-8000-000000000002';
export const JUS_FOLERE = '0a000000-0000-4000-8000-000000000003';
export const EPUISE = '0a000000-0000-4000-8000-000000000004';

export const carte = (): Carte => ({
  nom: 'Chez Mama Dschang',
  restaurantOuvert: true,
  statut: 'valide',
  services: { livraison: true, emporter: true, reservation: true },
  fraisLivraison: 500,
  zoneLivraison: ['foto', 'tsinkop'],
  plats: [
    { platId: NDOLE, nom: 'Ndolé crevettes', prix: 2500, disponible: true },
    { platId: POULET_DG, nom: 'Poulet DG', prix: 3500, disponible: true },
    { platId: JUS_FOLERE, nom: 'Jus de foléré', prix: 500, disponible: true },
    { platId: EPUISE, nom: 'Koki', prix: 1000, disponible: false },
  ],
});

export class FausseSourceRestaurants implements SourceRestaurants {
  cartes = new Map<string, Carte>([[RESTAURANT, carte()]]);
  proprietaires = new Map<string, string>([
    [RESTAURANT, PROPRIETAIRE],
    [AUTRE_RESTAURANT, AUTRE_PROPRIETAIRE],
  ]);
  /** Dernière requête `carte.verifier` reçue. */
  derniereVerification?: { restaurantId: string; platIds: string[] };

  async verifierCarte(restaurantId: string, platIds: string[]) {
    this.derniereVerification = { restaurantId, platIds };
    const c = this.cartes.get(restaurantId);
    if (!c) return null;
    // Comme Restaurants : seuls les plats demandés et connus sont renvoyés.
    return { ...c, plats: c.plats.filter((p) => platIds.includes(p.platId)) };
  }

  async estProprietaire(restaurantId: string, utilisateurId: string) {
    return this.proprietaires.get(restaurantId) === utilisateurId;
  }
}

export class FauxPublicateur implements Publicateur {
  publies: Evenement[] = [];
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

export const VIDER =
  'TRUNCATE commandes, lignes_commande, compteurs_numeros, historique_statuts, outbox, evenements_traites RESTART IDENTITY CASCADE';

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
  await creerBaseSiAbsente();
  const base = new Base(URL_TEST);
  await base.migrer();
  await base.pool.query(VIDER);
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
    // Pas de NATS dans les tests d'API : les requêtes internes sont testées sur RepondeurRequetes.
    .overrideProvider(AbonnementsNats)
    .useValue({})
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

/** En-têtes posés par la passerelle pour un utilisateur connecté. */
export const en = (utilisateurId: string, ...roles: string[]) => ({
  'x-utilisateur-id': utilisateurId,
  'x-roles': roles.join(','),
});
