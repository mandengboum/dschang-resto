import 'reflect-metadata';
import { generateKeyPairSync } from 'node:crypto';
import { Test } from '@nestjs/testing';
import type { INestApplication } from '@nestjs/common';
import { AppModule } from '../src/app.module.js';
import { HORLOGE } from '../src/commun/horloge.js';
import { SECRET_CODES } from '../src/domaine/codes-sms.service.js';
import { COUT_BCRYPT } from '../src/domaine/comptes.service.js';
import { CLE_PRIVEE_JWT } from '../src/domaine/jetons.service.js';
import {
  ACTIVITE_UTILISATEUR,
  DEPOT_JETONS,
  DEPOT_UTILISATEURS,
  ENVOYEUR_EMAIL,
  ENVOYEUR_SMS,
  STOCKAGE_CODES,
  VERIFICATEUR_GOOGLE,
} from '../src/domaine/modele.js';
import { CLIENT_REDIS } from '../src/infra/codes.redis.js';
import { PUBLIEUR_OUTBOX } from '../src/infra/outbox.nats.js';
import { REPONDEUR_NATS } from '../src/nats/repondeur.nats.js';
import { POOL_PG } from '../src/infra/pg.js';
import {
  ActiviteFactice,
  DepotJetonsMemoire,
  DepotUtilisateursMemoire,
  EnvoyeurEmailMemoire,
  EnvoyeurSmsMemoire,
  HorlogeFixe,
  StockageCodesMemoire,
  VerificateurGoogleFactice,
} from './fakes.js';

export const CLES = generateKeyPairSync('ed25519');

/** Application complète (contrôleurs, validation, filtre d'erreurs) sur des dépôts en mémoire. */
export async function monterEnMemoire() {
  const horloge = new HorlogeFixe();
  const sms = new EnvoyeurSmsMemoire();
  const emails = new EnvoyeurEmailMemoire();
  const utilisateurs = new DepotUtilisateursMemoire();
  const jetons = new DepotJetonsMemoire();
  const activite = new ActiviteFactice();
  const codes = new StockageCodesMemoire(horloge);
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(POOL_PG)
    .useValue({ end: async () => undefined })
    .overrideProvider(CLIENT_REDIS)
    .useValue({ disconnect: () => undefined })
    .overrideProvider(PUBLIEUR_OUTBOX)
    .useValue({})
    .overrideProvider(REPONDEUR_NATS)
    .useValue({})
    .overrideProvider(HORLOGE)
    .useValue(horloge)
    .overrideProvider(ENVOYEUR_SMS)
    .useValue(sms)
    .overrideProvider(ENVOYEUR_EMAIL)
    .useValue(emails)
    .overrideProvider(VERIFICATEUR_GOOGLE)
    .useValue(new VerificateurGoogleFactice())
    .overrideProvider(DEPOT_UTILISATEURS)
    .useValue(utilisateurs)
    .overrideProvider(ACTIVITE_UTILISATEUR)
    .useValue(activite)
    .overrideProvider(DEPOT_JETONS)
    .useValue(jetons)
    .overrideProvider(STOCKAGE_CODES)
    .useValue(codes)
    .overrideProvider(CLE_PRIVEE_JWT)
    .useValue(CLES.privateKey)
    .overrideProvider(SECRET_CODES)
    .useValue('secret-de-test')
    .overrideProvider(COUT_BCRYPT)
    .useValue(4)
    .compile();
  const app: INestApplication = moduleRef.createNestApplication({ logger: false });
  await app.init();
  return { app, horloge, sms, emails, utilisateurs, jetons, activite };
}
