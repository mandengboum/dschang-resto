import { Inject, Injectable, Logger } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import bcrypt from 'bcryptjs';
import {
  VERSION_CONDITIONS,
  type Evenement,
  type Langue,
  type Role,
  type StatutCompte,
} from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import { LIMITES } from '../config.js';
import { HORLOGE, type Horloge } from '../commun/horloge.js';
import { CodesEmailService } from './codes-email.service.js';
import { CodesSmsService } from './codes-sms.service.js';
import { JetonsService, type Session } from './jetons.service.js';
import {
  ACTIVITE_UTILISATEUR,
  DEPOT_JETONS,
  DEPOT_UTILISATEURS,
  VERIFICATEUR_GOOGLE,
  type AccordConditions,
  type ActiviteUtilisateur,
  type ChampsAdmin,
  type ChampsProfil,
  type DepotJetons,
  type DepotUtilisateurs,
  type FiltresComptes,
  type Utilisateur,
  type UtilisateurAdmin,
  type UtilisateurAvecSecret,
  type VerificateurGoogle,
} from './modele.js';

export const COUT_BCRYPT = Symbol('COUT_BCRYPT');

export interface Contexte {
  langue: Langue;
  correlationId?: string;
}

@Injectable()
export class ComptesService {
  private readonly logger = new Logger('Comptes');
  /** Hash factice : une connexion sur un e-mail inconnu coûte autant qu'une vraie (pas d'énumération). */
  private readonly hashFactice: string;

  constructor(
    @Inject(DEPOT_UTILISATEURS) private readonly utilisateurs: DepotUtilisateurs,
    private readonly codes: CodesSmsService,
    private readonly jetons: JetonsService,
    @Inject(HORLOGE) private readonly horloge: Horloge,
    @Inject(COUT_BCRYPT) private readonly coutBcrypt: number,
    @Inject(DEPOT_JETONS) private readonly depotJetons: DepotJetons,
    private readonly codesEmail: CodesEmailService,
    @Inject(VERIFICATEUR_GOOGLE) private readonly google: VerificateurGoogle,
    @Inject(ACTIVITE_UTILISATEUR) private readonly activite: ActiviteUtilisateur,
  ) {
    this.hashFactice = bcrypt.hashSync('mot-de-passe-factice', coutBcrypt);
  }

  demanderCode(telephone: string, ctx: Contexte): Promise<void> {
    return this.codes.demander(telephone, ctx.langue);
  }

  /** Vérifie le code SMS ; crée le compte au premier passage (nom requis, rôle facultatif). */
  async verifierCode(
    entree: {
      telephone: string;
      code: string;
      nom?: string;
      role: 'client' | 'restaurateur';
      conditionsVersion?: string;
    },
    ctx: Contexte,
  ): Promise<Session> {
    await this.codes.verifier(entree.telephone, entree.code);
    let utilisateur = await this.utilisateurs.parTelephone(entree.telephone);
    if (!utilisateur) {
      // Le code reste valable : l'app redemande le nom puis renvoie le même code.
      if (!entree.nom) throw new ErreurMetier('NOM_REQUIS');
      utilisateur = await this.creer(
        {
          nom: entree.nom,
          telephone: entree.telephone,
          roles: [entree.role],
          conditions: this.accord(entree.conditionsVersion),
        },
        ctx,
      );
    }
    await this.refuserSiSuspendu(utilisateur.id);
    await this.codes.consommer(entree.telephone);
    return this.jetons.ouvrir(utilisateur);
  }

  /**
   * Envoie un code à 6 chiffres par e-mail. Un compte administrateur ne reçoit rien (connexion par
   * mot de passe seulement) ; la réponse reste la même pour ne pas révéler qu'il existe.
   */
  async demanderCodeEmail(email: string, ctx: Contexte): Promise<void> {
    const u = await this.utilisateurs.parEmail(email);
    if (u?.roles.includes('admin')) return;
    await this.codesEmail.demander(email, ctx.langue);
  }

  /**
   * Vérifie le code reçu par e-mail ; crée le compte au premier passage (nom requis, rôle et
   * téléphone facultatifs). Ensuite, c'est une connexion.
   */
  async verifierCodeEmail(
    entree: {
      email: string;
      code: string;
      nom?: string;
      telephone?: string;
      role: 'client' | 'restaurateur';
      conditionsVersion?: string;
    },
    ctx: Contexte,
  ): Promise<Session> {
    await this.codesEmail.verifier(entree.email, entree.code);
    const existant = await this.utilisateurs.parEmail(entree.email);
    if (existant) this.refuserSiAdmin(existant);
    let utilisateur: Utilisateur | null = existant ? sansSecret(existant) : null;
    if (!utilisateur) {
      if (!entree.nom) throw new ErreurMetier('NOM_REQUIS');
      utilisateur = await this.creer(
        {
          nom: entree.nom,
          email: entree.email,
          telephone: entree.telephone,
          roles: [entree.role],
          conditions: this.accord(entree.conditionsVersion),
        },
        ctx,
      );
    }
    await this.refuserSiSuspendu(utilisateur.id);
    await this.codesEmail.consommer(entree.email);
    return this.jetons.ouvrir(utilisateur);
  }

  /**
   * « Continuer avec Google » : vérifie le jeton d'identité, retrouve le compte par identifiant
   * Google puis par e-mail (vérifié par Google, le compte est alors lié), sinon le crée.
   */
  async connecterGoogle(
    entree: { idToken: string; role: 'client' | 'restaurateur'; conditionsVersion?: string },
    ctx: Contexte,
  ): Promise<Session> {
    const g = await this.google.verifier(entree.idToken);
    let utilisateur = await this.utilisateurs.parGoogle(g.sub);
    if (!utilisateur) {
      const parEmail = await this.utilisateurs.parEmail(g.email);
      if (parEmail) {
        this.refuserSiAdmin(parEmail);
        await this.utilisateurs.lierGoogle(parEmail.id, g.sub);
        utilisateur = sansSecret(parEmail);
      }
    }
    if (utilisateur?.roles.includes('admin')) throw new ErreurMetier('MOT_DE_PASSE_REQUIS');
    if (!utilisateur) {
      utilisateur = await this.creer(
        {
          nom: g.nom ?? g.email.split('@')[0]!,
          email: g.email,
          roles: [entree.role],
          googleSub: g.sub,
          conditions: this.accord(entree.conditionsVersion),
          ...(g.photoUrl && { photoUrl: g.photoUrl }),
        },
        ctx,
      );
    }
    await this.refuserSiSuspendu(utilisateur.id);
    return this.jetons.ouvrir(utilisateur);
  }

  /** Les administrateurs se connectent par mot de passe seulement (adresse e-mail parfois partagée). */
  private refuserSiAdmin(u: Utilisateur) {
    if (u.roles.includes('admin')) throw new ErreurMetier('MOT_DE_PASSE_REQUIS');
  }

  async inscrire(
    entree: {
      email: string;
      motDePasse: string;
      nom: string;
      telephone?: string;
      role: 'client' | 'restaurateur';
      conditionsVersion?: string;
    },
    ctx: Contexte,
  ): Promise<Session> {
    const conditions = this.accord(entree.conditionsVersion);
    const hashMotDePasse = await bcrypt.hash(entree.motDePasse, this.coutBcrypt);
    const utilisateur = await this.creer(
      {
        nom: entree.nom,
        email: entree.email,
        telephone: entree.telephone,
        roles: [entree.role],
        hashMotDePasse,
        conditions,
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

  /**
   * POST /moi/mot-de-passe. Ferme toutes les sessions du compte, puis en ouvre une pour cet appareil.
   * Un compte sans mot de passe (code ou Google) ne peut pas s'en donner un ici.
   */
  async changerMotDePasse(id: string, actuel: string, nouveau: string): Promise<Session> {
    const { email, roles } = await this.lireProfil(id);
    if (roles.includes('admin') && nouveau.length < LIMITES.LONGUEUR_MOT_DE_PASSE_ADMIN)
      throw new ErreurMetier('VALIDATION', { champ: 'nouveau' });
    const u = email ? await this.utilisateurs.parEmail(email) : null;
    const ok = await bcrypt.compare(actuel, u?.hashMotDePasse ?? this.hashFactice);
    if (!u?.hashMotDePasse || !ok) throw new ErreurMetier('MOT_DE_PASSE_INCORRECT');
    await this.refuserSiSuspendu(id);
    await this.utilisateurs.definirMotDePasse(id, await bcrypt.hash(nouveau, this.coutBcrypt));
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

  async modifierProfil(utilisateurId: string, champs: ChampsProfil): Promise<Utilisateur> {
    const u = await this.utilisateurs.modifier(utilisateurId, champs);
    if (!u) throw new ErreurMetier('JETON_INVALIDE');
    return u;
  }

  /** Accord valable seulement pour la version en vigueur ; sinon l'app doit la montrer de nouveau. */
  private accord(version: string | undefined): AccordConditions {
    if (version !== VERSION_CONDITIONS)
      throw new ErreurMetier('CONDITIONS_REQUISES', { version: VERSION_CONDITIONS });
    return { version, le: this.horloge.maintenant() };
  }

  /** POST /moi/conditions. */
  async accepterConditions(utilisateurId: string, version?: string): Promise<Utilisateur> {
    const u = await this.utilisateurs.accepterConditions(utilisateurId, this.accord(version));
    if (!u) throw new ErreurMetier('JETON_INVALIDE');
    return u;
  }

  /**
   * DELETE /moi : efface le compte. Refusé tant qu'une commande ou une livraison est en cours, et
   * pour un administrateur (son rôle se retire d'abord par un autre administrateur). Le jeton
   * d'accès déjà émis reste valable 15 min au plus, sans pouvoir être renouvelé.
   */
  async supprimerMonCompte(utilisateurId: string, correlationId?: string): Promise<void> {
    const u = await this.utilisateurs.parId(utilisateurId);
    if (!u) throw new ErreurMetier('JETON_INVALIDE');
    if (u.roles.includes('admin'))
      throw new ErreurMetier('SUPPRESSION_IMPOSSIBLE', { raison: 'administrateur' });
    await this.effacer(utilisateurId, correlationId);
  }

  private async effacer(utilisateurId: string, correlationId?: string): Promise<void> {
    const restaurantIds = await this.activite.restaurantsDe(utilisateurId);
    const enCours = await this.activite.commandesEnCours(utilisateurId, restaurantIds);
    if (enCours > 0)
      throw new ErreurMetier('SUPPRESSION_IMPOSSIBLE', { raison: 'commandes_en_cours', enCours });
    await this.utilisateurs.supprimer(utilisateurId, {
      id: randomUUID(),
      sujet: 'comptes.utilisateur.supprime',
      version: 1,
      produitLe: this.horloge.maintenant().toISOString(),
      ...(correlationId && { correlationId }),
      donnees: { utilisateurId, restaurantIds },
    });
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
            roles: [entree.role],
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
   * POST /admin/utilisateurs : la personne se connecte ensuite avec un code reçu par SMS ou par
   * e-mail, et accepte elle-même les conditions. Un compte administrateur n'a pas de code : il lui
   * faut un e-mail et un mot de passe.
   */
  async creerAdmin(
    admin: { roles: Role[] },
    entree: {
      nom: string;
      telephone?: string;
      email?: string;
      roles: Role[];
      motDePasse?: string;
    },
    ctx: Contexte,
  ): Promise<UtilisateurAdmin> {
    if (!admin.roles.includes('admin')) throw new ErreurMetier('ROLE_REQUIS', { roles: ['admin'] });
    if (!entree.telephone && !entree.email)
      throw new ErreurMetier('VALIDATION', { champ: 'telephone' });
    if (entree.roles.includes('admin')) {
      if (!entree.email) throw new ErreurMetier('VALIDATION', { champ: 'email' });
      if (!entree.motDePasse) throw new ErreurMetier('VALIDATION', { champ: 'motDePasse' });
    }
    const { motDePasse, ...compte } = entree;
    const u = await this.creer(
      {
        ...compte,
        ...(motDePasse && { hashMotDePasse: await bcrypt.hash(motDePasse, this.coutBcrypt) }),
      },
      ctx,
    );
    return { ...u, statut: 'actif', creeLe: this.horloge.maintenant().toISOString() };
  }

  /**
   * PATCH /admin/utilisateurs/{id}. Le téléphone et l'e-mail servent à se connecter : s'ils changent,
   * les sessions ouvertes sont fermées (15 min au plus). Un administrateur garde toujours un e-mail.
   */
  async modifierAdmin(
    admin: { utilisateurId: string; roles: Role[] },
    cible: string,
    champs: ChampsAdmin,
  ): Promise<UtilisateurAdmin> {
    if (!admin.roles.includes('admin')) throw new ErreurMetier('ROLE_REQUIS', { roles: ['admin'] });
    const avant = await this.utilisateurs.parId(cible);
    if (!avant) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    if (champs.email === null && avant.roles.includes('admin'))
      throw new ErreurMetier('VALIDATION', { champ: 'email' });
    const u = await this.utilisateurs.modifierAdmin(cible, champs);
    if (!u) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    const contactChange = u.email !== avant.email || u.telephone !== avant.telephone;
    if (contactChange && cible !== admin.utilisateurId)
      await this.depotJetons.revoquerUtilisateur(cible, this.horloge.maintenant());
    return u;
  }

  /**
   * DELETE /admin/utilisateurs/{id} : mêmes effets et mêmes refus que la suppression par la personne
   * elle-même. Un compte administrateur, le sien compris, perd d'abord son rôle.
   */
  async supprimerAdmin(
    admin: { utilisateurId: string; roles: Role[] },
    cible: string,
    correlationId?: string,
  ): Promise<void> {
    if (!admin.roles.includes('admin')) throw new ErreurMetier('ROLE_REQUIS', { roles: ['admin'] });
    const u = await this.utilisateurs.parId(cible);
    if (!u) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    if (u.roles.includes('admin') || cible === admin.utilisateurId)
      throw new ErreurMetier('SUPPRESSION_IMPOSSIBLE', { raison: 'administrateur' });
    await this.effacer(cible, correlationId);
    this.logger.log(`Compte ${cible} supprimé par l'administrateur ${admin.utilisateurId}`);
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
   * Le rôle client reste toujours.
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
    const u = await this.utilisateurs.definirRoles(cible, avecClient(roles), (r) => ({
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
      googleSub?: string;
      photoUrl?: string;
      /** Absent pour un compte créé par un tiers (livreur ajouté par un restaurant) : demandé à la connexion. */
      conditions?: AccordConditions;
    },
    ctx: Contexte,
  ): Promise<Utilisateur> {
    const utilisateur: Utilisateur = {
      id: donnees.id ?? randomUUID(),
      nom: donnees.nom,
      roles: avecClient(donnees.roles),
      langue: ctx.langue,
      ...(donnees.telephone && { telephone: donnees.telephone }),
      ...(donnees.email && { email: donnees.email }),
      ...(donnees.photoUrl && { photoUrl: donnees.photoUrl }),
      ...(donnees.conditions && { conditionsVersion: donnees.conditions.version }),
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
      },
    };
    await this.utilisateurs.creer(
      {
        ...utilisateur,
        hashMotDePasse: donnees.hashMotDePasse,
        ...(donnees.googleSub && { googleSub: donnees.googleSub }),
        ...(donnees.conditions && { conditions: donnees.conditions }),
      },
      evenement,
    );
    return utilisateur;
  }
}

function sansSecret(u: UtilisateurAvecSecret): Utilisateur {
  const { hashMotDePasse: _, ...reste } = u;
  return reste;
}

/**
 * Tout compte est d'abord client : restaurateur, livreur et admin commandent et réservent avec le
 * même compte (Commandes, Réservations, Paiements et Avis exigent le rôle client).
 */
function avecClient(roles: Role[]): Role[] {
  return roles.includes('client') ? roles : ['client', ...roles];
}
