import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import { ReservationsService } from './reservations.service.js';

/** Clôt régulièrement les demandes non payées à temps ou restées sans réponse du restaurant. */
@Injectable()
export class PlanificateurClotures implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Clôtures');
  private minuterie?: NodeJS.Timeout;

  constructor(private readonly reservations: ReservationsService) {}

  onApplicationBootstrap() {
    const intervalle = Number(process.env.CLOTURES_INTERVALLE_MS ?? 60_000);
    if (intervalle <= 0) return;
    this.minuterie = setInterval(() => void this.clore(), intervalle);
    this.minuterie.unref();
  }

  onApplicationShutdown() {
    clearInterval(this.minuterie);
  }

  private async clore() {
    try {
      const n = await this.reservations.cloreSansSuite();
      if (n) this.logger.log(`${n} demande(s) close(s)`);
    } catch (e) {
      this.logger.warn((e as Error).message);
    }
  }
}
