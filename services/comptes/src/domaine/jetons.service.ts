import { Inject, Injectable } from '@nestjs/common';
import { createHash, randomBytes, randomUUID, type KeyObject } from 'node:crypto';
import { ErreurMetier } from '../commun/erreurs.js';
import { HORLOGE, type Horloge } from '../commun/horloge.js';
import { DUREES, JWT } from '../config.js';
import { signerJwt } from './jwt.js';
import {
  DEPOT_JETONS,
  DEPOT_UTILISATEURS,
  type DepotJetons,
  type DepotUtilisateurs,
  type Utilisateur,
} from './modele.js';

export const CLE_PRIVEE_JWT = Symbol('CLE_PRIVEE_JWT');

export interface Session {
  jetonAcces: string;
  jetonRafraichissement: string;
  expireDans: number;
  utilisateur: Utilisateur;
}

function hacher(jeton: string): string {
  return createHash('sha256').update(jeton).digest('hex');
}

/**
 * Jeton d'accès JWT de 15 min (`sub`, `roles`) et jeton de rafraîchissement opaque de 30 jours,
 * à usage unique, stocké haché. Chaque connexion ouvre une « famille » : réutiliser un jeton
 * déjà consommé révoque toute la famille (vol probable).
 */
@Injectable()
export class JetonsService {
  constructor(
    @Inject(DEPOT_JETONS) private readonly jetons: DepotJetons,
    @Inject(DEPOT_UTILISATEURS) private readonly utilisateurs: DepotUtilisateurs,
    @Inject(CLE_PRIVEE_JWT) private readonly cle: KeyObject,
    @Inject(HORLOGE) private readonly horloge: Horloge,
  ) {}

  async ouvrir(utilisateur: Utilisateur, familleId: string = randomUUID()): Promise<Session> {
    const maintenant = this.horloge.maintenant();
    const iat = Math.floor(maintenant.getTime() / 1000);
    const jetonAcces = signerJwt(
      {
        sub: utilisateur.id,
        roles: utilisateur.roles,
        iss: JWT.EMETTEUR,
        aud: JWT.AUDIENCE,
        iat,
        exp: iat + DUREES.ACCES_S,
      },
      this.cle,
    );
    const jetonRafraichissement = randomBytes(32).toString('base64url');
    await this.jetons.enregistrer({
      id: randomUUID(),
      utilisateurId: utilisateur.id,
      familleId,
      hash: hacher(jetonRafraichissement),
      expireLe: new Date(maintenant.getTime() + DUREES.RAFRAICHISSEMENT_S * 1000),
    });
    return { jetonAcces, jetonRafraichissement, expireDans: DUREES.ACCES_S, utilisateur };
  }

  async rafraichir(jeton: string): Promise<Session> {
    const maintenant = this.horloge.maintenant();
    const j = await this.jetons.parHash(hacher(jeton));
    if (!j || j.revoqueLe || j.expireLe <= maintenant) throw new ErreurMetier('JETON_INVALIDE');
    if (j.utiliseLe || !(await this.jetons.consommer(j.id, maintenant))) {
      await this.jetons.revoquerFamille(j.familleId, maintenant);
      throw new ErreurMetier('JETON_INVALIDE');
    }
    // Relire l'utilisateur : ses rôles ont pu changer depuis la connexion.
    const utilisateur = await this.utilisateurs.parId(j.utilisateurId);
    if (!utilisateur) throw new ErreurMetier('JETON_INVALIDE');
    if ((await this.utilisateurs.statut(utilisateur.id)) === 'suspendu') {
      await this.jetons.revoquerFamille(j.familleId, maintenant);
      throw new ErreurMetier('COMPTE_SUSPENDU');
    }
    return this.ouvrir(utilisateur, j.familleId);
  }

  /** Ferme la session : révoque toute la famille. Sans effet sur un jeton inconnu. */
  async revoquer(jeton: string): Promise<void> {
    const j = await this.jetons.parHash(hacher(jeton));
    if (j) await this.jetons.revoquerFamille(j.familleId, this.horloge.maintenant());
  }
}
