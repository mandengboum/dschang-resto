import 'reflect-metadata';
import type { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import type { Evenement, Langue, SujetEvenement, ChargesUtiles } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { AppModule } from '../src/app.module.js';
import { Base } from '../src/db/base.js';
import type { DocNotification } from '../src/db/collections.js';
import { ANNUAIRE, type Annuaire } from '../src/destinataires/annuaire.js';
import { RelaisOutbox } from '../src/evenements/outbox.js';
import { PUBLICATEUR, type Publicateur } from '../src/evenements/publicateur.js';
import { TraitementEvenements } from '../src/evenements/traitement.js';
import { ConsommateursNats } from '../src/nats/consommateurs.js';
import {
  ENVOYEUR_PUSH,
  type EnvoyeurPush,
  type MessagePush,
  type ResultatPush,
} from '../src/push/envoyeur.js';
import { PlanificateurRappels } from '../src/rappels/planificateur.js';

/** Base de test, vidée à chaque lancement, sur le MongoDB de Docker Compose ou de `MONGODB_URL`. */
export const BASE_TEST = 'notifications_test';

export const RESTAURANT = '11111111-1111-4111-8111-111111111111';
export const AUTRE_RESTAURANT = '22222222-2222-4222-8222-222222222222';
export const PROPRIETAIRE = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
export const AUTRE_PROPRIETAIRE = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
export const CLIENT = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
export const AUTRE_CLIENT = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
export const ADMIN = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
export const LIVREUR = 'ffffffff-ffff-4fff-8fff-ffffffffffff';

export class FauxAnnuaire implements Annuaire {
  langues = new Map<string, Langue>();
  restaurants = new Map<string, { nom: string; proprietaireId: string }>([
    [RESTAURANT, { nom: 'Chez Mama Dschang', proprietaireId: PROPRIETAIRE }],
    [AUTRE_RESTAURANT, { nom: 'Le Foto', proprietaireId: AUTRE_PROPRIETAIRE }],
  ]);
  comptesEnPanne = false;
  restaurantsEnPanne = false;
  appelsRestaurant = 0;

  async langue(id: string) {
    if (this.comptesEnPanne) throw new Error('délai dépassé');
    return this.langues.get(id) ?? null;
  }

  async restaurant(id: string) {
    this.appelsRestaurant++;
    if (this.restaurantsEnPanne) throw new Error('délai dépassé');
    return this.restaurants.get(id) ?? null;
  }
}

export class FauxEnvoyeur implements EnvoyeurPush {
  envois: { jeton: string; message: MessagePush }[] = [];
  invalides = new Set<string>();
  async envoyer(jeton: string, message: MessagePush): Promise<ResultatPush> {
    if (this.invalides.has(jeton)) return 'jeton_invalide';
    this.envois.push({ jeton, message });
    return 'ok';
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
  annuaire: FauxAnnuaire;
  envoyeur: FauxEnvoyeur;
  publicateur: FauxPublicateur;
  outbox: RelaisOutbox;
  traitement: TraitementEvenements;
  rappels: PlanificateurRappels;
  vider(): Promise<void>;
  fermer(): Promise<void>;
}

export async function demarrer(): Promise<Contexte> {
  process.env.OUTBOX_INTERVALLE_MS = '0';
  process.env.RAPPELS_INTERVALLE_MS = '0';
  const base = new Base(BASE_TEST);
  await base.migrer();
  await base.vider();
  const annuaire = new FauxAnnuaire();
  const envoyeur = new FauxEnvoyeur();
  const publicateur = new FauxPublicateur();
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(Base)
    .useValue(base)
    .overrideProvider(ANNUAIRE)
    .useValue(annuaire)
    .overrideProvider(ENVOYEUR_PUSH)
    .useValue(envoyeur)
    .overrideProvider(PUBLICATEUR)
    .useValue(publicateur)
    // Pas de NATS ici : les événements sont passés directement à TraitementEvenements (voir nats.test.ts).
    .overrideProvider(ConsommateursNats)
    .useValue({})
    .compile();
  const app = moduleRef.createNestApplication({ logger: false });
  await app.init();
  const ctx: Contexte = {
    app,
    base,
    annuaire,
    envoyeur,
    publicateur,
    outbox: app.get(RelaisOutbox),
    traitement: app.get(TraitementEvenements),
    rappels: app.get(PlanificateurRappels),
    vider: async () => {
      await base.vider();
      envoyeur.envois = [];
      envoyeur.invalides.clear();
      publicateur.publies = [];
      annuaire.langues.clear();
      annuaire.comptesEnPanne = false;
      annuaire.restaurantsEnPanne = false;
      annuaire.appelsRestaurant = 0;
    },
    fermer: () => app.close(),
  };
  return ctx;
}

/** Enveloppe d'événement, `id` neuf sauf si fourni. */
export function evt<S extends SujetEvenement>(
  sujet: S,
  donnees: ChargesUtiles[S],
  id = randomUUID(),
): Evenement<S> {
  return { id, sujet, version: 1, produitLe: new Date().toISOString(), donnees };
}

/** En-têtes posés par la passerelle pour un utilisateur connecté. */
export const en = (utilisateurId: string, ...roles: string[]) => ({
  'x-utilisateur-id': utilisateurId,
  'x-roles': roles.join(','),
});

export async function boite(base: Base, utilisateurId: string) {
  const docs = await base.acces
    .col<DocNotification>('notifications')
    .trouver({ utilisateur_id: utilisateurId }, { sort: { cree_le: 1 } });
  return docs.map(({ type, titre, texte, lien }) => ({ type, titre, texte, lien }));
}
