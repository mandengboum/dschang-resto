import 'reflect-metadata';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { DocOutbox } from '@resto/base-mongo';
import type { Evenement, SujetEvenement, ChargesUtiles } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { AppModule } from '../src/app.module.js';
import { Base } from '../src/db/base.js';
import type {
  DocAvis,
  DocCommentaire,
  DocVente,
  DocVenteReservation,
} from '../src/db/collections.js';
import { RelaisOutbox } from '../src/evenements/outbox.js';
import { PUBLICATEUR, type Publicateur } from '../src/evenements/publicateur.js';
import { PublicateurJetStream } from '../src/evenements/publicateur-jetstream.js';
import { ErreurMetier } from '../src/http/erreurs.js';
import {
  SOURCES,
  type CommandeLue,
  type CourseLue,
  type ResumeRestaurant,
  type SourcesExternes,
} from '../src/sources/sources.js';
import { ConsommateursVentes } from '../src/ventes/consommateurs.js';
import { ProjectionVentes } from '../src/ventes/projection.js';

/** Base de test, vidée à chaque lancement, sur le MongoDB de Docker Compose ou de `MONGODB_URL`. */
export const BASE_TEST = 'avis_rapports_test';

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
  courses = new Map<string, CourseLue>();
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
  async lireCourse(courseId: string) {
    this.verifier();
    return this.courses.get(courseId) ?? null;
  }
}

export class FauxPublicateur implements Publicateur {
  publies: Evenement[] = [];
  async publier(e: Evenement) {
    this.publies.push(e);
  }
}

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
  const base = new Base(BASE_TEST);
  await base.migrer();
  await base.vider();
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
        await base.acces.col<DocOutbox>('outbox').trouver({}, { sort: { cree_le: 1, ordre: 1 } })
      ).map((r) => r.enveloppe),
    fermer: () => app.close(),
  };
}

/** Collections, pour préparer ou vérifier un cas directement en base. */
export const avis = (ctx: Contexte) => ctx.base.acces.col<DocAvis>('avis');
export const commentaires = (ctx: Contexte) => ctx.base.acces.col<DocCommentaire>('commentaires');
export const ventes = (ctx: Contexte) => ctx.base.acces.col<DocVente>('ventes_commandes');
export const ventesReservations = (ctx: Contexte) =>
  ctx.base.acces.col<DocVenteReservation>('ventes_reservations');

/** Commande terminée d'un client, telle que la vue des ventes la garde. */
export const venteTerminee = (
  ctx: Contexte,
  client: string,
  plat: { id: string; nom: string },
  mode: 'livraison' | 'sur_place' = 'livraison',
  statut = mode === 'livraison' ? 'livree' : 'servie',
) =>
  ventes(ctx).inserer({
    _id: randomUUID(),
    restaurant_id: RESTAURANT,
    client_id: client,
    mode,
    mode_paiement: 'especes',
    statut,
    statut_paiement: 'reussi',
    sous_total: 2000,
    frais_livraison: 500,
    total: 2500,
    commission: 100,
    annulee_par_client: false,
    lignes: [{ plat_id: plat.id, nom: plat.nom, prix_unitaire: 2000, quantite: 1 }],
    lignes_chargees: true,
    essais_lignes: 0,
    reduction: 0,
    reduction_restaurant_id: null,
    cree_le: new Date(),
  });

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
