import { randomUUID } from 'node:crypto';
import { Inject, Injectable } from '@nestjs/common';
import { enJson, marquerTraite, type Acces, type Document, type Filter } from '@resto/base-mongo';
import { PRIX_RESERVATION_MIN, type Evenement, type Page, type TypeTable } from '@resto/contracts';
import {
  ErreurMetier,
  introuvable,
  nonProprietaire,
  platIntrouvable,
  validation,
} from '../commun/erreurs.js';
import { estAdmin, exiger, type Identite } from '../commun/identite.js';
import { Base } from '../db/base.js';
import {
  RESTAURANT_VIDE,
  type DocCuisine,
  type DocImage,
  type DocPlat,
  type DocQuartier,
  type DocRestaurant,
  type DocVideo,
} from '../db/collections.js';
import { estOuvert, jourPrecedent, momentLocal, type Plage } from '../domaine/horaires.js';
import {
  normaliser,
  quartierLibre,
  ressemblance,
  SEUIL_RESSEMBLANCE,
} from '../domaine/recherche.js';
import {
  validerPlat,
  validerRestaurant,
  type SaisiePlat,
  type SaisieRestaurant,
} from '../domaine/validation.js';
import {
  DECISIONS,
  motifRequis,
  transitionRestaurantPermise,
  type Decision,
} from '../domaine/statuts.js';
import { effacerImages, effacerVideos } from '../medias/effacer.js';
import { rangement, StockageMedias } from '../medias/stockage.js';
import { ajouterEvenement } from './outbox.js';

export const HORLOGE = Symbol('HORLOGE');
export interface Horloge {
  maintenant(): Date;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const estUuid = (v: unknown): v is string => typeof v === 'string' && UUID.test(v);

// ---------- Documents et représentation API ----------

/** Restaurant et prix moyen de ses plats, calculé à la lecture. */
type LigneRestaurant = DocRestaurant & { prix_moyen: number | null };

/** Objet sans les clés `null` (les champs vides n'apparaissent pas dans la réponse). */
function sansNuls<T extends Record<string, unknown>>(o: T): Partial<T> {
  return Object.fromEntries(
    Object.entries(o).filter(([, v]) => v !== null && v !== undefined),
  ) as Partial<T>;
}

/** Objet sans les clés `undefined` (champs non fournis, à ne pas modifier). */
const fournis = (o: Record<string, unknown>) =>
  Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined));

/** Un morceau en base64 (683 Kio) tient dans un message NATS (1 Mio au plus). */
const MORCEAU_IMAGE = 512 * 1024;

const restaurants = (a: Acces) => a.col<DocRestaurant>('restaurants');
const plats = (a: Acces) => a.col<DocPlat>('plats');
const videos = (a: Acces) => a.col<DocVideo>('videos');
const cuisines = (a: Acces) => a.col<DocCuisine>('cuisines');
const quartiers = (a: Acces) => a.col<DocQuartier>('quartiers');

/** Ajoute `prix_moyen` : moyenne des plats disponibles de la catégorie « plat », ou `null`. */
const PRIX_MOYEN: Document[] = [
  {
    $lookup: {
      from: 'plats',
      localField: '_id',
      foreignField: 'restaurant_id',
      pipeline: [
        { $match: { supprime_le: null, disponible: true, categorie: 'plat' } },
        { $group: { _id: null, moyenne: { $avg: '$prix' } } },
      ],
      as: 'prix',
    },
  },
  { $set: { prix_moyen: { $ifNull: [{ $floor: { $first: '$prix.moyenne' } }, null] } } },
  { $unset: 'prix' },
];

const lireRestaurants = (a: Acces, filtre: Filter<DocRestaurant>, ...etapes: Document[]) =>
  restaurants(a).agreger<LigneRestaurant>([{ $match: filtre }, ...etapes, ...PRIX_MOYEN]);

const PAR_ANCIENNETE: Document = { $sort: { cree_le: 1, _id: 1 } };

/** Restaurant ouvert à cet instant : même règle que `plageCouvre` ; des `HH:MM` se comparent tels quels. */
function ouvertA(date: Date): Document {
  const { jour, minutes } = momentLocal(date);
  const deux = (n: number) => String(n).padStart(2, '0');
  const heure = `${deux(Math.floor(minutes / 60))}:${deux(minutes % 60)}`;
  const commencee = { $lte: ['$$h.ouverture', heure] };
  const pasFinie = { $gt: ['$$h.fermeture', heure] };
  const finitLeLendemain = { $gte: ['$$h.ouverture', '$$h.fermeture'] };
  return {
    $anyElementTrue: {
      $map: {
        input: '$horaires',
        as: 'h',
        in: {
          $or: [
            {
              $and: [{ $eq: ['$$h.jour', jour] }, commencee, { $or: [finitLeLendemain, pasFinie] }],
            },
            { $and: [{ $eq: ['$$h.jour', jourPrecedent(jour)] }, finitLeLendemain, pasFinie] },
          ],
        },
      },
    },
  };
}

const CATEGORIES = ['entree', 'plat', 'grillades', 'dessert', 'boisson'];

const trierHoraires = (h: Plage[]) =>
  h
    .map(({ jour, ouverture, fermeture }) => ({ jour, ouverture, fermeture }))
    .sort((a, b) => a.jour - b.jour || a.ouverture.localeCompare(b.ouverture));

/** Champs du document à écrire pour une saisie : seulement ceux qui sont fournis. */
function champsRestaurant(s: SaisieRestaurant): Partial<DocRestaurant> {
  const sv = s.services ?? {};
  const champs: Partial<Record<keyof DocRestaurant, unknown>> = {
    nom: s.nom,
    nom_normalise: s.nom && normaliser(s.nom),
    description: s.description,
    adresse: s.adresse,
    quartier: s.quartier,
    telephone: s.telephone,
    cuisines: s.cuisines && [...s.cuisines].sort(),
    horaires: s.horaires && trierHoraires(s.horaires),
    photos: s.photos,
    position_lat: s.position?.lat,
    position_lng: s.position?.lng,
    livraison: sv.livraison,
    emporter: sv.emporter,
    reservation: sv.reservation,
    frais_livraison: sv.fraisLivraison,
    zone_livraison: sv.zoneLivraison,
    places_par_creneau: sv.placesParCreneau,
    duree_creneau_minutes: sv.dureeCreneauMinutes,
    delai_preparation_minutes: sv.delaiPreparationMinutes,
    types_table: sv.typesTable && enJson(sv.typesTable),
    tranches_reservation: sv.tranchesReservation && enJson(sv.tranchesReservation),
    logo_url: s.logoUrl,
    whatsapp: s.whatsapp,
    email_contact: s.email,
    responsable_nom: s.responsable?.nom,
    responsable_fonction: s.responsable?.fonction,
    responsable_cni: s.responsable?.numeroCni,
    niu: s.infosLegales?.niu,
    rccm: s.infosLegales?.rccm,
    // Les trois champs vont ensemble ; `null` les efface.
    ...(s.encaissement !== undefined && {
      momo_operateur: s.encaissement?.operateur ?? null,
      momo_numero: s.encaissement?.numero ?? null,
      momo_titulaire: s.encaissement?.titulaire ?? null,
    }),
  };
  return fournis(champs) as Partial<DocRestaurant>;
}

function champsPlat(p: SaisiePlat): Partial<DocPlat> {
  return fournis({
    nom: p.nom,
    nom_normalise: p.nom && normaliser(p.nom),
    description: p.description,
    categorie: p.categorie,
    prix: p.prix,
    photo_url: p.photoUrl,
    disponible: p.disponible,
  }) as Partial<DocPlat>;
}

/** Types de table du restaurant ; à défaut, « Standard » au prix minimum, avec l'id du restaurant. */
function typesTable(l: LigneRestaurant): TypeTable[] {
  if (l.types_table.length) return l.types_table;
  if (l.places_par_creneau <= 0) return [];
  return [{ id: l._id, nom: 'Standard', prix: PRIX_RESERVATION_MIN, places: l.places_par_creneau }];
}

export function services(l: LigneRestaurant) {
  return {
    livraison: l.livraison,
    emporter: l.emporter,
    reservation: l.reservation,
    fraisLivraison: l.frais_livraison,
    zoneLivraison: l.zone_livraison,
    placesParCreneau: l.places_par_creneau,
    dureeCreneauMinutes: l.duree_creneau_minutes,
    typesTable: typesTable(l),
    tranchesReservation: l.tranches_reservation,
    delaiPreparationMinutes: l.delai_preparation_minutes,
  };
}

function resume(l: LigneRestaurant, maintenant: Date) {
  return {
    id: l._id,
    nom: l.nom,
    quartier: l.quartier,
    cuisines: l.cuisines,
    ...(l.photos[0] ? { photoUrl: l.photos[0] } : {}),
    ...(l.prix_moyen !== null ? { prixMoyen: l.prix_moyen } : {}),
    // Sans avis publié, pas de note (0 laisserait croire à une mauvaise note).
    ...(l.nombre_avis > 0 && l.note_moyenne !== null ? { noteMoyenne: l.note_moyenne } : {}),
    nombreAvis: l.nombre_avis,
    ouvertMaintenant: estOuvert(l.horaires, maintenant),
    services: services(l),
    ...(l.position_lat !== null && l.position_lng !== null
      ? { position: { lat: l.position_lat, lng: l.position_lng } }
      : {}),
  };
}

/**
 * Fiche complète. `prive` (propriétaire ou admin) ajoute le responsable, les papiers et le compte
 * d'encaissement, jamais montrés aux clients.
 */
function complet(l: LigneRestaurant, maintenant: Date, prive = false) {
  const responsable = sansNuls({
    nom: l.responsable_nom,
    fonction: l.responsable_fonction,
    numeroCni: l.responsable_cni,
  });
  const infosLegales = sansNuls({ niu: l.niu, rccm: l.rccm });
  return {
    ...(l.logo_url ? { logoUrl: l.logo_url } : {}),
    ...(l.whatsapp ? { whatsapp: l.whatsapp } : {}),
    ...(l.email_contact ? { email: l.email_contact } : {}),
    ...(prive && {
      responsable,
      infosLegales,
      ...(l.momo_operateur && l.momo_numero
        ? {
            encaissement: {
              operateur: l.momo_operateur,
              numero: l.momo_numero,
              titulaire: l.momo_titulaire ?? '',
            },
          }
        : {}),
    }),
    ...resume(l, maintenant),
    description: l.description ?? undefined,
    adresse: l.adresse,
    telephone: l.telephone,
    photos: l.photos,
    ...(l.video_id ? { videoUrl: `/api/v1/videos/${l.video_id}` } : {}),
    horaires: l.horaires,
    statut: l.statut,
    proprietaireId: l.proprietaire_id,
  };
}

export function plat(l: DocPlat) {
  return {
    id: l._id,
    restaurantId: l.restaurant_id,
    nom: l.nom,
    ...(l.description ? { description: l.description } : {}),
    categorie: l.categorie,
    prix: l.prix,
    ...(l.photo_url ? { photoUrl: l.photo_url } : {}),
    disponible: l.disponible,
  };
}

// ---------- Paramètres de requête ----------

export interface FiltresListe {
  quartier?: string;
  cuisine?: string;
  prixMax?: number;
  livraison?: boolean;
  ouvertMaintenant?: boolean;
  page: number;
  taillePage: number;
}

type Requete = Record<string, unknown>;

export function lireFiltres(q: Requete): FiltresListe & { q?: string } {
  const erreurs: Record<string, string> = {};
  const texte = (c: string) => (typeof q[c] === 'string' && q[c] ? (q[c] as string) : undefined);
  const booleen = (c: string) => {
    if (q[c] === undefined) return undefined;
    if (q[c] === 'true') return true;
    if (q[c] === 'false') return false;
    erreurs[c] = 'BOOLEEN_ATTENDU';
    return undefined;
  };
  const entier = (c: string, min: number, max: number, defaut?: number) => {
    if (q[c] === undefined) return defaut;
    const n = Number(q[c]);
    if (!/^\d+$/.test(String(q[c])) || n < min || n > max) {
      erreurs[c] = 'ENTIER_ATTENDU';
      return defaut;
    }
    return n;
  };
  const f = {
    quartier: texte('quartier'),
    cuisine: texte('cuisine'),
    prixMax: entier('prixMax', 0, Number.MAX_SAFE_INTEGER),
    livraison: booleen('livraison'),
    ouvertMaintenant: booleen('ouvertMaintenant'),
    page: entier('page', 1, 100_000, 1)!,
    taillePage: entier('taillePage', 1, 50, 20)!,
    q: typeof q.q === 'string' ? q.q.trim() : undefined,
  };
  if (Object.keys(erreurs).length) throw validation(erreurs);
  return f;
}

// ---------- Service ----------

@Injectable()
export class RestaurantsService {
  constructor(
    @Inject(Base) private readonly base: Base,
    @Inject(HORLOGE) private readonly horloge: Horloge,
    @Inject(StockageMedias) private readonly stockage: StockageMedias,
  ) {}

  private maintenant() {
    return this.horloge.maintenant();
  }

  /**
   * Un type de cuisine ajouté par un restaurateur n'est public qu'une fois porté par un restaurant
   * validé ; avant, seuls son auteur, les restaurants qui l'utilisent et l'admin le voient.
   * Même règle pour un quartier écrit à la main : son nom lui sert de code.
   */
  async categories(moi: Identite) {
    const a = this.base.acces;
    const qui = estUuid(moi.utilisateurId) ? moi.utilisateurId : undefined;
    const visibles = async (): Promise<Filter<DocCuisine>> => {
      if (estAdmin(moi)) return {};
      const portees = await restaurants(a).agreger<{ _id: string }>([
        { $match: { $or: [{ statut: 'valide' }, ...(qui ? [{ proprietaire_id: qui }] : [])] } },
        { $unwind: '$cuisines' },
        { $group: { _id: '$cuisines' } },
      ]);
      return {
        $or: [
          { cree_par: null },
          ...(qui ? [{ cree_par: qui }] : []),
          { _id: { $in: portees.map((c) => c._id) } },
        ],
      };
    };
    const tri = { sort: { ordre: 1, _id: 1 } } as const;
    const [q, c] = await Promise.all([
      quartiers(a).trouver({}, tri),
      cuisines(a).trouver(await visibles(), tri),
    ]);
    const map = (r: DocQuartier) => ({
      code: r._id,
      libelle: { fr: r.libelle_fr, en: r.libelle_en },
    });
    const libres = await this.quartiersLibres(
      a,
      q,
      estAdmin(moi)
        ? {}
        : { $or: [{ statut: 'valide' }, ...(qui ? [{ proprietaire_id: qui }] : [])] },
    );
    return {
      quartiers: [...q.map(map), ...libres.map((x) => ({ code: x, libelle: { fr: x, en: x } }))],
      cuisines: c.map(map),
    };
  }

  /** Restaurants validés, filtrés et paginés. */
  async lister(f: FiltresListe): Promise<Page<ReturnType<typeof resume>>> {
    const maintenant = this.maintenant();
    const ouvert = ouvertA(maintenant);
    const parPrix = f.prixMax !== undefined;
    const page: Document[] = [
      { $sort: { nom_normalise: 1, _id: 1 } },
      { $skip: (f.page - 1) * f.taillePage },
      { $limit: f.taillePage },
    ];
    const [r] = await restaurants(this.base.acces).agreger<{
      elements: LigneRestaurant[];
      total: { n: number }[];
    }>([
      {
        $match: {
          statut: 'valide',
          ...(f.quartier ? { quartier: f.quartier } : {}),
          ...(f.cuisine ? { cuisines: f.cuisine } : {}),
          ...(f.livraison !== undefined ? { livraison: f.livraison } : {}),
          ...(f.ouvertMaintenant !== undefined
            ? { $expr: f.ouvertMaintenant ? ouvert : { $not: [ouvert] } }
            : {}),
        },
      },
      // Le prix moyen n'est calculé pour tous les restaurants que s'il sert de filtre.
      ...(parPrix ? [...PRIX_MOYEN, { $match: { prix_moyen: { $lte: f.prixMax } } }] : []),
      {
        $facet: {
          elements: parPrix ? page : [...page, ...PRIX_MOYEN],
          total: [{ $count: 'n' }],
        },
      },
    ]);
    return {
      elements: r!.elements.map((x) => resume(x, maintenant)),
      page: f.page,
      taillePage: f.taillePage,
      total: r!.total[0]?.n ?? 0,
    };
  }

  private async ligne(id: string, a: Acces = this.base.acces): Promise<LigneRestaurant> {
    if (!estUuid(id)) throw introuvable();
    const [l] = await lireRestaurants(a, { _id: id });
    if (!l) throw introuvable();
    return l;
  }

  /** Réserve le restaurant jusqu'à la fin de la transaction : deux modifications passent l'une après l'autre. */
  private async verrouiller(id: string, tx: Acces): Promise<DocRestaurant> {
    const l = estUuid(id) ? await restaurants(tx).verrouiller({ _id: id }) : null;
    if (!l) throw introuvable();
    return l;
  }

  private peutGerer(l: DocRestaurant, moi: Identite) {
    return estAdmin(moi) || (!!moi.utilisateurId && l.proprietaire_id === moi.utilisateurId);
  }

  /** Propriétaire ou admin, sinon 403 (404 si le restaurant n'existe pas). */
  private async ligneGeree(id: string, moi: Identite, tx?: Acces): Promise<DocRestaurant> {
    exiger(moi);
    const l = tx ? await this.verrouiller(id, tx) : await this.ligne(id);
    if (!this.peutGerer(l, moi)) throw nonProprietaire();
    return l;
  }

  /** Fiche avec la carte. Un restaurant non validé n'est visible que de son propriétaire et de l'admin. */
  async lire(id: string, moi: Identite) {
    const l = await this.ligne(id);
    if (l.statut !== 'valide' && !this.peutGerer(l, moi)) throw introuvable();
    const carte = await plats(this.base.acces).trouver({ restaurant_id: id, supprime_le: null });
    const rang = (p: DocPlat) => CATEGORIES.indexOf(p.categorie);
    carte.sort((a, b) => rang(a) - rang(b) || a.nom.localeCompare(b.nom, 'fr'));
    return { ...complet(l, this.maintenant(), this.peutGerer(l, moi)), carte: carte.map(plat) };
  }

  async mesRestaurants(moi: Identite) {
    const id = exiger(moi, 'restaurateur');
    const rows = await lireRestaurants(this.base.acces, { proprietaire_id: id }, PAR_ANCIENNETE);
    const maintenant = this.maintenant();
    return rows.map((r) => complet(r, maintenant, true));
  }

  async listerAdmin(moi: Identite, statut: unknown) {
    exiger(moi, 'admin');
    const statuts = ['en_attente', 'valide', 'suspendu', 'refuse'];
    if (statut !== undefined && !statuts.includes(statut as string))
      throw validation({ statut: 'VALEUR_NON_PERMISE' });
    const filtre = statut === undefined ? {} : { statut: statut as DocRestaurant['statut'] };
    const rows = await lireRestaurants(this.base.acces, filtre, PAR_ANCIENNETE);
    const maintenant = this.maintenant();
    return rows.map((r) => complet(r, maintenant, true));
  }

  /** Quartiers écrits à la main (option « Autre ») que portent les restaurants du filtre. */
  private async quartiersLibres(a: Acces, connus: DocQuartier[], filtre: Filter<DocRestaurant>) {
    const portes = await restaurants(a).agreger<{ _id: string }>([
      { $match: filtre },
      { $group: { _id: '$quartier' } },
      { $sort: { _id: 1 } },
    ]);
    const codes = new Set(connus.map((q) => q._id));
    return portes.map((q) => q._id).filter((q) => q && !codes.has(q));
  }

  /**
   * Remplace le quartier et la zone par leur code. Un quartier absent de la liste est gardé tel
   * qu'il est écrit ; s'il existe déjà sous une autre graphie, c'est l'existant qui est pris.
   */
  private async verifierCategories(tx: Acces, s: SaisieRestaurant) {
    const erreurs: Record<string, string> = {};
    const zone = s.services?.zoneLivraison;
    if (s.quartier || zone?.length) {
      const connus = await quartiers(tx).trouver({});
      const libres = await this.quartiersLibres(tx, connus, {});
      const existant = (texte: string) => {
        const n = normaliser(texte.trim().replace(/\s+/g, ' '));
        return (
          connus.find((q) => [q._id, q.libelle_fr, q.libelle_en].some((x) => normaliser(x) === n))
            ?._id ?? libres.find((q) => normaliser(q) === n)
        );
      };
      if (s.quartier) {
        const quartier = existant(s.quartier) ?? quartierLibre(s.quartier);
        if (quartier) s.quartier = quartier;
        else erreurs.quartier = 'FORMAT_INVALIDE';
      }
      if (zone?.length) {
        const codes = zone.map(
          (z) =>
            existant(z) ??
            (s.quartier && normaliser(quartierLibre(z) ?? '') === normaliser(s.quartier)
              ? s.quartier
              : undefined),
        );
        if (codes.includes(undefined)) erreurs['services.zoneLivraison'] = 'CODE_INCONNU';
        else s.services!.zoneLivraison = [...new Set(codes as string[])];
      }
    }
    if (
      s.cuisines?.length &&
      (await cuisines(tx).compter({ _id: { $in: s.cuisines } })) !== s.cuisines.length
    )
      erreurs.cuisines = 'CODE_INCONNU';
    if (Object.keys(erreurs).length) throw validation(erreurs);
  }

  /**
   * Associe la vidéo au restaurant (envoyée par la personne ou par le propriétaire), puis efface
   * l'ancienne si plus aucune fiche ne la montre.
   */
  private async ecrireVideo(
    tx: Acces,
    id: string,
    s: SaisieRestaurant,
    moi: Identite,
    avant?: DocRestaurant,
  ) {
    const ancienne = avant?.video_id ?? null;
    if (s.videoId === undefined || s.videoId === ancienne) return;
    if (s.videoId) {
      // Verrouillée : elle ne peut pas être effacée pendant qu'une fiche la prend.
      const video = await videos(tx).verrouiller({
        _id: s.videoId,
        proprietaire_id: { $in: [moi.utilisateurId, avant?.proprietaire_id].filter(estUuid) },
      });
      if (!video) throw validation({ videoUrl: 'VIDEO_INCONNUE' });
    }
    await restaurants(tx).modifier(
      { _id: id },
      { $set: { video_id: s.videoId, modifie_le: new Date() } },
    );
    if (ancienne && !(await restaurants(tx).un({ video_id: ancienne })))
      await effacerVideos(tx, { _id: ancienne });
  }

  /** Inscription par un restaurateur : statut en_attente, événement `soumis`. */
  async inscrire(moi: Identite, corps: unknown) {
    const proprietaireId = exiger(moi, 'restaurateur');
    const r = validerRestaurant(corps, true);
    if (!r.ok) throw validation(r.erreurs);
    const s = r.valeur;
    const id = randomUUID();
    await this.base.transaction(async (c) => {
      await this.verifierCategories(c, s);
      const maintenant = new Date();
      await restaurants(c).inserer({
        ...RESTAURANT_VIDE,
        ...champsRestaurant(s),
        _id: id,
        proprietaire_id: proprietaireId,
        cree_le: maintenant,
        modifie_le: maintenant,
      } as DocRestaurant);
      await this.ecrireVideo(c, id, s, moi);
      await ajouterEvenement(c, 'restaurants.restaurant.soumis', {
        restaurantId: id,
        proprietaireId,
        nom: s.nom!,
      });
    });
    return complet(await this.ligne(id), this.maintenant(), true);
  }

  /**
   * Modification partielle par le propriétaire ou l'admin. Les listes (cuisines, photos, horaires,
   * zoneLivraison) sont remplacées en entier. Un restaurant `refuse` modifié par son propriétaire
   * repasse `en_attente` et republie `soumis`.
   */
  async modifier(id: string, moi: Identite, corps: unknown) {
    const r = validerRestaurant(corps, false);
    await this.base.transaction(async (c) => {
      const avant = await this.ligneGeree(id, moi, c);
      if (!r.ok) throw validation(r.erreurs);
      const s = r.valeur;
      await this.verifierCategories(c, s);

      const resoumis = avant.statut === 'refuse' && avant.proprietaire_id === moi.utilisateurId;
      await restaurants(c).modifier(
        { _id: id },
        {
          $set: {
            ...champsRestaurant(s),
            ...(resoumis ? { statut: 'en_attente' as const, motif_statut: null } : {}),
            modifie_le: new Date(),
          },
        },
      );
      await this.ecrireVideo(c, id, s, moi, avant);

      const apres = (await restaurants(c).un({ _id: id }))!;
      if (resoumis)
        await ajouterEvenement(c, 'restaurants.restaurant.soumis', {
          restaurantId: id,
          proprietaireId: apres.proprietaire_id,
          nom: apres.nom,
        });
      const champsServices = ['livraison', 'emporter', 'reservation', 'frais_livraison'] as const;
      if (champsServices.some((k) => avant[k] !== apres[k]))
        await ajouterEvenement(c, 'restaurants.services.modifies', {
          restaurantId: id,
          livraison: apres.livraison,
          emporter: apres.emporter,
          reservation: apres.reservation,
          fraisLivraison: apres.frais_livraison,
        });
    });
    return complet(await this.ligne(id), this.maintenant(), true);
  }

  /** Décision de l'admin : en_attente → valide | refuse ; valide ↔ suspendu. */
  async decider(id: string, moi: Identite, corps: unknown) {
    const adminId = exiger(moi, 'admin');
    const b = (typeof corps === 'object' && corps !== null ? corps : {}) as Record<string, unknown>;
    const decision = b.decision as Decision;
    if (!DECISIONS.includes(decision)) throw validation({ decision: 'VALEUR_NON_PERMISE' });
    const motif = typeof b.motif === 'string' ? b.motif.trim() : '';
    if (motifRequis(decision) && !motif) throw new ErreurMetier('MOTIF_REQUIS', 400);
    if (motif.length > 1000) throw validation({ motif: 'TROP_LONG' });

    await this.base.transaction(async (c) => {
      const l = await this.verrouiller(id, c);
      if (!transitionRestaurantPermise(l.statut, decision))
        throw new ErreurMetier('TRANSITION_INTERDITE', 409, { de: l.statut, vers: decision });
      await restaurants(c).modifier(
        { _id: id },
        { $set: { statut: decision, motif_statut: motif || null, modifie_le: new Date() } },
      );
      const base = { restaurantId: id, proprietaireId: l.proprietaire_id, adminId };
      if (decision === 'valide') await ajouterEvenement(c, 'restaurants.restaurant.valide', base);
      else if (decision === 'refuse')
        await ajouterEvenement(c, 'restaurants.restaurant.refuse', { ...base, motif });
      else await ajouterEvenement(c, 'restaurants.restaurant.suspendu', { ...base, motif });
    });
    return complet(await this.ligne(id), this.maintenant(), true);
  }

  // ---------- Carte ----------

  async creerPlat(restaurantId: string, moi: Identite, corps: unknown) {
    await this.ligneGeree(restaurantId, moi);
    const r = validerPlat(corps, true);
    if (!r.ok) throw validation(r.erreurs);
    const maintenant = new Date();
    const nouveau = {
      description: null,
      categorie: 'plat',
      photo_url: null,
      disponible: true,
      ...champsPlat(r.valeur),
      _id: randomUUID(),
      restaurant_id: restaurantId,
      supprime_le: null,
      cree_le: maintenant,
      modifie_le: maintenant,
    } as DocPlat;
    await plats(this.base.acces).inserer(nouveau);
    return plat(nouveau);
  }

  async modifierPlat(restaurantId: string, platId: string, moi: Identite, corps: unknown) {
    await this.ligneGeree(restaurantId, moi);
    const r = validerPlat(corps, false);
    if (!r.ok) throw validation(r.erreurs);
    const p = await plats(this.base.acces).modifierEtLire(
      { _id: platId, restaurant_id: restaurantId, supprime_le: null },
      { $set: { ...champsPlat(r.valeur), modifie_le: new Date() } },
    );
    if (!p) throw platIntrouvable();
    return plat(p);
  }

  /** Suppression logique : le plat quitte la carte mais reste connu de `carte.verifier`. */
  async supprimerPlat(restaurantId: string, platId: string, moi: Identite) {
    await this.ligneGeree(restaurantId, moi);
    const maintenant = new Date();
    const trouve = await plats(this.base.acces).modifier(
      { _id: platId, restaurant_id: restaurantId, supprime_le: null },
      { $set: { supprime_le: maintenant, disponible: false, modifie_le: maintenant } },
    );
    if (!trouve) throw platIntrouvable();
  }

  // ---------- Recherche ----------

  /** Recherche par nom de plat, insensible aux accents et à la casse, dans les restaurants validés. */
  async rechercherPlats(f: FiltresListe & { q?: string }) {
    if (!f.q || f.q.length < 2) throw validation({ q: 'TROP_COURT' });
    const a = this.base.acces;
    const ouverts = await restaurants(a).trouver(
      {
        statut: 'valide',
        ...(f.quartier ? { quartier: f.quartier } : {}),
        ...(f.livraison !== undefined ? { livraison: f.livraison } : {}),
      },
      { projection: { _id: 1 } },
    );
    // Les noms sont comparés ici : la carte de tous les restaurants de Dschang tient en mémoire.
    const candidats = await plats(a).trouver(
      {
        restaurant_id: { $in: ouverts.map((r) => r._id) },
        supprime_le: null,
        disponible: true,
        ...(f.prixMax !== undefined ? { prix: { $lte: f.prixMax } } : {}),
      },
      { projection: { nom_normalise: 1, prix: 1 } },
    );
    const q = normaliser(f.q);
    const trouves = candidats
      .map((p) => ({
        id: p._id,
        nom: p.nom_normalise,
        prix: p.prix,
        score: ressemblance(q, p.nom_normalise),
      }))
      .filter((p) => p.score >= SEUIL_RESSEMBLANCE || p.nom.includes(q))
      .sort((x, y) => y.score - x.score || x.prix - y.prix || (x.id < y.id ? -1 : 1));
    const page = trouves.slice((f.page - 1) * f.taillePage, f.page * f.taillePage);
    const lus = new Map(
      (await plats(a).trouver({ _id: { $in: page.map((p) => p.id) } })).map((p) => [p._id, p]),
    );
    const rows = page.flatMap((p) => lus.get(p.id) ?? []);
    const restos = await lireRestaurants(a, { _id: { $in: rows.map((r) => r.restaurant_id) } });
    const parId = new Map(restos.map((r) => [r._id, r]));
    const maintenant = this.maintenant();
    return {
      elements: rows.map((r) => ({
        plat: plat(r),
        restaurant: resume(parId.get(r.restaurant_id)!, maintenant),
      })),
      page: f.page,
      taillePage: f.taillePage,
      total: trouves.length,
    };
  }

  // ---------- Événements du service Avis ----------

  /**
   * Applique `avis.avis.publie` / `avis.avis.masque` : reprend noteMoyenne et nombreAvis de
   * l'événement. Idempotent par id d'enveloppe ; un événement émis avant le dernier appliqué
   * (produitLe) est ignoré.
   */
  async appliquerNoteAvis(
    e: Evenement<'avis.avis.publie' | 'avis.avis.masque'>,
  ): Promise<'applique' | 'doublon' | 'perime' | 'restaurant_inconnu'> {
    const d = e.donnees;
    const produitLe = new Date(e.produitLe);
    if (
      !estUuid(e.id) ||
      Number.isNaN(produitLe.getTime()) ||
      typeof d?.noteMoyenne !== 'number' ||
      d.noteMoyenne < 0 ||
      d.noteMoyenne > 5 ||
      !Number.isInteger(d.nombreAvis) ||
      d.nombreAvis < 0
    )
      throw new ErreurMetier('EVENEMENT_INVALIDE', 400);
    return this.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      if (!estUuid(d.restaurantId)) return 'restaurant_inconnu';
      const id = d.restaurantId.toLowerCase();
      const maj = await restaurants(c).modifier(
        { _id: id, $or: [{ avis_maj_le: null }, { avis_maj_le: { $lte: produitLe } }] },
        {
          $set: { note_moyenne: d.noteMoyenne, nombre_avis: d.nombreAvis, avis_maj_le: produitLe },
        },
      );
      if (maj) return 'applique';
      return (await restaurants(c).un({ _id: id })) ? 'perime' : 'restaurant_inconnu';
    });
  }

  // ---------- Requêtes internes (NATS) ----------

  async verifierCarte(restaurantId: string, platIds: string[]) {
    const l = await this.ligne(restaurantId);
    const rows = await plats(this.base.acces).trouver({
      restaurant_id: l._id,
      _id: { $in: platIds.filter(estUuid).map((p) => p.toLowerCase()) },
    });
    return {
      nom: l.nom,
      restaurantOuvert: estOuvert(l.horaires, this.maintenant()),
      statut: l.statut === 'valide' ? ('valide' as const) : ('autre' as const),
      services: { livraison: l.livraison, emporter: l.emporter, reservation: l.reservation },
      fraisLivraison: l.frais_livraison,
      ...(l.position_lat !== null && l.position_lng !== null
        ? { position: { lat: l.position_lat, lng: l.position_lng } }
        : {}),
      delaiPreparationMinutes: l.delai_preparation_minutes,
      zoneLivraison: l.zone_livraison,
      plats: rows.map((p) => ({
        platId: p._id,
        nom: p.nom,
        prix: p.prix,
        disponible: p.disponible && p.supprime_le === null,
      })),
    };
  }

  async estProprietaire(restaurantId: string, utilisateurId: string) {
    const l = await this.ligne(restaurantId);
    return { proprietaire: l.proprietaire_id === utilisateurId };
  }

  /** Comptes → Restaurants : restaurants d'un propriétaire (avant la suppression de son compte). */
  async restaurantsDe(utilisateurId: string) {
    const rows = await restaurants(this.base.acces).trouver(
      { proprietaire_id: utilisateurId },
      { projection: { _id: 1 }, sort: { cree_le: 1, _id: 1 } },
    );
    return { restaurantIds: rows.map((r) => r._id) };
  }

  /**
   * Compte supprimé : toutes ses images (photo de profil, pièces d'identité, photos des restaurants)
   * et ses vidéos sont effacées ; ses restaurants quittent la plateforme (`refuse`, statut final), sans responsable,
   * papiers, compte d'encaissement ni contacts. Le nom reste pour les commandes déjà passées.
   */
  async surCompteSupprime(
    e: Evenement<'comptes.utilisateur.supprime'>,
  ): Promise<'applique' | 'doublon'> {
    if (!estUuid(e.id) || !estUuid(e.donnees?.utilisateurId))
      throw new ErreurMetier('EVENEMENT_INVALIDE', 400);
    const id = e.donnees.utilisateurId.toLowerCase();
    return this.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon';
      await effacerImages(c, { proprietaire_id: id });
      // Ses vidéos, et celle qu'un admin aurait mise sur sa fiche.
      const siens = await restaurants(c).trouver({ proprietaire_id: id });
      const montrees = siens.flatMap((r) => r.video_id ?? []);
      await effacerVideos(c, { $or: [{ proprietaire_id: id }, { _id: { $in: montrees } }] });
      await restaurants(c).modifierTous(
        { proprietaire_id: id },
        {
          $set: {
            statut: 'refuse',
            motif_statut: 'Compte du propriétaire supprimé',
            telephone: '',
            whatsapp: null,
            email_contact: null,
            photos: [],
            logo_url: null,
            responsable_nom: null,
            responsable_fonction: null,
            responsable_cni: null,
            niu: null,
            rccm: null,
            momo_operateur: null,
            momo_numero: null,
            momo_titulaire: null,
            modifie_le: new Date(),
          },
        },
      );
      return 'applique';
    });
  }

  async resumeInterne(restaurantId: string) {
    const l = await this.ligne(restaurantId);
    const libelle = (x: DocQuartier) => ({ fr: x.libelle_fr, en: x.libelle_en });
    const [quartier, types] = await Promise.all([
      quartiers(this.base.acces).un({ _id: l.quartier }),
      cuisines(this.base.acces).trouver(
        { _id: { $in: l.cuisines } },
        { sort: { ordre: 1, _id: 1 } },
      ),
    ]);
    return {
      nom: l.nom,
      quartier: l.quartier,
      ...(quartier ? { quartierLibelle: libelle(quartier) } : {}),
      proprietaireId: l.proprietaire_id,
      adresse: l.adresse,
      telephone: l.telephone,
      ...(l.email_contact ? { email: l.email_contact } : {}),
      cuisines: types.map(libelle),
      ...(l.logo_url ? { logoUrl: l.logo_url } : {}),
      ...(l.photos[0] ? { photoUrl: l.photos[0] } : {}),
    };
  }

  /** Morceau d'une image publique, pour le logo des rapports PDF. Une image privée est « inconnue ». */
  async lireImageInterne(imageId: string, debut: number) {
    const introuvable = () => new ErreurMetier('IMAGE_INTROUVABLE', 404);
    if (!estUuid(imageId) || !Number.isInteger(debut) || debut < 0) throw introuvable();
    const id = imageId.toLowerCase();
    const img = await this.base.acces.col<DocImage>('images').un({ _id: id, privee: false });
    if (!img) throw introuvable();
    const octets = await this.stockage.lire(
      { id, genre: 'image', privee: false },
      img.type_mime,
      rangement(img),
    );
    return {
      type: img.type_mime,
      taille: octets.length,
      contenuBase64: octets.subarray(debut, debut + MORCEAU_IMAGE).toString('base64'),
    };
  }

  async configReservation(restaurantId: string) {
    const l = await this.ligne(restaurantId);
    return {
      nom: l.nom,
      statut: l.statut === 'valide' ? ('valide' as const) : ('autre' as const),
      actif: l.reservation,
      dureeCreneauMinutes: l.duree_creneau_minutes,
      placesParCreneau: l.places_par_creneau,
      horaires: l.horaires,
      tranches: l.tranches_reservation,
      typesTable: typesTable(l),
    };
  }
}
