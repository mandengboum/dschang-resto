import { Inject, Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import bcrypt from 'bcryptjs';
import type { Evenement, Langue, Role, StatutCompte } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import { HORLOGE, type Horloge } from '../commun/horloge.js';
import { CodesSmsService } from './codes-sms.service.js';
import { JetonsService, type Session } from './jetons.service.js';
import {
  DEPOT_JETONS,
  DEPOT_UTILISATEURS,
  type DepotJetons,
  type DepotUtilisateurs,
  type FiltresComptes,
  type Utilisateur,
  type UtilisateurAdmin,
} from './modele.js';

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
    @Inject(DEPOT_JETONS) private readonly depotJetons: DepotJetons,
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
    await this.refuserSiSuspendu(utilisateur.id);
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
    // Après la vérification du mot de passe : on ne révèle pas qu'un compte suspendu existe.
    await this.refuserSiSuspendu(u.id);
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

  /**
   * Requête interne `comptes.utilisateur.ajouter_role` (Livraisons). Idempotente : un rôle déjà
   * présent renvoie simplement l'utilisateur. Par téléphone, crée le compte s'il n'existe pas ; il se
   * connecte ensuite par SMS. Le nouveau rôle apparaît dans le jeton au rafraîchissement suivant.
   */
  async ajouterRole(entree: {
    role: Role;
    utilisateurId?: string;
    telephone?: string;
    nom?: string;
  }): Promise<{ utilisateurId: string; cree: boolean }> {
    let u = entree.utilisateurId
      ? await this.utilisateurs.parId(entree.utilisateurId)
      : await this.utilisateurs.parTelephone(entree.telephone!);
    if (!u && entree.utilisateurId) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    if (!u) {
      try {
        const cree = await this.creer(
          {
            nom: entree.nom ?? 'Livreur',
            telephone: entree.telephone,
            roles: rolesAvec(entree.role),
          },
          { langue: 'fr' },
        );
        return { utilisateurId: cree.id, cree: true };
      } catch (e) {
        // Deux appels simultanés pour le même numéro : l'autre a créé le compte, on lui ajoute le rôle.
        if (!(e instanceof ErreurMetier && e.code === 'TELEPHONE_DEJA_UTILISE')) throw e;
        u = await this.utilisateurs.parTelephone(entree.telephone!);
        if (!u) throw e;
      }
    }
    if (!u.roles.includes(entree.role)) {
      await this.utilisateurs.ajouterRole(u.id, entree.role, (roles) => ({
        id: randomUUID(),
        sujet: 'comptes.utilisateur.roles_modifies',
        version: 1,
        produitLe: this.horloge.maintenant().toISOString(),
        donnees: { utilisateurId: u.id, roles },
      }));
    }
    return { utilisateurId: u.id, cree: false };
  }

  /** GET /admin/utilisateurs. */
  async listerAdmin(roles: Role[], filtres: FiltresComptes, page: number, taillePage: number) {
    if (!roles.includes('admin')) throw new ErreurMetier('ROLE_REQUIS', { roles: ['admin'] });
    const { elements, total } = await this.utilisateurs.lister(filtres, page, taillePage);
    return { elements, page, taillePage, total };
  }

  /**
   * POST /admin/utilisateurs/{id}/statut : suspendre (motif requis) ou réactiver.
   * La suspension révoque les jetons de rafraîchissement : le compte est déconnecté au plus
   * tard à l'expiration de son jeton d'accès (15 min).
   */
  async changerStatutAdmin(
    admin: { utilisateurId: string; roles: Role[] },
    cible: string,
    statut: StatutCompte,
    motif?: string,
  ): Promise<UtilisateurAdmin> {
    if (!admin.roles.includes('admin')) throw new ErreurMetier('ROLE_REQUIS', { roles: ['admin'] });
    if (statut === 'suspendu' && !motif) throw new ErreurMetier('MOTIF_REQUIS');
    if (statut === 'suspendu' && cible === admin.utilisateurId)
      throw new ErreurMetier('VALIDATION', { champ: 'utilisateurId', raison: 'auto-suspension' });
    const u = await this.utilisateurs.changerStatut(cible, statut, motif);
    if (!u) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    if (statut === 'suspendu')
      await this.depotJetons.revoquerUtilisateur(cible, this.horloge.maintenant());
    return u;
  }

  /**
   * POST /admin/utilisateurs/{id}/roles : remplace les rôles d'un compte. Un admin ne peut pas
   * se retirer son propre rôle admin (la plateforme garderait sinon zéro admin par accident).
   * Le jeton du compte prend les nouveaux rôles à son prochain rafraîchissement (15 min au plus).
   */
  async changerRolesAdmin(
    admin: { utilisateurId: string; roles: Role[] },
    cible: string,
    roles: Role[],
  ): Promise<UtilisateurAdmin> {
    if (!admin.roles.includes('admin')) throw new ErreurMetier('ROLE_REQUIS', { roles: ['admin'] });
    if (roles.length === 0) throw new ErreurMetier('VALIDATION', { champ: 'roles' });
    if (cible === admin.utilisateurId && !roles.includes('admin'))
      throw new ErreurMetier('VALIDATION', { champ: 'roles', raison: 'auto-retrait-admin' });
    const u = await this.utilisateurs.definirRoles(cible, roles, (r) => ({
      id: randomUUID(),
      sujet: 'comptes.utilisateur.roles_modifies',
      version: 1,
      produitLe: this.horloge.maintenant().toISOString(),
      donnees: { utilisateurId: cible, roles: r },
    }));
    if (!u) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    return u;
  }

  /**
   * POST /moi/roles : un compte devient aussi restaurateur (ou client). Le restaurant qu'il
   * inscrit ensuite reste `en_attente` jusqu'à validation admin ; livreur passe par POST /livreurs.
   * Renvoie une session neuve pour que le nouveau rôle soit tout de suite dans le jeton.
   */
  async ajouterMonRole(utilisateurId: string, role: 'client' | 'restaurateur'): Promise<Session> {
    await this.refuserSiSuspendu(utilisateurId);
    await this.ajouterRole({ utilisateurId, role });
    const u = await this.utilisateurs.parId(utilisateurId);
    if (!u) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    return this.jetons.ouvrir(u);
  }

  private async refuserSiSuspendu(id: string) {
    if ((await this.utilisateurs.statut(id)) === 'suspendu')
      throw new ErreurMetier('COMPTE_SUSPENDU');
  }

  /** Requête interne `comptes.utilisateur.contact` (Notifications). */
  async contact(
    utilisateurId: string,
  ): Promise<{ langue: Langue; telephone?: string; nom: string }> {
    const u = await this.utilisateurs.parId(utilisateurId);
    if (!u) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    return { langue: u.langue, nom: u.nom, ...(u.telephone && { telephone: u.telephone }) };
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

/** Un compte créé pour un rôle de service (livreur) est aussi client, comme un restaurateur. */
function rolesAvec(role: Role): Role[] {
  return role === 'client' ? ['client'] : ['client', role];
}

/**
 * `client` par défaut. Un restaurateur est aussi client : Commandes, Réservations et Paiements
 * exigent le rôle client, et il doit pouvoir commander ailleurs avec le même compte.
 * `admin` : seed uniquement.
 */
function rolesInitiaux(role: 'client' | 'restaurateur'): Role[] {
  return role === 'restaurateur' ? ['client', 'restaurateur'] : ['client'];
}
