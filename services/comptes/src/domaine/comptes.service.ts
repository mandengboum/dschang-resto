import { Inject, Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import bcrypt from 'bcryptjs';
import type { Evenement, Langue, Role } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import { HORLOGE, type Horloge } from '../commun/horloge.js';
import { CodesSmsService } from './codes-sms.service.js';
import { JetonsService, type Session } from './jetons.service.js';
import { DEPOT_UTILISATEURS, type DepotUtilisateurs, type Utilisateur } from './modele.js';

export const COUT_BCRYPT = Symbol('COUT_BCRYPT');

export interface Contexte {
  langue: Langue;
  correlationId?: string;
}

@Injectable()
export class ComptesService {
  /** Hash factice : une connexion sur un e-mail inconnu coûte autant qu'une vraie (pas d'énumération). */
  private readonly hashFactice: string;

  constructor(
    @Inject(DEPOT_UTILISATEURS) private readonly utilisateurs: DepotUtilisateurs,
    private readonly codes: CodesSmsService,
    private readonly jetons: JetonsService,
    @Inject(HORLOGE) private readonly horloge: Horloge,
    @Inject(COUT_BCRYPT) private readonly coutBcrypt: number,
  ) {
    this.hashFactice = bcrypt.hashSync('mot-de-passe-factice', coutBcrypt);
  }

  demanderCode(telephone: string, ctx: Contexte): Promise<void> {
    return this.codes.demander(telephone, ctx.langue);
  }

  /** Vérifie le code SMS ; crée le compte au premier passage (nom requis, rôle facultatif). */
  async verifierCode(
    entree: { telephone: string; code: string; nom?: string; role: 'client' | 'restaurateur' },
    ctx: Contexte,
  ): Promise<Session> {
    await this.codes.verifier(entree.telephone, entree.code);
    let utilisateur = await this.utilisateurs.parTelephone(entree.telephone);
    if (!utilisateur) {
      // Le code reste valable : l'app redemande le nom puis renvoie le même code.
      if (!entree.nom) throw new ErreurMetier('NOM_REQUIS');
      utilisateur = await this.creer(
        { nom: entree.nom, telephone: entree.telephone, roles: rolesInitiaux(entree.role) },
        ctx,
      );
    }
    await this.codes.consommer(entree.telephone);
    return this.jetons.ouvrir(utilisateur);
  }

  async inscrire(
    entree: {
      email: string;
      motDePasse: string;
      nom: string;
      telephone?: string;
      role: 'client' | 'restaurateur';
    },
    ctx: Contexte,
  ): Promise<Session> {
    const hashMotDePasse = await bcrypt.hash(entree.motDePasse, this.coutBcrypt);
    const utilisateur = await this.creer(
      {
        nom: entree.nom,
        email: entree.email,
        telephone: entree.telephone,
        roles: rolesInitiaux(entree.role),
        hashMotDePasse,
      },
      ctx,
    );
    return this.jetons.ouvrir(utilisateur);
  }

  async connecter(email: string, motDePasse: string): Promise<Session> {
    const u = await this.utilisateurs.parEmail(email);
    const ok = await bcrypt.compare(motDePasse, u?.hashMotDePasse ?? this.hashFactice);
    if (!u || !u.hashMotDePasse || !ok) throw new ErreurMetier('IDENTIFIANTS_INVALIDES');
    const { hashMotDePasse: _, ...utilisateur } = u;
    return this.jetons.ouvrir(utilisateur);
  }

  rafraichir(jeton: string): Promise<Session> {
    return this.jetons.rafraichir(jeton);
  }

  deconnecter(jeton: string): Promise<void> {
    return this.jetons.revoquer(jeton);
  }

  async lireProfil(utilisateurId: string): Promise<Utilisateur> {
    const u = await this.utilisateurs.parId(utilisateurId);
    if (!u) throw new ErreurMetier('JETON_INVALIDE');
    return u;
  }

  async modifierProfil(
    utilisateurId: string,
    champs: { nom?: string; langue?: Langue },
  ): Promise<Utilisateur> {
    const u = await this.utilisateurs.modifier(utilisateurId, champs);
    if (!u) throw new ErreurMetier('JETON_INVALIDE');
    return u;
  }

  /** Crée un compte et publie `comptes.utilisateur.cree` (via l'outbox). */
  async creer(
    donnees: {
      /** Imposé seulement par le seed de démo ; sinon UUID aléatoire. */
      id?: string;
      nom: string;
      telephone?: string;
      email?: string;
      roles: Role[];
      hashMotDePasse?: string;
    },
    ctx: Contexte,
  ): Promise<Utilisateur> {
    const utilisateur: Utilisateur = {
      id: donnees.id ?? randomUUID(),
      nom: donnees.nom,
      roles: donnees.roles,
      langue: ctx.langue,
      ...(donnees.telephone && { telephone: donnees.telephone }),
      ...(donnees.email && { email: donnees.email }),
    };
    const evenement: Evenement<'comptes.utilisateur.cree'> = {
      id: randomUUID(),
      sujet: 'comptes.utilisateur.cree',
      version: 1,
      produitLe: this.horloge.maintenant().toISOString(),
      ...(ctx.correlationId && { correlationId: ctx.correlationId }),
      donnees: {
        utilisateurId: utilisateur.id,
        roles: utilisateur.roles,
        langue: utilisateur.langue,
        ...(utilisateur.telephone && { telephone: utilisateur.telephone }),
        ...(utilisateur.email && { email: utilisateur.email }),
      },
    };
    await this.utilisateurs.creer(
      { ...utilisateur, hashMotDePasse: donnees.hashMotDePasse },
      evenement,
    );
    return utilisateur;
  }
}

/**
 * `client` par défaut. Un restaurateur est aussi client : Commandes, Réservations et Paiements
 * exigent le rôle client, et il doit pouvoir commander ailleurs avec le même compte.
 * `admin` : seed uniquement.
 */
function rolesInitiaux(role: 'client' | 'restaurateur'): Role[] {
  return role === 'restaurateur' ? ['client', 'restaurateur'] : ['client'];
}
