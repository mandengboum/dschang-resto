import { Injectable } from '@nestjs/common';
import { marquerTraite } from '@resto/base-mongo';
import type { Evenement } from '@resto/contracts';
import { DepotCommandes } from '../commandes/depot.js';

export const SUJETS_COMPTE = ['comptes.utilisateur.supprime'] as const;

/** Un client a supprimé son compte : ses commandes sont anonymisées. */
@Injectable()
export class TraitementSuppressions {
  constructor(private readonly depot: DepotCommandes) {}

  async traiter(e: Evenement<'comptes.utilisateur.supprime'>): Promise<'applique' | 'doublon'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      await this.depot.anonymiserClient(c, e.donnees.utilisateurId);
      return 'applique';
    });
  }
}
