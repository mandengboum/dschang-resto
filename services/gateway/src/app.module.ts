import { Module } from '@nestjs/common';
import { HealthController } from './health/health.controller.js';

// Passerelle vide : les routes vers les services (comptes, restaurants, commandes,
// réservations, paiements) seront ajoutées selon les contrats d'API du lead.
@Module({ controllers: [HealthController] })
export class AppModule {}
