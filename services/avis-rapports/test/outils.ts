import 'reflect-metadata';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { Evenement, SujetEvenement, ChargesUtiles } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import pg from 'pg';
import { AppModule } from '../src/app.module.js';
import { Base } from '../src/db/base.js';
import { RelaisOutbox } from '../src/evenements/outbox.js';
import { PUBLICATEUR, type Publicateur } from '../src/evenements/publicateur.js';
import { PublicateurJetStream } from '../src/evenements/publicateur-jetstream.js';
import { ErreurMetier } from '../src/http/erreurs.js';
import {
  SOURCES,
  type CommandeLue,
  type ResumeRestaurant,
  type SourcesExternes,
} from '../src/sources/sources.js';
import { ConsommateursVentes } from '../src/ventes/consommateurs.js';
import { ProjectionVentes } from '../src/ventes/projection.js';

/** Base de test : DATABASE_URL_TEST, sinon la base `avis_rapports_test` du PostgreSQL de Docker Compose. */
export const URL_TEST =
  process.env.DATABASE_URL_TEST ?? 'postgres://resto:resto_dev@localhost:5432/avis_rapports_test';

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

export class FaussesSources implements SourcesExternes {
  /** Couples `client:restaurant` ayant une commande terminée. */
  commandesTerminees = new Set<string>([
    `${CLIENT}:${RESTAURANT}`,
    `${AUTRE_CLIENT}:${RESTAURANT}`,
  ]);
  noms = new Map<string, string>([
    [CLIENT, 'Amina Ngo Bassa'],
    [AUTRE_CLIENT, 'Paul Fotso'],
  ]);
  restaurants = new Map<string, ResumeRestaurant>([
    [RESTAURANT, { nom: 'Chez Mama Dschang', quartier: 'Foto', proprietaireId: PROPRIETAIRE }],
    [
      AUTRE_RESTAURANT,
      { nom: 'Le Foléré', quartier: 'Tsinkop', proprietaireId: AUTRE_PROPRIETAIRE },
    ],
  ]);
  commandes = new Map<string, CommandeLue>();
  /** Images de la plateforme, par adresse. */
  images = new Map<string, Buffer>();
  indisponible = false;
  lecturesCommandes = 0;

  private verifier() {
    if (this.indisponible) throw new ErreurMetier('SERVICE_INDISPONIBLE');
  }

  async aCommandeTerminee(clientId: string, restaurantId: string) {
    this.verifier();
    return this.commandesTerminees.has(`${clientId}:${restaurantId}`);
  }
  async nomUtilisateur(id: string) {
    return this.indisponible ? undefined : this.noms.get(id);
  }
  async estProprietaire(restaurantId: string, utilisateurId: string) {
    this.verifier();
    return this.restaurants.get(restaurantId)?.proprietaireId === utilisateurId;
  }
  async resumeRestaurant(restaurantId: string) {
    this.verifier();
    return this.restaurants.get(restaurantId) ?? null;
  }
  async lireImage(url: string) {
    return this.images.get(url) ?? null;
  }
  async lireCommande(commandeId: string) {
    this.verifier();
    this.lecturesCommandes++;
    return this.commandes.get(commandeId) ?? null;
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
  'TRUNCATE avis, ventes_lignes, ventes_commandes, ventes_reservations, outbox, evenements_traites';

export interface Contexte {
  app: INestApplication;
  base: Base;
  sources: FaussesSources;
  publicateur: FauxPublicateur;
  outbox: RelaisOutbox;
  projection: ProjectionVentes;
  /** Événements écrits dans l'outbox (publiés ou non), dans l'ordre. */
  evenements(): Promise<Evenement[]>;
  fermer(): Promise<void>;
}

export async function demarrer(): Promise<Contexte> {
  process.env.OUTBOX_INTERVALLE_MS = '0';
  process.env.LIGNES_INTERVALLE_MS = '0';
  await creerBaseSiAbsente();
  const base = new Base(URL_TEST);
  await base.migrer();
  await base.pool.query(VIDER);
  const sources = new FaussesSources();
  const publicateur = new FauxPublicateur();
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(Base)
    .useValue(base)
    .overrideProvider(SOURCES)
    .useValue(sources)
    .overrideProvider(PUBLICATEUR)
    .useValue(publicateur)
    // Pas de NATS dans les tests d'API : la projection est appelée directement.
    .overrideProvider(ConsommateursVentes)
    .useValue({})
    .overrideProvider(PublicateurJetStream)
    .useValue({})
    .compile();
  const app = moduleRef.createNestApplication({ logger: false });
  await app.init();
  return {
    app,
    base,
    sources,
    publicateur,
    outbox: app.get(RelaisOutbox),
    projection: app.get(ProjectionVentes),
    evenements: async () =>
      (
        await base.pool.query<{ enveloppe: Evenement }>(
          'SELECT enveloppe FROM outbox ORDER BY cree_le, id',
        )
      ).rows.map((r) => r.enveloppe),
    fermer: () => app.close(),
  };
}

/** En-têtes posés par la passerelle pour un utilisateur connecté. */
export const en = (utilisateurId: string, ...roles: string[]) => ({
  'x-utilisateur-id': utilisateurId,
  'x-roles': roles.join(','),
});

/** Enveloppe d'événement reçu, datée de `produitLe`. */
export function evenement<S extends SujetEvenement>(
  sujet: S,
  donnees: ChargesUtiles[S],
  produitLe = new Date().toISOString(),
  id: string = randomUUID(),
): Evenement<S> {
  return { id, sujet, version: 1, produitLe, donnees };
}
