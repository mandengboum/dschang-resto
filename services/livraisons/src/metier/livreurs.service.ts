import { Inject, Injectable, Logger } from '@nestjs/common';
import { ajouterEvenement } from '@resto/base-mongo';
import type { StatutCollaboration, StatutLivreur } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { DepotLitiges } from '../depot-litiges.js';
import { Depot, type Collaboration, type DossierLivreur, type Livreur } from '../depot.js';
import { collaborationPermise, decisionLivreurPermise } from '../domaine/statuts.js';
import { bornesPeriodeLocale } from '../domaine/temps.js';
import { SOURCES, type Sources } from '../externe/sources.js';
import { ErreurMetier } from '../http/erreurs.js';
import { exigerRole, type Identite } from '../http/identite.js';
import { Droits } from './droits.js';
import { PonctualiteService } from './ponctualite.service.js';
import { remettreAAttribuer } from './courses.service.js';

export interface InscriptionIndependant {
  nom: string;
  telephone: string;
  /** Facultative : l'admin peut la demander avant de valider. */
  pieceIdentiteUrl?: string;
  moyen?: string;
  photoUrl?: string;
  zones?: string[];
  dossier?: DossierLivreur;
}

export type ProfilLivreur = Parameters<Depot['modifierProfilLivreur']>[1];

/**
 * Livreur tel que l'OpenAPI le décrit. La pièce d'identité et le dossier (CNI, permis,
 * Mobile Money…) ne sont montrés qu'au livreur lui-même et aux admins (`prive`).
 */
export type LivreurApi = Omit<
  Livreur,
  'restaurantId' | 'motif' | 'creeLe' | 'pieceIdentiteUrl' | 'dossier'
> & {
  pieceIdentiteUrl?: string;
  dossier?: DossierLivreur;
  restaurants?: { restaurantId: string; restaurantNom?: string }[];
  /** Courses non remises sur 30 jours, et signal d'un taux anormal : restaurateur et admin seulement. */
  nonRemises?: number;
  aSurveiller?: boolean;
  /** Grands retards qui comptent encore, et courses par jour permises si elles sont limitées. */
  avertissements?: number;
  coursesParJour?: number;
};

function versApi(l: Livreur, options: { admin?: boolean; prive?: boolean } = {}): LivreurApi {
  const prive = options.admin || options.prive;
  return {
    id: l.id,
    nom: l.nom,
    telephone: l.telephone,
    type: l.type,
    statut: l.statut,
    disponible: l.disponible,
    ...(l.moyen ? { moyen: l.moyen } : {}),
    ...(l.photoUrl ? { photoUrl: l.photoUrl } : {}),
    ...(l.zones?.length ? { zones: l.zones } : {}),
    ...(prive && l.pieceIdentiteUrl ? { pieceIdentiteUrl: l.pieceIdentiteUrl } : {}),
    ...(prive && l.dossier ? { dossier: l.dossier } : {}),
  };
}

@Injectable()
export class LivreursService {
  private readonly logger = new Logger('Livreurs');

  constructor(
    private readonly depot: Depot,
    private readonly litiges: DepotLitiges,
    private readonly droits: Droits,
    private readonly ponctualite: PonctualiteService,
    @Inject(SOURCES) private readonly sources: Sources,
  ) {}

  /** Mémorise le nom du restaurant s'il est inconnu ; renvoie `false` si Restaurants le dit inexistant. */
  private async connaitreRestaurant(restaurantId: string): Promise<boolean> {
    if (await this.depot.nomRestaurantConnu(restaurantId)) return true;
    const nom = await this.sources.nomRestaurant(restaurantId);
    if (nom.ok) await this.depot.memoriserNomRestaurant(restaurantId, nom.valeur);
    else if (nom.raison === 'introuvable') return false;
    return true;
  }

  private async exigerLivreur(identite: Identite): Promise<Livreur> {
    const l = await this.depot.lireLivreur(identite.utilisateurId);
    if (!l) throw new ErreurMetier('LIVREUR_INTROUVABLE');
    return l;
  }

  /** Vue du livreur lui-même : avec son dossier privé et ses restaurants. */
  async avecRestaurants(l: Livreur): Promise<LivreurApi> {
    return {
      ...versApi(l, { prive: true }),
      restaurants: await this.depot.restaurantsDuLivreur(l),
    };
  }

  // ---- Inscription ----

  /** Indépendant : le compte connecté devient livreur `en_attente` ; Comptes lui ajoute le rôle. */
  async inscrire(identite: Identite, d: InscriptionIndependant, correlationId?: string) {
    if (await this.depot.lireLivreur(identite.utilisateurId)) {
      throw new ErreurMetier('LIVREUR_DEJA_INSCRIT');
    }
    await this.sources.ajouterRoleLivreur({ utilisateurId: identite.utilisateurId });
    const livreur = await this.depot.base.transaction(async (c) => {
      // Deux inscriptions simultanées : la seconde est rejouée et trouve la première.
      if (await this.depot.lireLivreur(identite.utilisateurId, c)) {
        throw new ErreurMetier('LIVREUR_DEJA_INSCRIT');
      }
      const l = await this.depot.insererLivreur(c, {
        id: identite.utilisateurId,
        nom: d.nom,
        telephone: d.telephone,
        type: 'independant',
        statut: 'en_attente',
        ...(d.pieceIdentiteUrl ? { pieceIdentiteUrl: d.pieceIdentiteUrl } : {}),
        ...(d.moyen ? { moyen: d.moyen } : {}),
        ...(d.photoUrl ? { photoUrl: d.photoUrl } : {}),
        ...(d.zones?.length ? { zones: d.zones } : {}),
        ...(d.dossier ? { dossier: d.dossier } : {}),
      });
      await ajouterEvenement(
        c,
        'livraisons.livreur.inscrit',
        { livreurId: l.id, type: 'independant' },
        correlationId,
      );
      return l;
    });
    return this.avecRestaurants(livreur);
  }

  /** Livreur propre au restaurant : compte trouvé ou créé par Comptes d'après le téléphone, validé d'office. */
  async ajouterAuRestaurant(
    identite: Identite,
    restaurantId: string,
    d: { nom: string; telephone: string },
    correlationId?: string,
  ) {
    await this.droits.exigerGestionnaire(identite, restaurantId);
    const { utilisateurId } = await this.sources.ajouterRoleLivreur({
      telephone: d.telephone,
      nom: d.nom,
    });
    await this.connaitreRestaurant(restaurantId);
    const livreur = await this.depot.base.transaction(async (c) => {
      if (await this.depot.lireLivreur(utilisateurId, c, true)) {
        throw new ErreurMetier('LIVREUR_DEJA_INSCRIT');
      }
      const l = await this.depot.insererLivreur(c, {
        id: utilisateurId,
        nom: d.nom,
        telephone: d.telephone,
        type: 'restaurant',
        statut: 'valide',
        restaurantId,
      });
      await ajouterEvenement(
        c,
        'livraisons.livreur.inscrit',
        { livreurId: l.id, type: 'restaurant', restaurantId },
        correlationId,
      );
      return l;
    });
    return this.avecRestaurants(livreur);
  }

  // ---- Profil ----

  async moi(identite: Identite) {
    return this.avecRestaurants(await this.exigerLivreur(identite));
  }

  /** PATCH /livreurs/moi : le livreur complète ou corrige son profil et son dossier. */
  async modifierMonProfil(identite: Identite, champs: ProfilLivreur) {
    await this.exigerLivreur(identite);
    const l = await this.depot.modifierProfilLivreur(identite.utilisateurId, champs);
    if (!l) throw new ErreurMetier('LIVREUR_INTROUVABLE');
    return this.avecRestaurants(l);
  }

  async changerDisponibilite(identite: Identite, disponible: boolean) {
    const l = await this.exigerLivreur(identite);
    if (disponible && l.statut !== 'valide') {
      throw new ErreurMetier('LIVREUR_NON_VALIDE', { statut: l.statut });
    }
    await this.depot.changerDisponibilite(l.id, disponible);
    return this.avecRestaurants({ ...l, disponible });
  }

  async livreursDuRestaurant(identite: Identite, restaurantId: string) {
    await this.droits.exigerGestionnaire(identite, restaurantId);
    return this.avecSurveillance(
      (await this.depot.livreursDuRestaurant(restaurantId)).map((l) => versApi(l)),
    );
  }

  private async avecSurveillance(livreurs: LivreurApi[]): Promise<LivreurApi[]> {
    const suivi = await this.litiges.surveillance(livreurs.map((l) => l.id));
    const retards = await this.ponctualite.suivi(livreurs.map((l) => l.id));
    return livreurs.map((l) => ({ ...l, ...suivi.get(l.id), ...retards.get(l.id) }));
  }

  /**
   * Gains de chaque livreur du restaurant sur la période, payés par la plateforme, et espèces qu'il doit
   * remettre au restaurant.
   */
  async gainsDuRestaurant(identite: Identite, restaurantId: string, du: string, au: string) {
    await this.droits.exigerGestionnaire(identite, restaurantId);
    const { debut, fin } = bornesPeriodeLocale(du, au);
    const parLivreur = await this.depot.gainsDuRestaurant(restaurantId, debut, fin);
    return { du, au, total: parLivreur.reduce((s, l) => s + l.gains, 0), parLivreur };
  }

  // ---- Admin ----

  async listerAdmin(identite: Identite, statut?: StatutLivreur) {
    exigerRole(identite, 'admin');
    return this.avecSurveillance(
      (await this.depot.listerLivreursAdmin(statut)).map((l) => versApi(l, { admin: true })),
    );
  }

  async decider(
    identite: Identite,
    livreurId: string,
    decision: StatutLivreur,
    motif: string | undefined,
    correlationId?: string,
  ) {
    exigerRole(identite, 'admin');
    if ((decision === 'refuse' || decision === 'suspendu') && !motif) {
      throw new ErreurMetier('MOTIF_REQUIS');
    }
    const maj = await this.depot.base.transaction(async (c) => {
      const l = await this.depot.lireLivreur(livreurId, c, true);
      if (!l) throw new ErreurMetier('LIVREUR_INTROUVABLE');
      if (!decisionLivreurPermise(l.statut, decision)) {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: l.statut, vers: decision });
      }
      await this.depot.changerStatutLivreur(c, l.id, decision, motif);
      await ajouterEvenement(
        c,
        'livraisons.livreur.statut_change',
        {
          livreurId: l.id,
          ancien: l.statut,
          nouveau: decision,
          parUtilisateurId: identite.utilisateurId,
        },
        correlationId,
      );
      return (await this.depot.lireLivreur(l.id, c))!;
    });
    return versApi(maj, { admin: true });
  }

  // ---- Collaborations ----

  async mesCollaborations(identite: Identite) {
    const l = await this.exigerLivreur(identite);
    return this.depot.collaborationsDuLivreur(l.id);
  }

  /** Seul un indépendant `valide` demande ; une seule demande ou collaboration active par restaurant. */
  async demanderCollaboration(
    identite: Identite,
    restaurantId: string,
    message: string | undefined,
    correlationId?: string,
  ): Promise<Collaboration> {
    const l = await this.exigerLivreur(identite);
    if (l.type !== 'independant' || l.statut !== 'valide') {
      throw new ErreurMetier('LIVREUR_NON_VALIDE', { statut: l.statut, type: l.type });
    }
    if (!(await this.connaitreRestaurant(restaurantId)))
      throw new ErreurMetier('RESTAURANT_INTROUVABLE');
    const id = randomUUID();
    await this.depot.base.transaction(async (c) => {
      const inseree = await this.depot.insererCollaboration(c, {
        id,
        livreurId: l.id,
        restaurantId,
        ...(message ? { message } : {}),
      });
      if (!inseree) throw new ErreurMetier('COLLABORATION_EXISTANTE');
      await ajouterEvenement(
        c,
        'livraisons.collaboration.demandee',
        { collaborationId: id, livreurId: l.id, restaurantId },
        correlationId,
      );
    });
    return (await this.depot.lireCollaboration(id))!;
  }

  async collaborationsDuRestaurant(
    identite: Identite,
    restaurantId: string,
    statut?: StatutCollaboration,
  ) {
    await this.droits.exigerGestionnaire(identite, restaurantId);
    return this.depot.collaborationsDuRestaurant(restaurantId, statut);
  }

  /**
   * Restaurateur propriétaire (ou admin) : accepter, refuser, terminer. Livreur : terminer la sienne.
   * Une collaboration terminée remet `a_attribuer` les courses encore seulement proposées à ce livreur.
   */
  async changerStatutCollaboration(
    identite: Identite,
    collaborationId: string,
    vers: StatutCollaboration,
    motif: string | undefined,
    correlationId?: string,
  ): Promise<Collaboration> {
    const actuelle = await this.depot.lireCollaboration(collaborationId);
    if (!actuelle) throw new ErreurMetier('COLLABORATION_INTROUVABLE');
    const estLivreur = actuelle.livreurId === identite.utilisateurId;
    const gestionnaire =
      identite.roles.some((r) => r === 'restaurateur' || r === 'admin') &&
      (await this.droits.estGestionnaire(identite, actuelle.restaurantId));
    if (!estLivreur && !gestionnaire) {
      if (identite.roles.includes('restaurateur')) throw new ErreurMetier('NON_PROPRIETAIRE');
      throw new ErreurMetier('COLLABORATION_INTROUVABLE');
    }
    if (!gestionnaire && vers !== 'terminee') {
      throw new ErreurMetier('ROLE_REQUIS', { roles: ['restaurateur'] });
    }

    await this.depot.base.transaction(async (c) => {
      const col = (await this.depot.lireCollaboration(collaborationId, c, true))!;
      if (!collaborationPermise(col.statut, vers)) {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: col.statut, vers });
      }
      await this.depot.changerStatutCollaboration(c, col.id, vers, motif);
      const base = {
        collaborationId: col.id,
        livreurId: col.livreurId,
        restaurantId: col.restaurantId,
      };
      if (vers === 'acceptee') {
        await ajouterEvenement(c, 'livraisons.collaboration.acceptee', base, correlationId);
      } else if (vers === 'refusee') {
        await ajouterEvenement(c, 'livraisons.collaboration.refusee', base, correlationId);
      } else if (vers === 'terminee') {
        await ajouterEvenement(
          c,
          'livraisons.collaboration.terminee',
          { ...base, parUtilisateurId: identite.utilisateurId },
          correlationId,
        );
        for (const course of await this.depot.coursesProposees(
          c,
          col.livreurId,
          col.restaurantId,
        )) {
          await remettreAAttribuer(
            this.depot,
            c,
            course,
            identite.utilisateurId,
            'collaboration terminée',
            correlationId,
          );
        }
      }
    });
    return (await this.depot.lireCollaboration(collaborationId))!;
  }

  // ---- Gains ----

  async gains(identite: Identite, du: string, au: string) {
    const l = await this.exigerLivreur(identite);
    const { debut, fin } = bornesPeriodeLocale(du, au);
    const lignes = await this.depot.gains(l.id, debut, fin);
    return {
      total: lignes.reduce((s, r) => s + r.gains, 0),
      especesEncaissees: lignes.reduce((s, r) => s + r.especes, 0),
      especesARemettre: lignes.reduce((s, r) => s + r.especesARemettre, 0),
      verse: lignes.reduce((s, r) => s + r.verse, 0),
      enAttente: lignes.reduce((s, r) => s + r.enAttente, 0),
      parRestaurant: lignes.map(({ especes: _e, verse: _v, enAttente: _a, ...r }) => r),
    };
  }

  /** Requête interne `livraisons.livreur.compte` : où verser ses gains. `null` : livreur inconnu. */
  async compteVersement(livreurId: string) {
    const l = await this.depot.lireLivreur(livreurId);
    if (!l) return null;
    const mobileMoney = l.dossier?.mobileMoney;
    return mobileMoney ? { mobileMoney } : {};
  }

  /** Requête interne `livraisons.restaurant.livreurs` : livreurs validés et rattachés au restaurant. */
  async livreursActifs(restaurantId: string) {
    const livreurs = await this.depot.livreursDuRestaurant(restaurantId);
    return livreurs
      .filter((l) => l.statut === 'valide')
      .map((l) => ({ livreurId: l.id, nom: l.nom, type: l.type, disponible: l.disponible }));
  }
}
