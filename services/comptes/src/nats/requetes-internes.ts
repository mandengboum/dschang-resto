import { Injectable, Logger } from '@nestjs/common';
import type { ErreurInterne, RequetesInternes } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import * as v from '../commun/validation.js';
import { ComptesService } from '../domaine/comptes.service.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Requêtes internes servies par Comptes (request/reply NATS). */
export const SUJETS_SERVIS = [
  'comptes.utilisateur.ajouter_role',
  'comptes.utilisateur.contact',
] as const;
export type SujetServi = (typeof SUJETS_SERVIS)[number];

function uuid(c: v.Corps, champ: string): string {
  const val = c[champ];
  if (typeof val !== 'string' || !UUID.test(val)) throw new ErreurMetier('VALIDATION', { champ });
  return val.toLowerCase();
}

/**
 * Traduit une requête interne en appel métier. Une erreur répond `{ erreur: { code } }` (ErreurInterne) :
 * code métier du contrat, ou SERVICE_INDISPONIBLE pour une panne imprévue.
 */
@Injectable()
export class ServiceRequetesInternes {
  private readonly logger = new Logger('RequetesInternes');

  constructor(private readonly comptes: ComptesService) {}

  async traiter<S extends SujetServi>(
    sujet: S,
    donnees: unknown,
  ): Promise<RequetesInternes[S]['reponse'] | ErreurInterne> {
    try {
      const c = v.corpsObjet(donnees);
      if (sujet === 'comptes.utilisateur.contact') {
        return await this.comptes.contact(uuid(c, 'utilisateurId'));
      }
      if (c.role !== 'livreur') throw new ErreurMetier('VALIDATION', { champ: 'role' });
      const parId = c.utilisateurId !== undefined;
      const parTel = c.telephone !== undefined;
      if (parId === parTel)
        throw new ErreurMetier('VALIDATION', { champ: 'utilisateurId|telephone' });
      return await this.comptes.ajouterRole({
        role: 'livreur',
        ...(parId ? { utilisateurId: uuid(c, 'utilisateurId') } : { telephone: v.telephone(c) }),
        nom: v.texteFacultatif(c, 'nom', 100),
      });
    } catch (e) {
      if (e instanceof ErreurMetier) return { erreur: { code: e.code } };
      this.logger.error(`${sujet} : ${(e as Error).stack ?? e}`);
      return { erreur: { code: 'SERVICE_INDISPONIBLE' } };
    }
  }
}
