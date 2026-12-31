import { Injectable } from '@nestjs/common';
import { enJson, type Acces, type Filter } from '@resto/base-mongo';
import type {
  ModePaiement,
  StatutCollaboration,
  StatutCourse,
  StatutLivreur,
  StatutVersement,
  TypeLivreur,
} from '@resto/contracts';
import { Base } from './db/base.js';
import type {
  DocCollaboration,
  DocCourse,
  DocLivreur,
  DocReclamation,
  DocRestaurantNom,
} from './db/collections.js';
import type { InfosLivraison } from './externe/sources.js';

export interface Livreur {
  id: string;
  nom: string;
  telephone: string;
  type: TypeLivreur;
  statut: StatutLivreur;
  disponible: boolean;
  moyen?: string;
  pieceIdentiteUrl?: string;
  photoUrl?: string;
  /** Codes des quartiers où le livreur accepte des courses. */
  zones?: string[];
  dossier?: DossierLivreur;
  restaurantId?: string;
  motif?: string;
  creeLe: string;
}

/** Informations privées du livreur : visibles de lui-même et des admins seulement. */
export interface DossierLivreur {
  /** Numéro de la carte nationale d'identité (CNI) ou du passeport. */
  numeroCni?: string;
  /** Numéro du permis de conduire (moto : catégorie A ; voiture : B). */
  numeroPermis?: string;
  /** Immatriculation de la moto ou de la voiture (carte grise). */
  immatriculation?: string;
  /** Compte Mobile Money où le livreur reçoit ses gains. */
  mobileMoney?: { operateur: 'mtn' | 'orange'; numero: string };
  contactUrgence?: { nom: string; telephone: string };
}

export interface Collaboration {
  id: string;
  livreurId: string;
  livreurNom: string;
  restaurantId: string;
  restaurantNom?: string;
  statut: StatutCollaboration;
  message?: string;
  creeLe: string;
}

export type AdresseLivraison = InfosLivraison['livraison'];

export interface Course {
  id: string;
  commandeId: string;
  restaurantId: string;
  restaurantNom?: string;
  clientId: string;
  livreurId?: string;
  livreurNom?: string;
  livreurTelephone?: string;
  statut: StatutCourse;
  modePaiement: ModePaiement;
  fraisLivraison: number;
  aEncaisser: number;
  especesEncaissees?: number;
  livraison?: AdresseLivraison;
  /** Dernière position envoyée par le livreur, pendant la course seulement. */
  positionLivreur?: { lat: number; lng: number; le: string };
  preteVers?: string;
  platPret?: boolean;
  platRemisLe?: string;
  codeChiffre: string;
  essaisCode: number;
  livreeLe?: string;
  nonRemiseLe?: string;
  articles?: { nom: string; quantite: number }[];
  /** Connu à la fin de la course. */
  gain?: { especes: number; aVerser: number; versement: StatutVersement };
  historique: { statut: StatutCourse; le: string }[];
  creeLe: string;
}

const iso = (d: Date | null) => (d ? d.toISOString() : undefined);

function livreurDepuis(r: DocLivreur): Livreur {
  return {
    id: r._id,
    nom: r.nom,
    telephone: r.telephone,
    type: r.type,
    statut: r.statut,
    disponible: r.disponible,
    ...(r.moyen ? { moyen: r.moyen } : {}),
    ...(r.piece_identite_url ? { pieceIdentiteUrl: r.piece_identite_url } : {}),
    ...(r.photo_url ? { photoUrl: r.photo_url } : {}),
    ...(r.zones?.length ? { zones: r.zones } : {}),
    ...(r.dossier && Object.keys(r.dossier).length ? { dossier: r.dossier } : {}),
    ...(r.restaurant_id ? { restaurantId: r.restaurant_id } : {}),
    ...(r.motif ? { motif: r.motif } : {}),
    creeLe: iso(r.cree_le)!,
  };
}

function collaborationDepuis(
  r: DocCollaboration,
  livreurs: Map<string, DocLivreur>,
  noms: Map<string, string>,
): Collaboration {
  return {
    id: r._id,
    livreurId: r.livreur_id,
    livreurNom: livreurs.get(r.livreur_id)?.nom ?? '',
    restaurantId: r.restaurant_id,
    ...(noms.has(r.restaurant_id) ? { restaurantNom: noms.get(r.restaurant_id)! } : {}),
    statut: r.statut,
    ...(r.message ? { message: r.message } : {}),
    creeLe: iso(r.cree_le)!,
  };
}

function courseDepuis(
  r: DocCourse,
  livreurs: Map<string, DocLivreur>,
  noms: Map<string, string>,
): Course {
  const livreur = r.livreur_id ? livreurs.get(r.livreur_id) : undefined;
  return {
    id: r._id,
    commandeId: r.commande_id,
    restaurantId: r.restaurant_id,
    ...(noms.has(r.restaurant_id) ? { restaurantNom: noms.get(r.restaurant_id)! } : {}),
    clientId: r.client_id,
    ...(r.livreur_id ? { livreurId: r.livreur_id } : {}),
    ...(livreur?.nom ? { livreurNom: livreur.nom } : {}),
    ...(livreur?.telephone ? { livreurTelephone: livreur.telephone } : {}),
    statut: r.statut,
    modePaiement: r.mode_paiement,
    fraisLivraison: r.frais_livraison,
    aEncaisser: r.a_encaisser,
    ...(r.especes_encaissees !== null ? { especesEncaissees: r.especes_encaissees } : {}),
    ...(r.livraison ? { livraison: r.livraison } : {}),
    ...(r.livreur_position_le && r.livreur_lat !== null && r.livreur_lng !== null
      ? {
          positionLivreur: {
            lat: r.livreur_lat,
            lng: r.livreur_lng,
            le: iso(r.livreur_position_le)!,
          },
        }
      : {}),
    ...(r.prete_vers ? { preteVers: iso(r.prete_vers)! } : {}),
    ...(typeof r.plat_pret === 'boolean' ? { platPret: r.plat_pret } : {}),
    ...(r.plat_remis_le ? { platRemisLe: iso(r.plat_remis_le)! } : {}),
    codeChiffre: r.code_chiffre,
    essaisCode: r.essais_code,
    ...(r.livree_le ? { livreeLe: iso(r.livree_le)! } : {}),
    ...(r.non_remise_le ? { nonRemiseLe: iso(r.non_remise_le)! } : {}),
    ...(r.articles?.length ? { articles: r.articles } : {}),
    ...(r.versement
      ? {
          gain: {
            especes: r.gain_especes ?? 0,
            aVerser: r.gain_a_verser ?? 0,
            versement: r.versement,
          },
        }
      : {}),
    historique: r.historique.map((h) => ({ statut: h.nouveau, le: iso(h.le)! })),
    creeLe: iso(r.cree_le)!,
  };
}

const livreurs = (a: Acces) => a.col<DocLivreur>('livreurs');
const collaborations = (a: Acces) => a.col<DocCollaboration>('collaborations');
const courses = (a: Acces) => a.col<DocCourse>('courses');
const nomsRestaurants = (a: Acces) => a.col<DocRestaurantNom>('restaurants_noms');

/** Statuts où un livreur tient la course. */
const EN_COURS: StatutCourse[] = ['proposee', 'acceptee', 'recuperee'];
/** Statuts où la course compte dans les gains du livreur. */
const FINIES: StatutCourse[] = ['livree', 'non_remise'];

/** Courses finies entre `debut` inclus et `fin` exclue. */
export const finiesEntre = (debut: Date, fin?: Date): Filter<DocCourse> => {
  const periode = { $gte: debut, ...(fin ? { $lt: fin } : {}) };
  return {
    statut: { $in: FINIES },
    $or: [{ livree_le: periode }, { non_remise_le: periode }],
  };
};

const SANS_POSITION = { livreur_lat: null, livreur_lng: null, livreur_position_le: null };

const parNom = (a: { _id: string; nom: string }, b: { _id: string; nom: string }) =>
  a.nom.localeCompare(b.nom, 'fr') || a._id.localeCompare(b._id);

/** Gain compté : frais de livraison, sauf si l'admin les a retirés. */
const GAIN = { $sum: { $cond: ['$gain_retire', 0, '$frais_livraison'] } };
const ESPECES = { $sum: { $ifNull: ['$especes_encaissees', 0] } };
/** Espèces à remettre au restaurant : tout ce qui est encaissé, moins le gain que le livreur garde. */
const A_REMETTRE = {
  $sum: {
    $max: [
      0,
      {
        $subtract: [
          { $ifNull: ['$especes_encaissees', 0] },
          { $cond: ['$gain_retire', 0, { $ifNull: ['$gain_especes', 0] }] },
        ],
      },
    ],
  },
};
const verseSi = (...statuts: StatutVersement[]) => ({
  $sum: { $cond: [{ $in: ['$versement', statuts] }, '$gain_a_verser', 0] },
});

@Injectable()
export class Depot {
  constructor(readonly base: Base) {}

  // ---- Livreurs ----

  /** `verrou` : réserve le livreur jusqu'à la fin de la transaction `a`. */
  async lireLivreur(id: string, a: Acces = this.base.acces, verrou = false) {
    const doc = verrou
      ? await livreurs(a).verrouiller({ _id: id })
      : await livreurs(a).un({ _id: id });
    return doc ? livreurDepuis(doc) : null;
  }

  async insererLivreur(
    c: Acces,
    l: Omit<Livreur, 'creeLe' | 'disponible'> & { disponible?: boolean },
  ): Promise<Livreur> {
    const maintenant = new Date();
    const doc: DocLivreur = {
      _id: l.id,
      nom: l.nom,
      telephone: l.telephone,
      type: l.type,
      statut: l.statut,
      disponible: l.disponible ?? false,
      moyen: l.moyen ?? null,
      piece_identite_url: l.pieceIdentiteUrl ?? null,
      photo_url: l.photoUrl ?? null,
      zones: l.zones ?? [],
      dossier: enJson(l.dossier ?? {}),
      restaurant_id: l.restaurantId ?? null,
      motif: null,
      cree_le: maintenant,
      modifie_le: maintenant,
    };
    await livreurs(c).inserer(doc);
    return livreurDepuis(doc);
  }

  /** Modifie le profil du livreur : seuls les champs fournis changent ; `null` efface. */
  async modifierProfilLivreur(
    id: string,
    champs: {
      nom?: string;
      moyen?: string | null;
      pieceIdentiteUrl?: string | null;
      photoUrl?: string | null;
      zones?: string[];
      dossier?: DossierLivreur;
    },
  ): Promise<Livreur | null> {
    const poser: Record<string, unknown> = {};
    const retirer: Record<string, ''> = {};
    const champ = (cle: string, v: unknown) => {
      if (v !== undefined) poser[cle] = v;
    };
    champ('nom', champs.nom);
    champ('moyen', champs.moyen);
    champ('piece_identite_url', champs.pieceIdentiteUrl);
    champ('photo_url', champs.photoUrl);
    champ('zones', champs.zones);
    // Fusion : les clés fournies remplacent, les clés à null sont retirées.
    for (const [cle, v] of Object.entries(enJson(champs.dossier ?? {}))) {
      if (v === null) retirer[`dossier.${cle}`] = '';
      else poser[`dossier.${cle}`] = v;
    }
    const doc = await livreurs(this.base.acces).modifierEtLire({ _id: id }, {
      $set: { ...poser, modifie_le: new Date() },
      ...(Object.keys(retirer).length ? { $unset: retirer } : {}),
    } as Parameters<ReturnType<typeof livreurs>['modifierEtLire']>[1]);
    return doc ? livreurDepuis(doc) : null;
  }

  async changerStatutLivreur(c: Acces, id: string, statut: StatutLivreur, motif?: string) {
    await livreurs(c).modifier(
      { _id: id },
      {
        $set: {
          statut,
          motif: motif ?? null,
          ...(statut === 'valide' ? {} : { disponible: false }),
          modifie_le: new Date(),
        },
      },
    );
  }

  async changerDisponibilite(id: string, disponible: boolean) {
    await livreurs(this.base.acces).modifier(
      { _id: id },
      { $set: { disponible, modifie_le: new Date() } },
    );
  }

  async listerLivreursAdmin(statut?: StatutLivreur): Promise<Livreur[]> {
    const docs = await livreurs(this.base.acces).trouver(
      { type: 'independant', ...(statut ? { statut } : {}) },
      { sort: { cree_le: 1, _id: 1 } },
    );
    return docs.map(livreurDepuis);
  }

  /** Livreurs rattachés au restaurant : les siens, et les indépendants à collaboration `acceptee`. */
  async livreursDuRestaurant(restaurantId: string, a: Acces = this.base.acces): Promise<Livreur[]> {
    const acceptees = await collaborations(a).trouver({
      restaurant_id: restaurantId,
      statut: 'acceptee',
    });
    const docs = await livreurs(a).trouver({
      $or: [{ restaurant_id: restaurantId }, { _id: { $in: acceptees.map((x) => x.livreur_id) } }],
    });
    return docs.sort(parNom).map(livreurDepuis);
  }

  async estRattache(livreurId: string, restaurantId: string, a: Acces = this.base.acces) {
    return (
      (await livreurs(a).un({ _id: livreurId, restaurant_id: restaurantId })) !== null ||
      (await collaborations(a).un({
        livreur_id: livreurId,
        restaurant_id: restaurantId,
        statut: 'acceptee',
      })) !== null
    );
  }

  /** Restaurants pour lesquels le livreur livre (le sien, ou ses collaborations acceptées). */
  async restaurantsDuLivreur(livreur: Livreur) {
    const acceptees = await collaborations(this.base.acces).trouver({
      livreur_id: livreur.id,
      statut: 'acceptee',
    });
    const ids = new Set(acceptees.map((x) => x.restaurant_id));
    if (livreur.restaurantId) ids.add(livreur.restaurantId);
    const noms = await this.noms(this.base.acces, [...ids]);
    return [...ids]
      .sort((x, y) => {
        const [nx, ny] = [noms.get(x), noms.get(y)];
        if (nx && ny) return nx.localeCompare(ny, 'fr') || x.localeCompare(y);
        return nx ? -1 : ny ? 1 : x.localeCompare(y); // Noms inconnus à la fin.
      })
      .map((restaurantId) => ({
        restaurantId,
        ...(noms.has(restaurantId) ? { restaurantNom: noms.get(restaurantId)! } : {}),
      }));
  }

  async memoriserNomRestaurant(restaurantId: string, nom: string) {
    await nomsRestaurants(this.base.acces).modifier(
      { _id: restaurantId },
      { $set: { nom, lu_le: new Date() } },
      { upsert: true },
    );
  }

  async nomRestaurantConnu(restaurantId: string): Promise<boolean> {
    return (await nomsRestaurants(this.base.acces).un({ _id: restaurantId })) !== null;
  }

  // ---- Livreurs et restaurants à afficher avec une course ou une collaboration ----

  private async noms(a: Acces, ids: string[]): Promise<Map<string, string>> {
    if (ids.length === 0) return new Map();
    const docs = await nomsRestaurants(a).trouver({ _id: { $in: [...new Set(ids)] } });
    return new Map(docs.map((d) => [d._id, d.nom]));
  }

  private async livreursParId(a: Acces, ids: (string | null)[]): Promise<Map<string, DocLivreur>> {
    const connus = [...new Set(ids.filter((id) => id !== null))];
    if (connus.length === 0) return new Map();
    const docs = await livreurs(a).trouver({ _id: { $in: connus } });
    return new Map(docs.map((d) => [d._id, d]));
  }

  private async versCollaborations(docs: DocCollaboration[], a: Acces = this.base.acces) {
    if (docs.length === 0) return [];
    const parId = await this.livreursParId(
      a,
      docs.map((d) => d.livreur_id),
    );
    const noms = await this.noms(
      a,
      docs.map((d) => d.restaurant_id),
    );
    return docs.map((d) => collaborationDepuis(d, parId, noms));
  }

  private async versCourses(docs: DocCourse[], a: Acces = this.base.acces): Promise<Course[]> {
    if (docs.length === 0) return [];
    const parId = await this.livreursParId(
      a,
      docs.map((d) => d.livreur_id),
    );
    const noms = await this.noms(
      a,
      docs.map((d) => d.restaurant_id),
    );
    return docs.map((d) => courseDepuis(d, parId, noms));
  }

  // ---- Collaborations ----

  async lireCollaboration(id: string, a: Acces = this.base.acces, verrou = false) {
    const doc = verrou
      ? await collaborations(a).verrouiller({ _id: id })
      : await collaborations(a).un({ _id: id });
    return doc ? (await this.versCollaborations([doc], a))[0]! : null;
  }

  /** Insère une demande ; `false` si une demande ou collaboration active existe déjà (index unique). */
  insererCollaboration(
    c: Acces,
    d: { id: string; livreurId: string; restaurantId: string; message?: string },
  ): Promise<boolean> {
    const maintenant = new Date();
    return collaborations(c).insererSiAbsent(
      {
        _id: d.id,
        livreur_id: d.livreurId,
        restaurant_id: d.restaurantId,
        statut: 'demandee',
        message: d.message ?? null,
        motif: null,
        cree_le: maintenant,
        modifie_le: maintenant,
      },
      {
        livreur_id: d.livreurId,
        restaurant_id: d.restaurantId,
        statut: { $in: ['demandee', 'acceptee'] },
      },
    );
  }

  async changerStatutCollaboration(
    c: Acces,
    id: string,
    statut: StatutCollaboration,
    motif?: string,
  ) {
    await collaborations(c).modifier(
      { _id: id },
      { $set: { statut, motif: motif ?? null, modifie_le: new Date() } },
    );
  }

  async collaborationsDuLivreur(livreurId: string) {
    return this.versCollaborations(
      await collaborations(this.base.acces).trouver(
        { livreur_id: livreurId },
        { sort: { cree_le: -1, _id: 1 } },
      ),
    );
  }

  async collaborationsDuRestaurant(restaurantId: string, statut?: StatutCollaboration) {
    return this.versCollaborations(
      await collaborations(this.base.acces).trouver(
        { restaurant_id: restaurantId, ...(statut ? { statut } : {}) },
        { sort: { cree_le: -1, _id: 1 } },
      ),
    );
  }

  // ---- Courses ----

  private async uneCourse(filtre: Filter<DocCourse>, a: Acces, verrou: boolean) {
    const doc = verrou ? await courses(a).verrouiller(filtre) : await courses(a).un(filtre);
    return doc ? (await this.versCourses([doc], a))[0]! : null;
  }

  lireCourse(id: string, a: Acces = this.base.acces, verrou = false) {
    return this.uneCourse({ _id: id }, a, verrou);
  }

  lireCourseParCommande(commandeId: string, a: Acces = this.base.acces, verrou = false) {
    return this.uneCourse({ commande_id: commandeId }, a, verrou);
  }

  /** Insère la course `a_attribuer` de la commande ; `false` si elle existe déjà. */
  insererCourse(
    c: Acces,
    d: Pick<
      Course,
      | 'id'
      | 'commandeId'
      | 'restaurantId'
      | 'clientId'
      | 'modePaiement'
      | 'fraisLivraison'
      | 'aEncaisser'
      | 'codeChiffre'
      | 'articles'
    > & { livraison?: AdresseLivraison },
  ): Promise<boolean> {
    const maintenant = new Date();
    return courses(c).insererSiAbsent(
      {
        _id: d.id,
        commande_id: d.commandeId,
        restaurant_id: d.restaurantId,
        client_id: d.clientId,
        livreur_id: null,
        statut: 'a_attribuer',
        mode_paiement: d.modePaiement,
        frais_livraison: d.fraisLivraison,
        a_encaisser: d.aEncaisser,
        especes_encaissees: null,
        livraison: d.livraison ? enJson(d.livraison) : null,
        code_chiffre: d.codeChiffre,
        essais_code: 0,
        livreur_lat: null,
        livreur_lng: null,
        livreur_position_le: null,
        prete_vers: null,
        plat_pret: false,
        plat_remis_le: null,
        livree_le: null,
        non_remise_le: null,
        gain_retire: false,
        articles: d.articles ?? [],
        gain_especes: null,
        gain_a_verser: null,
        versement: null,
        versement_le: null,
        historique: [
          {
            ancien: null,
            nouveau: 'a_attribuer',
            livreur_id: null,
            par_utilisateur_id: null,
            note: null,
            le: maintenant,
          },
        ],
        cree_le: maintenant,
        modifie_le: maintenant,
      },
      { commande_id: d.commandeId },
    );
  }

  async changerStatutCourse(
    c: Acces,
    id: string,
    statut: StatutCourse,
    champs: { livreurId?: string | null; especesEncaissees?: number } = {},
  ) {
    const maintenant = new Date();
    await courses(c).modifier(
      { _id: id },
      {
        $set: {
          statut,
          ...('livreurId' in champs ? { livreur_id: champs.livreurId ?? null } : {}),
          ...(champs.especesEncaissees !== undefined
            ? { especes_encaissees: champs.especesEncaissees }
            : {}),
          // Livreur parti sans le plat : le suivant devra confirmer à son tour.
          ...(statut === 'a_attribuer' ? { plat_remis_le: null } : {}),
          ...(statut === 'livree' ? { livree_le: maintenant } : {}),
          ...(statut === 'non_remise' ? { non_remise_le: maintenant } : {}),
          ...(statut === 'recuperee' ? {} : SANS_POSITION),
          modifie_le: maintenant,
        },
      },
    );
  }

  // ---- Gains versés par la plateforme ----

  async majGain(
    c: Acces,
    id: string,
    g: {
      versement: StatutVersement;
      versementLe?: Date | null;
      especes?: number;
      aVerser?: number;
    },
  ) {
    await courses(c).modifier(
      { _id: id },
      {
        $set: {
          versement: g.versement,
          ...(g.versementLe !== undefined ? { versement_le: g.versementLe } : {}),
          ...(g.especes !== undefined ? { gain_especes: g.especes } : {}),
          ...(g.aVerser !== undefined ? { gain_a_verser: g.aVerser } : {}),
          modifie_le: new Date(),
        },
      },
    );
  }

  /** Une réclamation du client attend encore la décision de l'admin. */
  async reclamationOuverte(c: Acces, courseId: string): Promise<boolean> {
    return (
      (await c
        .col<DocReclamation>('reclamations')
        .un({ course_id: courseId, statut: 'ouverte' })) !== null
    );
  }

  /** Courses dont le gain retenu est arrivé à échéance. */
  async gainsEchus(maintenant: Date, limite = 50): Promise<string[]> {
    const docs = await courses(this.base.acces).trouver(
      { versement: 'retenu', versement_le: { $lte: maintenant } },
      { sort: { versement_le: 1 }, limit: limite, projection: { _id: 1 } },
    );
    return docs.map((d) => d._id);
  }

  /** Réponse de Paiements ; sans effet sur un gain déjà versé. */
  async suivreVersement(c: Acces, courseId: string, versement: 'verse' | 'bloque') {
    await courses(c).modifier(
      { _id: courseId, versement: { $in: ['en_cours', 'bloque'] } },
      { $set: { versement, modifie_le: new Date() } },
    );
  }

  async majInfosLivraison(id: string, infos: { livraison: AdresseLivraison; aEncaisser: number }) {
    await courses(this.base.acces).modifier(
      { _id: id, statut: { $nin: ['livree', 'annulee', 'non_remise'] } },
      {
        $set: {
          livraison: enJson(infos.livraison),
          a_encaisser: infos.aEncaisser,
          modifie_le: new Date(),
        },
      },
    );
  }

  async majAEncaisser(c: Acces, id: string, aEncaisser: number) {
    await courses(c).modifier({ _id: id }, { $set: { a_encaisser: aEncaisser } });
  }

  /** Suit la cuisine : heure où le plat doit être prêt, puis plat prêt. */
  async majPreparation(c: Acces, commandeId: string, p: { preteVers: Date; platPret?: boolean }) {
    return courses(c).modifier(
      { commande_id: commandeId },
      {
        $set: {
          prete_vers: p.preteVers,
          ...(p.platPret ? { plat_pret: true } : {}),
          modifie_le: new Date(),
        },
      },
    );
  }

  async marquerPlatRemis(c: Acces, id: string, le: Date) {
    await courses(c).modifier({ _id: id }, { $set: { plat_remis_le: le, modifie_le: le } });
  }

  /** Remplace la position du livreur ; `false` si la course n'est plus à lui ou plus en cours. */
  async majPositionLivreur(id: string, livreurId: string, p: { lat: number; lng: number }) {
    const n = await courses(this.base.acces).modifier(
      { _id: id, livreur_id: livreurId, statut: { $in: ['acceptee', 'recuperee'] } },
      { $set: { livreur_lat: p.lat, livreur_lng: p.lng, livreur_position_le: new Date() } },
    );
    return n > 0;
  }

  async compterEssaiCode(c: Acces, id: string) {
    await courses(c).modifier({ _id: id }, { $inc: { essais_code: 1 } });
  }

  async reinitialiserEssais(c: Acces, id: string) {
    await courses(c).modifier({ _id: id }, { $set: { essais_code: 0, modifie_le: new Date() } });
  }

  async historiser(
    c: Acces,
    courseId: string,
    ancien: StatutCourse,
    nouveau: StatutCourse,
    livreurId: string | undefined,
    parUtilisateurId: string | undefined,
    note?: string,
  ) {
    await courses(c).modifier(
      { _id: courseId },
      {
        $push: {
          historique: {
            ancien,
            nouveau,
            livreur_id: livreurId ?? null,
            par_utilisateur_id: parUtilisateurId ?? null,
            note: note ?? null,
            le: new Date(),
          },
        },
      },
    );
  }

  /** Les courses que le livreur tient d'abord, puis les plus récentes. */
  async coursesDuLivreur(livreurId: string, filtres: { restaurantId?: string; enCours?: boolean }) {
    const lire = (statut: Filter<DocCourse>['statut'], limit: number) =>
      courses(this.base.acces).trouver(
        {
          livreur_id: livreurId,
          ...(filtres.restaurantId ? { restaurant_id: filtres.restaurantId } : {}),
          statut,
        },
        { sort: { cree_le: -1, _id: 1 }, limit },
      );
    const max = 200;
    const docs = filtres.enCours === false ? [] : await lire({ $in: EN_COURS }, max);
    if (filtres.enCours !== true && docs.length < max) {
      docs.push(...(await lire({ $nin: EN_COURS }, max - docs.length)));
    }
    return this.versCourses(docs);
  }

  /** Courses proposées à ce livreur pour ce restaurant (à remettre `a_attribuer` à la fin d'une collaboration). */
  async coursesProposees(c: Acces, livreurId: string, restaurantId: string) {
    const docs = await courses(c).trouver({
      livreur_id: livreurId,
      restaurant_id: restaurantId,
      statut: 'proposee',
    });
    return this.versCourses(docs, c);
  }

  /** Gain compté : course livrée ou non remise, sauf si l'admin l'a retiré. */
  async gains(livreurId: string, debut: Date, fin: Date) {
    const lignes = await courses(this.base.acces).agreger<{
      _id: string;
      courses: number;
      gains: number;
      especes: number;
      a_remettre: number;
      verse: number;
      en_attente: number;
    }>([
      { $match: { livreur_id: livreurId, ...finiesEntre(debut, fin) } },
      {
        $group: {
          _id: '$restaurant_id',
          courses: { $sum: 1 },
          gains: GAIN,
          especes: ESPECES,
          a_remettre: A_REMETTRE,
          verse: verseSi('verse'),
          en_attente: verseSi('retenu', 'en_cours', 'bloque'),
        },
      },
      { $sort: { gains: -1, _id: 1 } },
    ]);
    const noms = await this.noms(
      this.base.acces,
      lignes.map((l) => l._id),
    );
    return lignes.map((l) => ({
      restaurantId: l._id,
      ...(noms.has(l._id) ? { restaurantNom: noms.get(l._id)! } : {}),
      courses: l.courses,
      gains: l.gains,
      especes: l.especes,
      especesARemettre: l.a_remettre,
      verse: l.verse,
      enAttente: l.en_attente,
    }));
  }

  /** Ce que le restaurant doit à chaque livreur sur la période, même s'il ne livre plus pour lui. */
  async gainsDuRestaurant(restaurantId: string, debut: Date, fin: Date) {
    const lignes = await courses(this.base.acces).agreger<{
      _id: string;
      courses: number;
      non_remises: number;
      gains: number;
      especes: number;
      a_remettre: number;
    }>([
      {
        $match: {
          restaurant_id: restaurantId,
          livreur_id: { $ne: null },
          ...finiesEntre(debut, fin),
        },
      },
      {
        $group: {
          _id: '$livreur_id',
          courses: { $sum: 1 },
          non_remises: { $sum: { $cond: [{ $eq: ['$statut', 'non_remise'] }, 1, 0] } },
          gains: GAIN,
          especes: ESPECES,
          a_remettre: A_REMETTRE,
        },
      },
    ]);
    const parId = await this.livreursParId(
      this.base.acces,
      lignes.map((l) => l._id),
    );
    return lignes
      .map((l) => ({ ...l, nom: parId.get(l._id)?.nom ?? '' }))
      .sort(parNom)
      .map((l) => ({
        livreurId: l._id,
        livreurNom: l.nom,
        ...(parId.get(l._id)?.telephone ? { livreurTelephone: parId.get(l._id)!.telephone } : {}),
        courses: l.courses,
        nonRemises: l.non_remises,
        gains: l.gains,
        especesEncaissees: l.especes,
        especesARemettre: l.a_remettre,
      }));
  }

  // ---- Événements reçus ----

  /**
   * Compte supprimé. Client : ses courses gardent le quartier, sans adresse, téléphone ni position.
   * Livreur : identité, photo, papiers, zones et positions effacés, rattachements terminés ; ses
   * courses et ses gains restent, sans nom.
   */
  async anonymiserUtilisateur(c: Acces, id: string): Promise<void> {
    const maintenant = new Date();
    await courses(c).modifierTous({ client_id: id, livraison: { $ne: null } }, [
      {
        $set: {
          livraison: {
            // Remplacé en entier : un simple `$set` garderait les autres champs de l'adresse.
            $mergeObjects: [{ quartier: '$livraison.quartier', adresse: '', telephone: '' }],
          },
          modifie_le: maintenant,
        },
      },
    ]);
    await courses(c).modifierTous(
      { $or: [{ client_id: id }, { livreur_id: id }] },
      { $set: SANS_POSITION },
    );
    await collaborations(c).modifierTous(
      { livreur_id: id, statut: { $in: ['demandee', 'acceptee'] } },
      { $set: { statut: 'terminee' } },
    );
    await collaborations(c).modifierTous(
      { livreur_id: id },
      { $set: { message: null, modifie_le: maintenant } },
    );
    await livreurs(c).modifier(
      { _id: id },
      {
        $set: {
          nom: 'Compte supprimé',
          telephone: '',
          statut: 'suspendu',
          disponible: false,
          moyen: null,
          piece_identite_url: null,
          photo_url: null,
          zones: [],
          dossier: {},
          motif: null,
          modifie_le: maintenant,
        },
      },
    );
  }
}
