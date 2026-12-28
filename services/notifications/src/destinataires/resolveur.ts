import { Inject, Injectable, Logger } from '@nestjs/common';
import type { Langue } from '@resto/contracts';
import type { RestaurantConnu } from '../evenements/routage.js';
import { DepotNotifications } from '../notifications/depot.js';
import { ANNUAIRE, type Annuaire } from './annuaire.js';

/** Trouve le restaurateur d'un restaurant et la langue d'un utilisateur, avec les tables locales en secours. */
@Injectable()
export class Resolveur {
  private readonly logger = new Logger('Destinataires');

  constructor(
    private readonly depot: DepotNotifications,
    @Inject(ANNUAIRE) private readonly annuaire: Annuaire,
  ) {}

  /**
   * Cache local d'abord (événements Restaurants, réponses précédentes), puis `restaurants.restaurant.resume`.
   * Lève une erreur si Restaurants ne répond pas : l'événement sera relivré plus tard.
   */
  async restaurant(restaurantId: string): Promise<RestaurantConnu | null> {
    const connu = await this.depot.proprietaire(restaurantId);
    if (connu?.nom) return connu;
    const r = await this.annuaire.restaurant(restaurantId);
    if (!r) return connu;
    await this.depot.retenirProprietaire(
      this.depot.base.acces,
      restaurantId,
      r.proprietaireId,
      r.nom,
    );
    return r;
  }

  /** `comptes.utilisateur.contact`, sinon la dernière langue connue, sinon le français. */
  async langue(utilisateurId: string): Promise<Langue> {
    try {
      const langue = await this.annuaire.langue(utilisateurId);
      if (langue) {
        await this.depot.noterUtilisateur(this.depot.base.acces, utilisateurId, [], langue);
        return langue;
      }
    } catch (e) {
      this.logger.warn(`Langue de ${utilisateurId} : ${(e as Error).message} ; langue de secours`);
    }
    return (await this.depot.langueConnue(utilisateurId)) ?? 'fr';
  }
}
