import {
  Binary,
  booleen,
  entier,
  heure,
  instant,
  liste,
  nombre,
  octets,
  ouNul,
  parmi,
  sousDocument,
  texte,
  uuid,
  type Collection,
} from '@resto/base-mongo';
import type { StatutRestaurant, TrancheReservation, TypeTable } from '@resto/contracts';
import type { Plage } from '../domaine/horaires.js';

/** Quartier ou type de cuisine ; `_id` est le code (`centre-ville`). */
export interface DocQuartier {
  _id: string;
  libelle_fr: string;
  libelle_en: string;
  ordre: number;
}

export interface DocCuisine extends DocQuartier {
  /** Libellés sans accents ni majuscules : « Sénégalaise » et « senegalaise » sont le même type. */
  fr_normalise: string;
  en_normalise: string;
  /** `null` : type fourni par la plateforme ; sinon le restaurateur (ou l'admin) qui l'a ajouté. */
  cree_par: string | null;
}

export interface DocRestaurant {
  _id: string;
  proprietaire_id: string;
  nom: string;
  /** Nom sans accents ni majuscules, pour le tri. */
  nom_normalise: string;
  description: string | null;
  adresse: string;
  quartier: string;
  telephone: string;
  cuisines: string[];
  /** Triés par jour puis ouverture. */
  horaires: Plage[];
  photos: string[];
  video_id: string | null;
  position_lat: number | null;
  position_lng: number | null;
  statut: StatutRestaurant;
  motif_statut: string | null;
  livraison: boolean;
  emporter: boolean;
  reservation: boolean;
  frais_livraison: number;
  zone_livraison: string[];
  places_par_creneau: number;
  duree_creneau_minutes: number;
  delai_preparation_minutes: number;
  /** Vide : un type « Standard » au prix minimum. */
  types_table: TypeTable[];
  /** Vide : tranches calculées depuis les horaires d'ouverture. */
  tranches_reservation: TrancheReservation[];
  /** Valeurs reprises telles quelles des événements du service Avis. */
  note_moyenne: number | null;
  nombre_avis: number;
  /** `produitLe` du dernier événement d'avis appliqué : un événement plus ancien est ignoré. */
  avis_maj_le: Date | null;
  logo_url: string | null;
  whatsapp: string | null;
  email_contact: string | null;
  // Réservé au propriétaire et à l'admin : responsable, papiers, compte d'encaissement.
  responsable_nom: string | null;
  responsable_fonction: 'proprietaire' | 'gerant' | null;
  responsable_cni: string | null;
  niu: string | null;
  rccm: string | null;
  momo_operateur: 'mtn' | 'orange' | null;
  momo_numero: string | null;
  momo_titulaire: string | null;
  cree_le: Date;
  modifie_le: Date;
}

/** Valeurs d'un restaurant qui vient d'être inscrit, avant ce que le restaurateur a saisi. */
export const RESTAURANT_VIDE = {
  description: null,
  cuisines: [],
  horaires: [],
  photos: [],
  video_id: null,
  position_lat: null,
  position_lng: null,
  statut: 'en_attente',
  motif_statut: null,
  livraison: false,
  emporter: false,
  reservation: false,
  frais_livraison: 0,
  zone_livraison: [],
  places_par_creneau: 0,
  duree_creneau_minutes: 60,
  delai_preparation_minutes: 20,
  types_table: [],
  tranches_reservation: [],
  note_moyenne: null,
  nombre_avis: 0,
  avis_maj_le: null,
  logo_url: null,
  whatsapp: null,
  email_contact: null,
  responsable_nom: null,
  responsable_fonction: null,
  responsable_cni: null,
  niu: null,
  rccm: null,
  momo_operateur: null,
  momo_numero: null,
  momo_titulaire: null,
} satisfies Partial<DocRestaurant>;

export interface DocPlat {
  _id: string;
  restaurant_id: string;
  nom: string;
  /** Nom sans accents ni majuscules, pour la recherche. */
  nom_normalise: string;
  description: string | null;
  categorie: string;
  prix: number;
  photo_url: string | null;
  disponible: boolean;
  supprime_le: Date | null;
  cree_le: Date;
  modifie_le: Date;
}

/** Une image est ici (`octets`) ou sur Cloudinary (`cloudinary_cloud` dit dans quel compte). */
export interface DocImage {
  _id: string;
  proprietaire_id: string;
  type_mime: string;
  octets: Binary | null;
  cloudinary_cloud: string | null;
  taille: number;
  /** Pièce d'identité : servie seulement à son propriétaire et aux admins. */
  privee: boolean;
  cree_le: Date;
}

/** Vidéo ; sans `cloudinary_cloud`, son contenu est dans `videos_morceaux`. */
export interface DocVideo {
  _id: string;
  proprietaire_id: string;
  type_mime: string;
  cloudinary_cloud: string | null;
  taille: number;
  cree_le: Date;
}

/** Un document MongoDB ne dépasse pas 16 Mo : une vidéo (20 Mo au plus) est coupée en morceaux. */
export interface DocMorceau {
  _id: string;
  video_id: string;
  numero: number;
  octets: Binary;
}

/**
 * Fichiers à effacer de Cloudinary : ceux dont le document a été supprimé, et les envois en cours
 * (inscrits avant l'envoi, retirés avec l'enregistrement : un envoi interrompu est donc effacé).
 */
export interface DocAEffacer {
  _id: string;
  genre: 'image' | 'video';
  cloud: string;
  privee: boolean;
  a_partir_de: Date;
}

const jourSemaine = entier(1, 7);

export const COLLECTIONS: Collection[] = [
  {
    nom: 'quartiers',
    champs: { _id: texte, libelle_fr: texte, libelle_en: texte, ordre: entier() },
  },
  {
    nom: 'cuisines',
    champs: {
      _id: texte,
      libelle_fr: texte,
      libelle_en: texte,
      fr_normalise: texte,
      en_normalise: texte,
      ordre: entier(),
      cree_par: ouNul(uuid),
    },
    index: [
      { key: { fr_normalise: 1 }, name: 'cuisines_libelle', unique: true },
      { key: { cree_par: 1 }, name: 'cuisines_cree_par' },
    ],
  },
  {
    nom: 'restaurants',
    champs: {
      _id: uuid,
      proprietaire_id: uuid,
      nom: texte,
      nom_normalise: texte,
      description: ouNul(texte),
      adresse: texte,
      quartier: texte,
      telephone: texte,
      cuisines: liste(texte),
      horaires: liste(sousDocument({ jour: jourSemaine, ouverture: heure, fermeture: heure })),
      photos: liste(texte),
      video_id: ouNul(uuid),
      position_lat: ouNul(nombre()),
      position_lng: ouNul(nombre()),
      statut: parmi('en_attente', 'valide', 'suspendu', 'refuse'),
      motif_statut: ouNul(texte),
      livraison: booleen,
      emporter: booleen,
      reservation: booleen,
      frais_livraison: entier(0),
      zone_livraison: liste(texte),
      places_par_creneau: entier(0),
      duree_creneau_minutes: { enum: [30, 60, 90, 120] },
      delai_preparation_minutes: entier(5),
      types_table: liste(
        sousDocument({ id: uuid, nom: texte, prix: entier(0), places: entier(0) }),
      ),
      tranches_reservation: liste(
        sousDocument({ jours: liste(jourSemaine), debut: heure, fin: heure }),
      ),
      note_moyenne: ouNul(nombre(0, 5)),
      nombre_avis: entier(0),
      avis_maj_le: ouNul(instant),
      logo_url: ouNul(texte),
      whatsapp: ouNul(texte),
      email_contact: ouNul(texte),
      responsable_nom: ouNul(texte),
      responsable_fonction: ouNul(parmi('proprietaire', 'gerant')),
      responsable_cni: ouNul(texte),
      niu: ouNul(texte),
      rccm: ouNul(texte),
      momo_operateur: ouNul(parmi('mtn', 'orange')),
      momo_numero: ouNul(texte),
      momo_titulaire: ouNul(texte),
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      { key: { statut: 1, nom_normalise: 1, _id: 1 }, name: 'restaurants_statut' },
      { key: { proprietaire_id: 1 }, name: 'restaurants_proprietaire' },
      { key: { video_id: 1 }, name: 'restaurants_video' },
    ],
  },
  {
    nom: 'plats',
    champs: {
      _id: uuid,
      restaurant_id: uuid,
      nom: texte,
      nom_normalise: texte,
      description: ouNul(texte),
      categorie: parmi('entree', 'plat', 'grillades', 'boisson', 'dessert'),
      prix: entier(0),
      photo_url: ouNul(texte),
      disponible: booleen,
      supprime_le: ouNul(instant),
      cree_le: instant,
      modifie_le: instant,
    },
    index: [{ key: { restaurant_id: 1, supprime_le: 1 }, name: 'plats_restaurant' }],
  },
  {
    nom: 'images',
    champs: {
      _id: uuid,
      proprietaire_id: uuid,
      type_mime: parmi('image/jpeg', 'image/png', 'image/webp'),
      octets: ouNul(octets),
      cloudinary_cloud: ouNul(texte),
      taille: entier(1, 2 * 1024 * 1024),
      privee: booleen,
      cree_le: instant,
    },
    // Le contenu est à un seul endroit : ici ou sur Cloudinary.
    regle: {
      $or: [
        { octets: null, cloudinary_cloud: { $type: 'string' } },
        { octets: { $type: 'binData' }, cloudinary_cloud: null },
      ],
    },
    index: [{ key: { proprietaire_id: 1 }, name: 'images_proprietaire' }],
  },
  {
    nom: 'videos',
    champs: {
      _id: uuid,
      proprietaire_id: uuid,
      type_mime: parmi('video/mp4', 'video/webm'),
      cloudinary_cloud: ouNul(texte),
      taille: entier(1, 20 * 1024 * 1024),
      cree_le: instant,
    },
    index: [{ key: { proprietaire_id: 1 }, name: 'videos_proprietaire' }],
  },
  {
    nom: 'videos_morceaux',
    champs: { _id: texte, video_id: uuid, numero: entier(0), octets },
    index: [{ key: { video_id: 1, numero: 1 }, name: 'videos_morceaux', unique: true }],
  },
  {
    nom: 'cloudinary_a_effacer',
    champs: {
      _id: uuid,
      genre: parmi('image', 'video'),
      cloud: texte,
      privee: booleen,
      a_partir_de: instant,
    },
    index: [{ key: { cloud: 1, a_partir_de: 1 }, name: 'cloudinary_a_effacer' }],
  },
];
