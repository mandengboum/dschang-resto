import { Inject, Injectable, Logger } from '@nestjs/common';
import { type Acces, ajouterEvenement, marquerTraite } from '@resto/base-mongo';
import {
  JOURS_RECLAMATION,
  type Evenement,
  type StatutCourse,
  type StatutVersement,
  type TypeProbleme,
} from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { DepotLitiges, type Probleme, type Reclamation } from '../depot-litiges.js';
import { Depot, type Course } from '../depot.js';
import {
  chiffrerCode,
  cleDepuisEnv,
  codeCorrect,
  dechiffrerCode,
  ESSAIS_CODE_MAX,
  genererCode,
} from '../domaine/code-remise.js';
import { calculerGain } from '../domaine/gains.js';
import { coursePermise, statutsPermisPour, type ActeurCourse } from '../domaine/statuts.js';
import { SOURCES, type Sources } from '../externe/sources.js';
import { ErreurMetier } from '../http/erreurs.js';
import type { Identite } from '../http/identite.js';
import { Droits } from './droits.js';
import { PonctualiteService } from './ponctualite.service.js';

/** Statuts où le code de remise sert encore : affiché au client, vérifié à la remise. */
const CODE_UTILE: readonly StatutCourse[] = ['a_attribuer', 'proposee', 'acceptee', 'recuperee'];

/** Objet `Course` de l'OpenAPI. `codeRemise` n'y figure que pour le client de la commande. */
export interface CourseApi {
  id: string;
  commandeId: string;
  restaurantId: string;
  restaurantNom?: string;
  livreurId?: string;
  livreurNom?: string;
  livreurTelephone?: string;
  statut: StatutCourse;
  adresse?: string;
  quartier?: string;
  indications?: string;
  telephoneClient?: string;
  position?: { lat: number; lng: number };
  positionLivreur?: { lat: number; lng: number; le: string };
  /** Heure où le plat doit être prêt, et s'il l'est déjà. */
  preteVers?: string;
  platPret?: boolean;
  /** Heure où le restaurant a dit avoir remis le plat au livreur. */
  platRemisLe?: string;
  aEncaisser: number;
  /** Montant fixé par le restaurant : c'est aussi, en entier, le gain du livreur. */
  fraisLivraison: number;
  articles?: { nom: string; quantite: number }[];
  /** Livreur de la course seulement, une fois la course finie. */
  gain?: { especes: number; aVerser: number; versement: StatutVersement };
  codeRemise?: string;
  essaisCodeRestants: number;
  /** Signalé par le livreur ; la photo n'est montrée qu'à lui et à l'admin. */
  probleme?: Omit<Probleme, 'photoUrl'> & { photoUrl?: string };
  /** Réclamation du client : visible de lui et de l'admin seulement. */
  reclamation?: Reclamation;
  historique: { statut: StatutCourse; le: string }[];
}

/** Statuts où un problème ou une réclamation peut exister. */
const LITIGE_POSSIBLE: readonly StatutCourse[] = ['recuperee', 'livree', 'non_remise'];

/** Ce que montre `versApi` en plus du commun, selon qui regarde. */
interface Vue {
  code?: boolean;
  preuve?: boolean;
  reclamation?: boolean;
  /** Le livreur : voit son gain, et le téléphone du client seulement après avoir accepté. */
  livreur?: boolean;
}

/** Écrit le changement de statut, son historique et l'événement `livraisons.course.statut_change`. */
export async function enregistrerStatut(
  depot: Depot,
  c: Acces,
  course: Course,
  vers: StatutCourse,
  par: string | undefined,
  champs: {
    livreurId?: string | null;
    especesEncaissees?: number;
    note?: string;
    probleme?: TypeProbleme;
  } = {},
  correlationId?: string,
) {
  const { note, probleme, ...maj } = champs;
  await depot.changerStatutCourse(c, course.id, vers, maj);
  const livreurId = 'livreurId' in champs ? (champs.livreurId ?? undefined) : course.livreurId;
  await depot.historiser(c, course.id, course.statut, vers, livreurId, par, note);
  await ajouterEvenement(
    c,
    'livraisons.course.statut_change',
    {
      courseId: course.id,
      commandeId: course.commandeId,
      restaurantId: course.restaurantId,
      clientId: course.clientId,
      // Le livreur qui quitte la course (refus, abandon) reste nommé dans l'événement.
      ...((livreurId ?? course.livreurId) ? { livreurId: (livreurId ?? course.livreurId)! } : {}),
      ancien: course.statut,
      nouveau: vers,
      ...(probleme ? { probleme, especesEncaissees: maj.especesEncaissees ?? 0 } : {}),
      ...(par ? { parUtilisateurId: par } : {}),
    },
    correlationId,
  );
  if (vers === 'livree' || vers === 'non_remise') {
    await enregistrerGain(depot, c, course, vers, maj.especesEncaissees ?? 0, correlationId);
  }
}

/**
 * Fin de course : ce que le livreur garde en espèces et ce que la plateforme lui verse. Une livraison
 * confirmée par le code est versée tout de suite. Sans code (`non_remise`), le versement attend la fin du
 * délai de réclamation : l'argent envoyé ne se reprend pas.
 */
async function enregistrerGain(
  depot: Depot,
  c: Acces,
  course: Course,
  statut: 'livree' | 'non_remise',
  especesEncaissees: number,
  correlationId?: string,
) {
  const gain = calculerGain({ ...course, statut, especesEncaissees });
  if (gain.aVerser === 0) {
    await depot.majGain(c, course.id, { ...gain, versement: 'aucun' });
    return;
  }
  const delaiMs = statut === 'livree' ? 0 : JOURS_RECLAMATION * 86_400_000;
  await depot.majGain(c, course.id, {
    ...gain,
    versement: 'retenu',
    versementLe: new Date(Date.now() + delaiMs),
  });
  if (statut === 'livree' && !(await depot.reclamationOuverte(c, course.id))) {
    await demanderVersement(depot, c, { ...course, gain }, correlationId);
  }
}

/** Demande à Paiements d'envoyer le gain, une seule fois par course. */
export async function demanderVersement(
  depot: Depot,
  c: Acces,
  course: Pick<Course, 'id' | 'commandeId' | 'restaurantId' | 'livreurId'> & {
    gain: { aVerser: number };
  },
  correlationId?: string,
) {
  await depot.majGain(c, course.id, { versement: 'en_cours', versementLe: null });
  await ajouterEvenement(
    c,
    'livraisons.gain.a_verser',
    {
      courseId: course.id,
      commandeId: course.commandeId,
      restaurantId: course.restaurantId,
      livreurId: course.livreurId!,
      montant: course.gain.aVerser,
    },
    correlationId,
  );
}

/** Refus, abandon ou retrait : la course redevient `a_attribuer`, sans livreur. */
export async function remettreAAttribuer(
  depot: Depot,
  c: Acces,
  course: Course,
  par: string | undefined,
  note: string | undefined,
  correlationId?: string,
) {
  await enregistrerStatut(
    depot,
    c,
    course,
    'a_attribuer',
    par,
    { livreurId: null, ...(note ? { note } : {}) },
    correlationId,
  );
}

@Injectable()
export class CoursesService {
  private readonly logger = new Logger('Courses');
  private readonly cle: Buffer;

  constructor(
    private readonly depot: Depot,
    private readonly litiges: DepotLitiges,
    private readonly droits: Droits,
    private readonly ponctualite: PonctualiteService,
    @Inject(SOURCES) private readonly sources: Sources,
  ) {
    const { cle, dev } = cleDepuisEnv();
    if (dev) {
      this.logger.warn(
        'LIVRAISONS_CLE_CODE absente : clé de développement utilisée pour les codes de remise',
      );
    }
    this.cle = cle;
  }

  // ---- Lecture ----

  private async versApi(course: Course, vue: Vue = {}): Promise<CourseApi> {
    const l = course.livraison;
    const litige = LITIGE_POSSIBLE.includes(course.statut);
    const probleme = litige ? await this.litiges.lireProbleme(course.id) : null;
    const reclamation =
      litige && vue.reclamation ? await this.litiges.lireReclamationDeCourse(course.id) : null;
    return {
      id: course.id,
      commandeId: course.commandeId,
      restaurantId: course.restaurantId,
      ...(course.restaurantNom ? { restaurantNom: course.restaurantNom } : {}),
      ...(course.livreurId ? { livreurId: course.livreurId } : {}),
      ...(course.livreurNom ? { livreurNom: course.livreurNom } : {}),
      ...(course.livreurTelephone ? { livreurTelephone: course.livreurTelephone } : {}),
      statut: course.statut,
      ...(l
        ? {
            adresse: l.adresse,
            quartier: l.quartier,
            ...(l.indications ? { indications: l.indications } : {}),
            ...(vue.livreur && (course.statut === 'proposee' || course.statut === 'a_attribuer')
              ? {}
              : { telephoneClient: l.telephone }),
            ...(l.position ? { position: l.position } : {}),
          }
        : {}),
      ...(course.positionLivreur ? { positionLivreur: course.positionLivreur } : {}),
      ...(course.preteVers ? { preteVers: course.preteVers } : {}),
      ...(course.platPret !== undefined ? { platPret: course.platPret } : {}),
      ...(course.platRemisLe ? { platRemisLe: course.platRemisLe } : {}),
      aEncaisser: course.aEncaisser,
      fraisLivraison: course.fraisLivraison,
      ...(course.articles ? { articles: course.articles } : {}),
      ...(vue.livreur && course.gain ? { gain: course.gain } : {}),
      ...(vue.code && CODE_UTILE.includes(course.statut)
        ? { codeRemise: dechiffrerCode(course.codeChiffre, course.id, this.cle) }
        : {}),
      essaisCodeRestants: Math.max(0, ESSAIS_CODE_MAX - course.essaisCode),
      ...(probleme
        ? { probleme: { ...probleme, photoUrl: vue.preuve ? probleme.photoUrl : undefined } }
        : {}),
      ...(reclamation ? { reclamation } : {}),
      historique: course.historique,
    };
  }

  /** Adresse absente (Commandes injoignable à la création) : nouvel essai, sans bloquer la lecture. */
  private async completer(course: Course): Promise<Course> {
    if (course.livraison || !CODE_UTILE.includes(course.statut)) return course;
    const infos = await this.sources.livraisonCommande(course.commandeId);
    if (!infos.ok) return course;
    const maj = { livraison: infos.valeur.livraison, aEncaisser: infos.valeur.aEncaisser };
    await this.depot.majInfosLivraison(course.id, maj);
    return { ...course, ...maj };
  }

  /** Rôle de l'utilisateur vis-à-vis de la course ; `null` s'il n'a pas à la voir. */
  private async role(identite: Identite, course: Course): Promise<'client' | ActeurCourse | null> {
    if (course.livreurId && course.livreurId === identite.utilisateurId) return 'livreur';
    if (
      identite.roles.some((r) => r === 'restaurateur' || r === 'admin') &&
      (await this.droits.estGestionnaire(identite, course.restaurantId))
    ) {
      return 'gestionnaire';
    }
    if (course.clientId === identite.utilisateurId) return 'client';
    return null;
  }

  /**
   * Un admin ou un restaurateur qui commande pour lui-même est d'abord le client de sa commande :
   * il lui faut le code à donner au livreur.
   */
  private async roleLecture(identite: Identite, course: Course) {
    const role = await this.role(identite, course);
    return role === 'gestionnaire' && course.clientId === identite.utilisateurId ? 'client' : role;
  }

  /** `GET /commandes/{id}/course` : le client y lit son code ; ni le livreur ni le restaurateur. */
  async lirePourCommande(identite: Identite, commandeId: string): Promise<CourseApi> {
    const course = await this.depot.lireCourseParCommande(commandeId);
    const role = course ? await this.roleLecture(identite, course) : null;
    if (!course || !role) throw new ErreurMetier('COURSE_INTROUVABLE');
    return this.versApi(await this.completer(course), {
      code: role === 'client',
      reclamation: role === 'client',
      preuve: role === 'livreur',
      livreur: role === 'livreur',
    });
  }

  /** Requête interne `livraisons.course.lire` (flux SSE de la passerelle) : jamais de code. */
  async lireInterne(courseId: string): Promise<CourseApi | null> {
    const course = await this.depot.lireCourse(courseId);
    return course ? this.versApi(course) : null;
  }

  async vueLivreur(courseId: string): Promise<CourseApi> {
    return this.versApi((await this.depot.lireCourse(courseId))!, { preuve: true, livreur: true });
  }

  /** Pour trancher une réclamation : avec la photo du livreur. */
  async vueAdmin(course: Course): Promise<CourseApi> {
    return this.versApi(course, { preuve: true });
  }

  async mesCourses(identite: Identite, filtres: { restaurantId?: string; enCours?: boolean }) {
    const courses = await this.depot.coursesDuLivreur(identite.utilisateurId, filtres);
    return Promise.all(
      courses.map(async (c) =>
        this.versApi(await this.completer(c), { preuve: true, livreur: true }),
      ),
    );
  }

  // ---- Événements de Commandes ----

  /** `commandes.commande.creee` en mode livraison : la course naît `a_attribuer`, avec son code de remise. */
  async surCommandeCreee(
    e: Evenement<'commandes.commande.creee'>,
  ): Promise<'creee' | 'doublon' | 'ignore'> {
    const d = e.donnees;
    if (d.mode !== 'livraison') {
      await this.depot.base.transaction((c) => marquerTraite(c, e.id, e.sujet));
      return 'ignore';
    }
    // Hors transaction : ces lectures peuvent attendre 2 s. Leur échec ne bloque pas la création.
    const infos = await this.sources.livraisonCommande(d.commandeId);
    const nom = await this.sources.nomRestaurant(d.restaurantId);
    if (nom.ok) await this.depot.memoriserNomRestaurant(d.restaurantId, nom.valeur);

    const id = randomUUID();
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      const inseree = await this.depot.insererCourse(c, {
        id,
        commandeId: d.commandeId,
        restaurantId: d.restaurantId,
        clientId: d.clientId,
        modePaiement: d.modePaiement,
        fraisLivraison: d.fraisLivraison,
        aEncaisser: infos.ok ? infos.valeur.aEncaisser : d.modePaiement === 'especes' ? d.total : 0,
        ...(infos.ok ? { livraison: infos.valeur.livraison } : {}),
        codeChiffre: chiffrerCode(genererCode(), id, this.cle),
        articles: (d.lignes ?? []).map((x) => ({ nom: x.nom, quantite: x.quantite })),
      });
      if (!inseree) return 'doublon';
      await ajouterEvenement(
        c,
        'livraisons.course.statut_change',
        {
          courseId: id,
          commandeId: d.commandeId,
          restaurantId: d.restaurantId,
          clientId: d.clientId,
          ancien: null,
          nouveau: 'a_attribuer',
        },
        e.correlationId,
      );
      return 'creee';
    });
  }

  /** Heure prévue du plat : le livreur sait quand venir au restaurant. */
  async surEstimation(
    e: Evenement<'commandes.commande.estimation_change'>,
  ): Promise<'applique' | 'doublon' | 'ignore'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      const { commandeId, preteVers } = e.donnees;
      const n = await this.depot.majPreparation(c, commandeId, { preteVers: new Date(preteVers) });
      return n > 0 ? 'applique' : 'ignore';
    });
  }

  /**
   * Commande annulée ou refusée : la course est annulée si elle n'est pas encore récupérée.
   * Commande prête : le livreur le voit sur sa course.
   */
  async surStatutCommande(
    e: Evenement<'commandes.commande.statut_change'>,
  ): Promise<'annulee' | 'prete' | 'doublon' | 'ignore'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      const { nouveau, commandeId, parUtilisateurId, motif } = e.donnees;
      if (nouveau === 'prete') {
        await this.depot.majPreparation(c, commandeId, {
          preteVers: new Date(e.produitLe),
          platPret: true,
        });
        return 'prete';
      }
      if (nouveau !== 'annulee' && nouveau !== 'refusee') return 'ignore';
      const course = await this.depot.lireCourseParCommande(commandeId, c, true);
      if (!course || !coursePermise(course.statut, 'annulee')) return 'ignore';
      await enregistrerStatut(
        this.depot,
        c,
        course,
        'annulee',
        parUtilisateurId,
        motif ? { note: motif } : {},
        e.correlationId,
      );
      return 'annulee';
    });
  }

  /** Paiements a versé le gain, ou n'a pas pu : numéro manquant ou refusé. */
  async surVersement(
    e: Evenement<'paiements.versement.reussi'> | Evenement<'paiements.versement.echoue'>,
  ): Promise<'applique' | 'doublon'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      await this.depot.suivreVersement(
        c,
        e.donnees.courseId,
        e.sujet === 'paiements.versement.reussi' ? 'verse' : 'bloque',
      );
      return 'applique';
    });
  }

  // ---- Actions ----

  /** Un client ou un livreur a supprimé son compte. */
  async surCompteSupprime(
    e: Evenement<'comptes.utilisateur.supprime'>,
  ): Promise<'applique' | 'doublon'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      await this.depot.anonymiserUtilisateur(c, e.donnees.utilisateurId);
      await this.litiges.anonymiser(c, e.donnees.utilisateurId);
      return 'applique';
    });
  }

  private async exigerCourse(courseId: string): Promise<Course> {
    const course = await this.depot.lireCourse(courseId);
    if (!course) throw new ErreurMetier('COURSE_INTROUVABLE');
    return course;
  }

  /** Restaurateur : propose la course à un livreur validé, disponible et rattaché au restaurant. */
  async attribuer(identite: Identite, courseId: string, livreurId: string, correlationId?: string) {
    const course = await this.exigerCourse(courseId);
    await this.droits.exigerGestionnaire(identite, course.restaurantId);
    await this.depot.base.transaction(async (c) => {
      const cr = (await this.depot.lireCourse(courseId, c, true))!;
      // Une proposition restée sans réponse peut être redirigée vers un autre livreur.
      if (cr.statut !== 'a_attribuer' && cr.statut !== 'proposee') {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: cr.statut, vers: 'proposee' });
      }
      const l = await this.depot.lireLivreur(livreurId, c, true);
      if (!l) throw new ErreurMetier('LIVREUR_INTROUVABLE');
      if (l.statut !== 'valide') throw new ErreurMetier('LIVREUR_NON_VALIDE', { statut: l.statut });
      if (!(await this.depot.estRattache(l.id, cr.restaurantId, c))) {
        throw new ErreurMetier('LIVREUR_NON_RATTACHE');
      }
      if (!l.disponible) throw new ErreurMetier('LIVREUR_INDISPONIBLE');
      if (cr.statut === 'proposee' && cr.livreurId === l.id) return;
      await this.ponctualite.exigerSousLimite(c, l.id);
      let actuelle = cr;
      if (cr.statut === 'proposee') {
        await remettreAAttribuer(
          this.depot,
          c,
          cr,
          identite.utilisateurId,
          'nouvelle proposition',
          correlationId,
        );
        actuelle = { ...cr, statut: 'a_attribuer' };
        delete actuelle.livreurId;
      }
      await enregistrerStatut(
        this.depot,
        c,
        actuelle,
        'proposee',
        identite.utilisateurId,
        { livreurId: l.id },
        correlationId,
      );
    });
    return this.versApi(await this.completer((await this.depot.lireCourse(courseId))!));
  }

  /**
   * Livreur de la course : `acceptee`, `a_attribuer` (refus ou abandon), `recuperee` (commande `prete`),
   * `livree` (code de remise). Restaurateur : `a_attribuer` (retirer). 409 `TRANSITION_INTERDITE` sinon.
   */
  async changerStatut(
    identite: Identite,
    courseId: string,
    vers: StatutCourse,
    saisie: { codeRemise?: string; especesEncaissees?: number },
    correlationId?: string,
  ): Promise<CourseApi> {
    const course = await this.exigerCourse(courseId);
    const role = await this.role(identite, course);
    if (!role || role === 'client') {
      if (role === 'client' || identite.roles.includes('restaurateur')) {
        throw new ErreurMetier(
          role === 'client' ? 'ROLE_REQUIS' : 'NON_PROPRIETAIRE',
          role === 'client' ? { roles: ['livreur'] } : undefined,
        );
      }
      throw new ErreurMetier('COURSE_INTROUVABLE');
    }
    if (!statutsPermisPour(role).includes(vers)) {
      throw new ErreurMetier('TRANSITION_INTERDITE', { de: course.statut, vers });
    }
    if (vers === 'livree' && !saisie.codeRemise) {
      throw new ErreurMetier('VALIDATION', { champs: { codeRemise: 'requis pour livree' } });
    }

    // `recuperee` exige la commande `prete` : lue chez Commandes, hors transaction.
    let aEncaisser: number | undefined;
    if (vers === 'recuperee' && coursePermise(course.statut, vers)) {
      const infos = await this.exigerPlatPret(course, vers);
      aEncaisser = infos.aEncaisser;
      if (!course.livraison) {
        await this.depot.majInfosLivraison(course.id, { livraison: infos.livraison, aEncaisser });
      }
    }

    const resultat = await this.depot.base.transaction(async (c) => {
      const cr = (await this.depot.lireCourse(courseId, c, true))!;
      // Le livreur a pu changer entre la lecture et le verrou.
      if (role === 'livreur' && cr.livreurId !== identite.utilisateurId) {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: cr.statut, vers });
      }
      if (!coursePermise(cr.statut, vers)) {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: cr.statut, vers });
      }
      const par = identite.utilisateurId;

      if (vers === 'a_attribuer') {
        const note =
          role === 'gestionnaire'
            ? 'retirée par le restaurant'
            : cr.statut === 'proposee'
              ? 'refusée'
              : 'abandonnée';
        await remettreAAttribuer(this.depot, c, cr, par, note, correlationId);
        return 'ok' as const;
      }
      if (vers === 'acceptee') {
        const l = await this.depot.lireLivreur(par, c);
        if (!l || l.statut !== 'valide')
          throw new ErreurMetier('LIVREUR_NON_VALIDE', { statut: l?.statut });
        await enregistrerStatut(this.depot, c, cr, 'acceptee', par, {}, correlationId);
        return 'ok' as const;
      }
      if (vers === 'recuperee') {
        if (aEncaisser !== undefined && aEncaisser !== cr.aEncaisser) {
          await this.depot.majAEncaisser(c, cr.id, aEncaisser);
        }
        await enregistrerStatut(this.depot, c, cr, 'recuperee', par, {}, correlationId);
        return 'ok' as const;
      }
      // livree : 5 essais au plus, puis 429 jusqu'à réinitialisation par le restaurant.
      if (cr.essaisCode >= ESSAIS_CODE_MAX) return 'bloque' as const;
      const attendu = dechiffrerCode(cr.codeChiffre, cr.id, this.cle);
      if (!codeCorrect(saisie.codeRemise!, attendu)) {
        await this.depot.compterEssaiCode(c, cr.id);
        const restants = ESSAIS_CODE_MAX - cr.essaisCode - 1;
        if (restants === 0) {
          await ajouterEvenement(
            c,
            'livraisons.course.code_bloque',
            {
              courseId: cr.id,
              commandeId: cr.commandeId,
              restaurantId: cr.restaurantId,
              clientId: cr.clientId,
              livreurId: par,
            },
            correlationId,
          );
        }
        return { faux: restants };
      }
      const especes =
        cr.modePaiement === 'especes'
          ? (saisie.especesEncaissees ?? cr.aEncaisser)
          : (saisie.especesEncaissees ?? 0);
      // Le client a donné son code pendant l'attente : le problème ne compte pas.
      await this.litiges.changerStatutProbleme(c, cr.id, 'attente', 'resolu');
      await enregistrerStatut(
        this.depot,
        c,
        cr,
        'livree',
        par,
        { especesEncaissees: especes },
        correlationId,
      );
      return 'ok' as const;
    });

    if (resultat === 'bloque') throw new ErreurMetier('TROP_D_ESSAIS_CODE');
    if (typeof resultat === 'object') {
      throw new ErreurMetier('CODE_REMISE_INVALIDE', { essaisRestants: resultat.faux });
    }
    return this.versApi((await this.depot.lireCourse(courseId))!, {
      preuve: role === 'livreur',
      livreur: role === 'livreur',
    });
  }

  /** Plat prêt chez Commandes, sinon 409 ; 503 si Commandes ne répond pas. */
  private async exigerPlatPret(course: Course, vers: StatutCourse) {
    const infos = await this.sources.livraisonCommande(course.commandeId);
    if (!infos.ok) {
      throw new ErreurMetier('SERVICE_INDISPONIBLE', { requete: 'commandes.commande.livraison' });
    }
    // `en_route` : commande partie avant d'avoir un livreur dans l'application.
    if (infos.valeur.statut !== 'prete' && infos.valeur.statut !== 'en_route') {
      throw new ErreurMetier('TRANSITION_INTERDITE', {
        de: course.statut,
        vers,
        commande: infos.valeur.statut,
      });
    }
    return infos.valeur;
  }

  /**
   * Restaurateur propriétaire ou admin : « plat remis au livreur ». Le livreur confirme de son côté avec
   * `recuperee`, avant ou après : aucun des deux n'attend l'autre. Redemander ne change rien.
   */
  async confirmerRemise(
    identite: Identite,
    courseId: string,
    correlationId?: string,
  ): Promise<CourseApi> {
    const course = await this.exigerCourse(courseId);
    await this.droits.exigerGestionnaire(identite, course.restaurantId);
    if (course.statut === 'acceptee') await this.exigerPlatPret(course, 'recuperee');
    await this.depot.base.transaction(async (c) => {
      const cr = (await this.depot.lireCourse(courseId, c, true))!;
      if ((cr.statut !== 'acceptee' && cr.statut !== 'recuperee') || !cr.livreurId) {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: cr.statut, vers: cr.statut });
      }
      if (cr.platRemisLe) return;
      await this.depot.marquerPlatRemis(c, cr.id, new Date());
      await this.depot.historiser(
        c,
        cr.id,
        cr.statut,
        cr.statut,
        cr.livreurId,
        identite.utilisateurId,
        'plat remis au livreur',
      );
      await ajouterEvenement(
        c,
        'livraisons.course.plat_remis',
        {
          courseId: cr.id,
          commandeId: cr.commandeId,
          restaurantId: cr.restaurantId,
          clientId: cr.clientId,
          livreurId: cr.livreurId,
          dejaRecupere: cr.statut === 'recuperee',
        },
        correlationId,
      );
    });
    return this.versApi((await this.depot.lireCourse(courseId))!);
  }

  /**
   * Livreur de la course : enregistre sa position GPS. Pas d'événement NATS : le client relit
   * la course toutes les quelques secondes, le flux JetStream reste réservé aux statuts.
   */
  async envoyerPosition(identite: Identite, courseId: string, p: { lat: number; lng: number }) {
    if (await this.depot.majPositionLivreur(courseId, identite.utilisateurId, p)) return;
    const course = await this.depot.lireCourse(courseId);
    if (!course || course.livreurId !== identite.utilisateurId) {
      throw new ErreurMetier('COURSE_INTROUVABLE');
    }
    throw new ErreurMetier('TRANSITION_INTERDITE', { de: course.statut });
  }

  /**
   * Restaurateur propriétaire ou admin : remet à zéro les essais du code de remise (le code ne change pas)
   * et publie un `statut_change` sans changement de statut, pour l'historique.
   */
  async reinitialiserCode(
    identite: Identite,
    courseId: string,
    correlationId?: string,
  ): Promise<CourseApi> {
    const course = await this.exigerCourse(courseId);
    await this.droits.exigerGestionnaire(identite, course.restaurantId);
    await this.depot.base.transaction(async (c) => {
      const cr = (await this.depot.lireCourse(courseId, c, true))!;
      if (!CODE_UTILE.includes(cr.statut)) {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: cr.statut, vers: cr.statut });
      }
      await this.depot.reinitialiserEssais(c, cr.id);
      await this.depot.historiser(
        c,
        cr.id,
        cr.statut,
        cr.statut,
        cr.livreurId,
        identite.utilisateurId,
        'code réinitialisé',
      );
      await ajouterEvenement(
        c,
        'livraisons.course.statut_change',
        {
          courseId: cr.id,
          commandeId: cr.commandeId,
          restaurantId: cr.restaurantId,
          clientId: cr.clientId,
          ...(cr.livreurId ? { livreurId: cr.livreurId } : {}),
          ancien: cr.statut,
          nouveau: cr.statut,
        },
        correlationId,
      );
    });
    return this.versApi((await this.depot.lireCourse(courseId))!);
  }
}
