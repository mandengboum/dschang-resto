import { Inject, Module, OnApplicationShutdown } from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import type { Redis } from 'ioredis';
import type pg from 'pg';
import { AdminController } from './admin/admin.controller.js';
import { AuthController } from './auth/auth.controller.js';
import { FiltreErreurs } from './commun/erreurs.js';
import { HORLOGE, horlogeSysteme } from './commun/horloge.js';
import { pemDepuisEnv } from './config.js';
import { CodesEmailService } from './domaine/codes-email.service.js';
import { CodesSmsService, SECRET_CODES } from './domaine/codes-sms.service.js';
import { COUT_BCRYPT, ComptesService } from './domaine/comptes.service.js';
import { CLE_PRIVEE_JWT, JetonsService } from './domaine/jetons.service.js';
import { clePrivee } from './domaine/jwt.js';
import {
  ACTIVITE_UTILISATEUR,
  DEPOT_JETONS,
  DEPOT_UTILISATEURS,
  ENVOYEUR_EMAIL,
  ENVOYEUR_SMS,
  STOCKAGE_CODES,
  VERIFICATEUR_GOOGLE,
} from './domaine/modele.js';
import { HealthController } from './health/health.controller.js';
import { CLIENT_REDIS, creerClientRedis, StockageCodesRedis } from './infra/codes.redis.js';
import { DepotJetonsPg } from './infra/depot-jetons.pg.js';
import { DepotUtilisateursPg } from './infra/depot-utilisateurs.pg.js';
import { PUBLIEUR_OUTBOX, PublieurOutboxNats } from './infra/outbox.nats.js';
import { creerPool, migrer, POOL_PG } from './infra/pg.js';
import { creerEnvoyeurEmail } from './infra/email.js';
import { audiencesGoogle, VerificateurGoogleHttp } from './infra/google.js';
import { creerEnvoyeurSms } from './infra/sms.js';
import { MoiController } from './moi/moi.controller.js';
import { ActiviteUtilisateurNats } from './nats/activite.nats.js';
import { REPONDEUR_NATS, RepondeurNats } from './nats/repondeur.nats.js';
import { ServiceRequetesInternes } from './nats/requetes-internes.js';

function requis(nom: string): string {
  const v = process.env[nom];
  if (!v) throw new Error(`Variable d'environnement manquante : ${nom} (voir .env.example)`);
  return v;
}

@Module({
  controllers: [HealthController, AuthController, MoiController, AdminController],
  providers: [
    { provide: APP_FILTER, useClass: FiltreErreurs },
    { provide: HORLOGE, useValue: horlogeSysteme },
    {
      provide: POOL_PG,
      useFactory: async () => {
        const pool = creerPool();
        await migrer(pool);
        return pool;
      },
    },
    { provide: CLIENT_REDIS, useFactory: () => creerClientRedis() },
    {
      provide: CLE_PRIVEE_JWT,
      useFactory: () => clePrivee(pemDepuisEnv(requis('JWT_CLE_PRIVEE'))!),
    },
    { provide: SECRET_CODES, useFactory: () => requis('CODES_SMS_SECRET') },
    { provide: COUT_BCRYPT, useValue: Number(process.env.BCRYPT_COUT ?? 12) },
    { provide: DEPOT_UTILISATEURS, useClass: DepotUtilisateursPg },
    { provide: DEPOT_JETONS, useClass: DepotJetonsPg },
    { provide: STOCKAGE_CODES, useClass: StockageCodesRedis },
    { provide: ENVOYEUR_SMS, useFactory: () => creerEnvoyeurSms() },
    { provide: ENVOYEUR_EMAIL, useFactory: () => creerEnvoyeurEmail() },
    {
      provide: VERIFICATEUR_GOOGLE,
      useFactory: () => new VerificateurGoogleHttp(audiencesGoogle()),
    },
    { provide: PUBLIEUR_OUTBOX, useClass: PublieurOutboxNats },
    { provide: REPONDEUR_NATS, useClass: RepondeurNats },
    { provide: ACTIVITE_UTILISATEUR, useClass: ActiviteUtilisateurNats },
    ServiceRequetesInternes,
    CodesSmsService,
    CodesEmailService,
    JetonsService,
    ComptesService,
  ],
})
export class AppModule implements OnApplicationShutdown {
  constructor(
    @Inject(POOL_PG) private readonly pool: pg.Pool,
    @Inject(CLIENT_REDIS) private readonly redis: Redis,
  ) {}

  async onApplicationShutdown() {
    this.redis.disconnect();
    await this.pool.end();
  }
}
