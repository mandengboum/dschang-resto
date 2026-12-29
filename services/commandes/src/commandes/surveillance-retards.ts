import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import { RETARDS_PREVENUS_MAX, nouvelleArrivee } from '../domaine/estimation.js';
import { DepotCommandes } from './depot.js';
import { annoncerEstimation } from './transitions.js';

/**
 * Chaque minute (`RETARDS_INTERVALLE_MS`, 0 désactive), annonce une nouvelle heure aux clients dont
 * l'heure prévue est passée. Plusieurs instances peuvent tourner : la commande est relue sous verrou.
 */
@Injectable()
export class SurveillanceRetards implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Retards');
  private minuterie?: NodeJS.Timeout;
  private enCours = false;

  constructor(private readonly depot: DepotCommandes) {}

  onApplicationBootstrap() {
    const intervalle = Number(process.env.RETARDS_INTERVALLE_MS ?? 60_000);
    if (intervalle > 0) {
      this.minuterie = setInterval(
        () => void this.prevenir().catch((e: Error) => this.logger.warn(e.message)),
        intervalle,
      );
      this.minuterie.unref();
    }
  }

  onApplicationShutdown() {
    clearInterval(this.minuterie);
  }

  /** Renvoie le nombre de commandes dont le client est prévenu. */
  async prevenir(maintenant = new Date()): Promise<number> {
    if (this.enCours) return 0;
    this.enCours = true;
    try {
      let prevenus = 0;
      for (const id of await this.depot.commandesEnRetard(maintenant, RETARDS_PREVENUS_MAX)) {
        try {
          if (await this.prevenirUne(id, maintenant)) prevenus++;
        } catch (e) {
          this.logger.warn(`Commande ${id} reportée : ${(e as Error).message}`);
        }
      }
      return prevenus;
    } finally {
      this.enCours = false;
    }
  }

  private prevenirUne(id: string, maintenant: Date): Promise<boolean> {
    return this.depot.base.transaction(async (c) => {
      const cmd = await this.depot.lire(id, c, true);
      // Elle a pu avancer, ou être prise par une autre instance, depuis la liste.
      if (!cmd || !this.depot.estEnRetard(cmd, maintenant, RETARDS_PREVENUS_MAX)) return false;
      const champs = {
        arriveeVers: nouvelleArrivee(cmd.temps, cmd.mode, cmd.statut, maintenant),
        retardsPrevenus: (cmd.temps.retardsPrevenus ?? 0) + 1,
      };
      await this.depot.majTemps(c, id, champs);
      await annoncerEstimation(c, { ...cmd, temps: { ...cmd.temps, ...champs } }, 'retard');
      return true;
    });
  }
}
