import { Inject, Injectable } from '@nestjs/common';
import { ErreurMetier } from '../http/erreurs.js';
import { estAdmin, exigerRole, type Identite } from '../http/identite.js';
import { SOURCES, type Sources } from '../externe/sources.js';

/** Contrôles de rôle et de propriété communs (règle 3 : propriété vérifiée par Restaurants). */
@Injectable()
export class Droits {
  constructor(@Inject(SOURCES) private readonly sources: Sources) {}

  /** Restaurateur propriétaire du restaurant, ou admin. */
  async estGestionnaire(identite: Identite, restaurantId: string): Promise<boolean> {
    if (estAdmin(identite)) return true;
    if (!identite.roles.includes('restaurateur')) return false;
    return this.sources.estProprietaire(restaurantId, identite.utilisateurId);
  }

  /** 403 `ROLE_REQUIS` sans rôle restaurateur/admin, 403 `NON_PROPRIETAIRE` pour le restaurant d'un autre. */
  async exigerGestionnaire(identite: Identite, restaurantId: string): Promise<void> {
    exigerRole(identite, 'restaurateur', 'admin');
    if (!(await this.estGestionnaire(identite, restaurantId))) {
      throw new ErreurMetier('NON_PROPRIETAIRE');
    }
  }
}
