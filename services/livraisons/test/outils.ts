import 'reflect-metadata';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { Evenement, StatutCommande } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { Base } from '../src/db/base.js';
import { RelaisOutbox } from '../src/evenements/outbox.js';
import { PUBLICATEUR, type Publicateur } from '../src/evenements/publicateur.js';
import {
  SOURCES,
  type InfosLivraison,
  type Lecture,
  type Sources,
} from '../src/externe/sources.js';
import { CoursesService } from '../src/metier/courses.service.js';
import { AbonnementsNats } from '../src/nats/abonnements.js';

/** Base de test : DATABASE_URL_TEST, sinon la base `livraisons_test` du PostgreSQL de Docker Compose. */
export const URL_TEST =
  process.env.DATABASE_URL_TEST ??
  (process.env.DATABASE_URL
    ? process.env.DATABASE_URL.replace(/\/[^/]*$/, '/livraisons_test')
    : 'postgres://resto:resto_dev@localhost:5432/livraisons_test');

export const RESTAURANT = '11111111-1111-4111-8111-111111111111';
export const AUTRE_RESTAURANT = '22222222-2222-4222-8222-222222222222';
export const PROPRIETAIRE = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
export const AUTRE_PROPRIETAIRE = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
export const CLIENT = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
export const ADMIN = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
export const INDEPENDANT = 'f1f1f1f1-f1f1-4f1f-8f1f-f1f1f1f1f1f1';
export const AUTRE_INDEPENDANT = 'f2f2f2f2-f2f2-4f2f-8f2f-f2f2f2f2f2f2';

export const ADRESSE = {
  quartier: 'Foto',
  adresse: 'Derrière la pharmacie',
  telephone: '+237690000001',
};

export class FaussesSources implements Sources {
  proprietaires = new Map<string, string>([
    [RESTAURANT, PROPRIETAIRE],
    [AUTRE_RESTAURANT, AUTRE_PROPRIETAIRE],
  ]);
  noms = new Map<string, string>([
    [RESTAURANT, 'Chez Mama Dschang'],
    [AUTRE_RESTAURANT, 'Le Foléré'],
  ]);
  /** Comptes par téléphone (créés à la demande), et demandes reçues. */
  comptes = new Map<string, string>();
  rolesAjoutes: unknown[] = [];
  commandes = new Map<string, InfosLivraison>();
  commandesIndisponibles = false;

  async estProprietaire(restaurantId: string, utilisateurId: string) {
    return this.proprietaires.get(restaurantId) === utilisateurId;
  }
  async nomRestaurant(restaurantId: string): Promise<Lecture<string>> {
    const nom = this.noms.get(restaurantId);
    return nom ? { ok: true, valeur: nom } : { ok: false, raison: 'introuvable' };
  }
  async ajouterRoleLivreur(d: { utilisateurId: string } | { telephone: string; nom: string }) {
    this.rolesAjoutes.push(d);
    if ('utilisateurId' in d) return { utilisateurId: d.utilisateurId, cree: false };
    const existant = this.comptes.get(d.telephone);
    if (existant) return { utilisateurId: existant, cree: false };
    const id = randomUUID();
    this.comptes.set(d.telephone, id);
    return { utilisateurId: id, cree: true };
  }
  async livraisonCommande(commandeId: string): Promise<Lecture<InfosLivraison>> {
    if (this.commandesIndisponibles) return { ok: false, raison: 'indisponible' };
    const c = this.commandes.get(commandeId);
    return c ? { ok: true, valeur: c } : { ok: false, raison: 'introuvable' };
  }
  /** Prépare la réponse de `commandes.commande.livraison` pour une commande. */
  commande(commandeId: string, statut: StatutCommande = 'recue', aEncaisser = 3000) {
    this.commandes.set(commandeId, {
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'livraison',
      statut,
      aEncaisser,
      livraison: ADRESSE,
    });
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
  'TRUNCATE livreurs, restaurants_noms, collaborations, problemes, reclamations, courses, historique_courses, outbox, evenements_traites RESTART IDENTITY CASCADE';

export interface Contexte {
  app: INestApplication;
  base: Base;
  sources: FaussesSources;
  publicateur: FauxPublicateur;
  outbox: RelaisOutbox;
  courses: CoursesService;
  http(): ReturnType<typeof request>;
  /** Vide la base et les événements publiés. */
  vider(): Promise<void>;
  /** Événements écrits dans l'outbox depuis le dernier `vider`, publiés au passage. */
  evenements(): Promise<Evenement[]>;
  fermer(): Promise<void>;
}

export async function demarrer(): Promise<Contexte> {
  process.env.OUTBOX_INTERVALLE_MS = '0';
  process.env.PROBLEMES_INTERVALLE_MS = '0';
  process.env.LIVRAISONS_CLE_CODE = 'cle-des-tests';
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
    // Pas de NATS dans les tests d'API : les requêtes internes sont testées sur RepondeurRequetes.
    .overrideProvider(AbonnementsNats)
    .useValue({})
    .compile();
  const app = moduleRef.createNestApplication({ logger: false });
  await app.init();
  const outbox = app.get(RelaisOutbox);
  return {
    app,
    base,
    sources,
    publicateur,
    outbox,
    courses: app.get(CoursesService),
    http: () => request(app.getHttpServer()),
    async vider() {
      await base.pool.query(VIDER);
      publicateur.publies = [];
      sources.commandes.clear();
      sources.commandesIndisponibles = false;
    },
    async evenements() {
      await outbox.vider();
      return publicateur.publies;
    },
    fermer: () => app.close(),
  };
}

/** En-têtes posés par la passerelle pour un utilisateur connecté. */
export const en = (utilisateurId: string, ...roles: string[]) => ({
  'x-utilisateur-id': utilisateurId,
  'x-roles': roles.join(','),
});

export function evenementCommandeCreee(
  commandeId = randomUUID(),
  autres: Partial<Evenement<'commandes.commande.creee'>['donnees']> = {},
): Evenement<'commandes.commande.creee'> {
  return {
    id: randomUUID(),
    sujet: 'commandes.commande.creee',
    version: 1,
    produitLe: new Date().toISOString(),
    donnees: {
      commandeId,
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'livraison',
      modePaiement: 'especes',
      sousTotal: 2500,
      fraisLivraison: 500,
      total: 3000,
      commission: 125,
      ...autres,
    },
  };
}

export function evenementStatutCommande(
  commandeId: string,
  nouveau: StatutCommande,
  ancien: StatutCommande = 'recue',
): Evenement<'commandes.commande.statut_change'> {
  return {
    id: randomUUID(),
    sujet: 'commandes.commande.statut_change',
    version: 1,
    produitLe: new Date().toISOString(),
    donnees: {
      commandeId,
      restaurantId: RESTAURANT,
      clientId: CLIENT,
      mode: 'livraison',
      ancien,
      nouveau,
      parUtilisateurId: PROPRIETAIRE,
      ...(nouveau === 'annulee' || nouveau === 'refusee' ? { motif: 'rupture' } : {}),
    },
  };
}

/** Livreur indépendant validé par l'admin, disponible, en collaboration acceptée avec RESTAURANT. */
export async function independantRattache(
  ctx: Contexte,
  id = INDEPENDANT,
  telephone = '+237670000001',
) {
  const http = ctx.http();
  await http
    .post('/livreurs')
    .set(en(id, 'client'))
    .send({
      nom: 'Paul Livreur',
      telephone,
      pieceIdentiteUrl: 'https://exemple.cm/cni.jpg',
      moyen: 'moto',
    })
    .expect(201);
  await ctx
    .http()
    .post(`/admin/livreurs/${id}/decision`)
    .set(en(ADMIN, 'admin'))
    .send({ decision: 'valide' })
    .expect(200);
  const col = await ctx
    .http()
    .post('/livreurs/moi/collaborations')
    .set(en(id, 'livreur'))
    .send({ restaurantId: RESTAURANT })
    .expect(201);
  await ctx
    .http()
    .post(`/collaborations/${col.body.id}/statut`)
    .set(en(PROPRIETAIRE, 'restaurateur'))
    .send({ statut: 'acceptee' })
    .expect(200);
  await ctx
    .http()
    .put('/livreurs/moi/disponibilite')
    .set(en(id, 'livreur'))
    .send({ disponible: true })
    .expect(200);
  return col.body.id as string;
}

/** Commande en livraison et sa course `a_attribuer` ; renvoie la course vue par le client (avec le code). */
export async function nouvelleCourse(
  ctx: Contexte,
  autres: Parameters<typeof evenementCommandeCreee>[1] = {},
) {
  const commandeId = randomUUID();
  ctx.sources.commande(commandeId, 'recue', autres.modePaiement === 'mobile_money' ? 0 : 3000);
  await ctx.courses.surCommandeCreee(evenementCommandeCreee(commandeId, autres));
  const res = await ctx
    .http()
    .get(`/commandes/${commandeId}/course`)
    .set(en(CLIENT, 'client'))
    .expect(200);
  return res.body as { id: string; commandeId: string; codeRemise: string; statut: string };
}
