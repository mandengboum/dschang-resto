import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import { Resolveur } from '../destinataires/resolveur.js';
import { DepotNotifications, type NotificationEnregistree } from '../notifications/depot.js';
import { Diffuseur } from '../push/diffuseur.js';
import { composer } from '../textes/textes.js';

/**
 * Relit la table `rappels` chaque minute (`RAPPELS_INTERVALLE_MS`) et envoie ceux qui sont dus.
 * Un rappel dont le créneau a déjà commencé est clos sans envoi. Plusieurs instances peuvent tourner :
 * chaque rappel est verrouillé (`SKIP LOCKED`) et n'est envoyé qu'une fois.
 */
@Injectable()
export class PlanificateurRappels implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Rappels');
  private minuterie?: NodeJS.Timeout;
  private enCours = false;

  constructor(
    private readonly depot: DepotNotifications,
    private readonly resolveur: Resolveur,
    private readonly diffuseur: Diffuseur,
  ) {}

  onApplicationBootstrap() {
    const intervalle = Number(process.env.RAPPELS_INTERVALLE_MS ?? 60_000);
    if (intervalle > 0) {
      this.minuterie = setInterval(
        () => void this.envoyerDus().catch((e: Error) => this.logger.warn(e.message)),
        intervalle,
      );
      this.minuterie.unref();
    }
  }

  onApplicationShutdown() {
    clearInterval(this.minuterie);
  }

  /** Envoie les rappels dus à `maintenant` ; renvoie le nombre de notifications créées. */
  async envoyerDus(maintenant = new Date()): Promise<number> {
    if (this.enCours) return 0;
    this.enCours = true;
    let envoyes = 0;
    try {
      for (const reservationId of await this.depot.rappelsDus(maintenant)) {
        try {
          if (await this.envoyer(reservationId, maintenant)) envoyes++;
        } catch (e) {
          this.logger.warn(`Rappel ${reservationId} reporté : ${(e as Error).message}`);
        }
      }
      return envoyes;
    } finally {
      this.enCours = false;
    }
  }

  private async envoyer(reservationId: string, maintenant: Date): Promise<boolean> {
    const resa = await this.depot.reservation(reservationId);
    if (!resa) return false;
    const restaurant = (await this.resolveur.restaurant(resa.restaurantId).catch(() => null))?.nom;
    const langue = await this.resolveur.langue(resa.clientId);
    const { titre, texte } = composer(
      {
        type: 'reservation_rappel',
        heure: resa.heure.slice(0, 5),
        personnes: resa.personnes,
        ...(restaurant ? { restaurant } : {}),
      },
      langue,
    );
    const creee = await this.depot.base.transaction(async (c) => {
      const rappel = await this.depot.verrouillerRappel(c, reservationId);
      if (!rappel) return null;
      await this.depot.marquerRappelEnvoye(c, reservationId);
      if (rappel.creneauLe <= maintenant) return null;
      return this.depot.inserer(c, {
        utilisateurId: resa.clientId,
        type: 'reservation_rappel',
        titre,
        texte,
        lien: `/reservations/${reservationId}`,
        origine: `rappel:${reservationId}`,
      });
    });
    if (!creee) return false;
    await this.diffuseur.pousser([creee as NotificationEnregistree]);
    return true;
  }
}
