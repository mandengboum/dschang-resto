import { Logger, Module } from '@nestjs/common';
import { APP_FILTER } from '@nestjs/core';
import { AnnoncesController } from './annonces/annonces.controller.js';
import { Base } from './db/base.js';
import { ANNUAIRE } from './destinataires/annuaire.js';
import { AnnuaireNats } from './destinataires/annuaire-nats.js';
import { Resolveur } from './destinataires/resolveur.js';
import { RelaisOutbox } from './evenements/outbox.js';
import { PUBLICATEUR } from './evenements/publicateur.js';
import { PublicateurJetStream } from './evenements/publicateur-jetstream.js';
import { TraitementEvenements } from './evenements/traitement.js';
import { HealthController } from './health/health.controller.js';
import { FiltreErreurs } from './http/filtre-erreurs.js';
import { ConnexionNats } from './nats/connexion.js';
import { ConsommateursNats } from './nats/consommateurs.js';
import { DepotNotifications } from './notifications/depot.js';
import { NotificationsController } from './notifications/notifications.controller.js';
import { Diffuseur } from './push/diffuseur.js';
import { ENVOYEUR_PUSH, type EnvoyeurPush } from './push/envoyeur.js';
import { EnvoyeurConsole } from './push/envoyeur-console.js';
import { EnvoyeurFcm, lireCompteService } from './push/envoyeur-fcm.js';
import { PlanificateurRappels } from './rappels/planificateur.js';

/** FCM si `FCM_COMPTE_SERVICE` est fourni, sinon journal (développement, CI). */
function creerEnvoyeur(): EnvoyeurPush {
  const compte = lireCompteService();
  if (compte) return new EnvoyeurFcm(compte);
  new Logger('Push').log('FCM_COMPTE_SERVICE absent : pushs écrits dans le journal');
  return new EnvoyeurConsole();
}

@Module({
  controllers: [HealthController, NotificationsController, AnnoncesController],
  providers: [
    { provide: Base, useFactory: () => new Base() },
    ConnexionNats,
    { provide: ANNUAIRE, useClass: AnnuaireNats },
    { provide: PUBLICATEUR, useClass: PublicateurJetStream },
    { provide: ENVOYEUR_PUSH, useFactory: creerEnvoyeur },
    { provide: APP_FILTER, useClass: FiltreErreurs },
    DepotNotifications,
    Resolveur,
    Diffuseur,
    TraitementEvenements,
    PlanificateurRappels,
    RelaisOutbox,
    ConsommateursNats,
  ],
})
export class AppModule {}
