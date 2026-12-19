import { Inject, Injectable, Logger } from '@nestjs/common';
import { DepotNotifications, type NotificationEnregistree } from '../notifications/depot.js';
import { ENVOYEUR_PUSH, type EnvoyeurPush } from './envoyeur.js';

/** Pousse des notifications déjà enregistrées vers tous les appareils de leurs destinataires. */
@Injectable()
export class Diffuseur {
  private readonly logger = new Logger('Diffusion');

  constructor(
    private readonly depot: DepotNotifications,
    @Inject(ENVOYEUR_PUSH) private readonly envoyeur: EnvoyeurPush,
  ) {}

  /** Ne lève jamais : un push raté laisse la notification dans la boîte. */
  async pousser(notifications: NotificationEnregistree[]): Promise<void> {
    try {
      const parUtilisateur = new Map<string, NotificationEnregistree[]>();
      for (const n of notifications) {
        parUtilisateur.set(n.utilisateurId, [...(parUtilisateur.get(n.utilisateurId) ?? []), n]);
      }
      const appareils = await this.depot.appareilsDe([...parUtilisateur.keys()]);
      for (const { jeton, utilisateurId } of appareils) {
        for (const n of parUtilisateur.get(utilisateurId) ?? []) {
          const resultat = await this.envoyeur.envoyer(jeton, {
            titre: n.titre,
            texte: n.texte,
            donnees: { notificationId: n.id, type: n.type, ...(n.lien ? { lien: n.lien } : {}) },
          });
          if (resultat === 'jeton_invalide') {
            await this.depot.supprimerJeton(jeton);
            this.logger.log(`Jeton refusé par Firebase, supprimé (${jeton.slice(0, 12)}…)`);
            break;
          }
        }
      }
    } catch (e) {
      this.logger.warn(`Diffusion interrompue : ${(e as Error).message}`);
    }
  }
}
