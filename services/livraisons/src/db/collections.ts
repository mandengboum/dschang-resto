import {
  booleen,
  entier,
  instant,
  liste,
  nombre,
  objet,
  ouNul,
  parmi,
  sousDocument,
  texte,
  uuid,
  type Collection,
} from '@resto/base-mongo';
import type {
  ModePaiement,
  MotifExcuse,
  MotifReclamation,
  StatutAvertissement,
  StatutCollaboration,
  StatutCourse,
  StatutLivreur,
  StatutReclamation,
  StatutVersement,
  TypeLivreur,
  TypeProbleme,
} from '@resto/contracts';
import type { StatutProbleme } from '../depot-litiges.js';
import type { AdresseLivraison, DossierLivreur } from '../depot.js';

/** Livreur ; `_id` est l'id de son compte utilisateur. */
export interface DocLivreur {
  _id: string;
  nom: string;
  telephone: string;
  type: TypeLivreur;
  statut: StatutLivreur;
  disponible: boolean;
  moyen: string | null;
  piece_identite_url: string | null;
  photo_url: string | null;
  zones: string[];
  /** Réservé au livreur lui-même et aux admins. */
  dossier: DossierLivreur;
  /** Livreur propre à un restaurant : ce restaurant ; indépendant : `null`. */
  restaurant_id: string | null;
  motif: string | null;
  cree_le: Date;
  modifie_le: Date;
}

/** Nom d'un restaurant connu, pour l'affichage seulement ; `_id` est l'id du restaurant. */
export interface DocRestaurantNom {
  _id: string;
  nom: string;
  lu_le: Date;
}

export interface DocCollaboration {
  _id: string;
  livreur_id: string;
  restaurant_id: string;
  statut: StatutCollaboration;
  message: string | null;
  motif: string | null;
  cree_le: Date;
  modifie_le: Date;
}

export interface DocCourse {
  _id: string;
  commande_id: string;
  restaurant_id: string;
  client_id: string;
  livreur_id: string | null;
  statut: StatutCourse;
  mode_paiement: ModePaiement;
  frais_livraison: number;
  a_encaisser: number;
  especes_encaissees: number | null;
  /** Adresse lue par `commandes.commande.livraison` ; `null` tant que Commandes n'a pas répondu. */
  livraison: AdresseLivraison | null;
  /** Code de remise chiffré AES-256-GCM (iv:tag:texte, base64), jamais en clair. */
  code_chiffre: string;
  essais_code: number;
  /** Dernière position envoyée (pas de trace), effacée dès que la course n'est plus en cours. */
  livreur_lat: number | null;
  livreur_lng: number | null;
  livreur_position_le: Date | null;
  /** Heure où le plat doit être prêt, et s'il l'est ; absents d'une course d'avant les estimations. */
  prete_vers?: Date | null;
  plat_pret?: boolean | null;
  /** Le restaurant dit avoir remis le plat au livreur, qui confirme de son côté (`recuperee`). */
  plat_remis_le?: Date | null;
  livree_le: Date | null;
  non_remise_le: Date | null;
  /** L'admin a retiré le gain après une réclamation du client. */
  gain_retire: boolean;
  /** Contenu de la commande, pour que le livreur sache ce qu'il transporte. Absent des anciennes courses. */
  articles?: { nom: string; quantite: number }[];
  /** Part du gain gardée sur les espèces, et part versée par la plateforme ; `null` avant la fin. */
  gain_especes?: number | null;
  gain_a_verser?: number | null;
  /** Absent des courses finies avant que la plateforme paie les livreurs. */
  versement?: StatutVersement | null;
  /** Gain `retenu` : pas de versement avant cette date. */
  versement_le?: Date | null;
  historique: {
    ancien: StatutCourse | null;
    nouveau: StatutCourse;
    livreur_id: string | null;
    par_utilisateur_id: string | null;
    note: string | null;
    le: Date;
  }[];
  cree_le: Date;
  modifie_le: Date;
}

/** Problème signalé par le livreur chez le client, un par course ; `_id` est l'id de la course. */
export interface DocProbleme {
  _id: string;
  livreur_id: string;
  client_id: string;
  type: TypeProbleme;
  /**
   * `attente` : le client peut encore donner son code ; `resolu` : il l'a donné ; `clos` : course non
   * remise ; `annule` : l'admin a donné raison au client.
   */
  statut: StatutProbleme;
  photo_url: string;
  lat: number | null;
  lng: number | null;
  /** `null` : le client n'a pas placé son adresse sur la carte, la distance n'a pas pu être vérifiée. */
  distance_metres: number | null;
  signale_le: Date;
  echeance: Date;
}

/** « Signaler un problème » côté client : une réclamation par course, tranchée par l'admin. */
export interface DocReclamation {
  _id: string;
  course_id: string;
  client_id: string;
  motif: MotifReclamation;
  description: string | null;
  photo_url: string | null;
  statut: StatutReclamation;
  reponse: string | null;
  remboursee: boolean;
  gain_retire: boolean;
  cree_le: Date;
  tranchee_le: Date | null;
  tranchee_par: string | null;
}

/** Livraison faite, mesurée par Commandes ; `_id` est l'id de la course. */
export interface DocMesure {
  _id: string;
  commande_id: string;
  livreur_id: string;
  minutes: number;
  livreur_minutes: number;
  a_l_heure: boolean;
  /** Prime où cette livraison a compté. */
  prime_id: string | null;
  le: Date;
}

/** Grand retard dû au livreur, un par course ; `_id` est l'id de la course. */
export interface DocAvertissement {
  _id: string;
  commande_id: string;
  livreur_id: string;
  minutes: number;
  statut: Exclude<StatutAvertissement, 'solde'>;
  /** A déjà mené à une suspension : ne compte plus. */
  solde: boolean;
  motif: MotifExcuse | null;
  description: string | null;
  conteste_le: Date | null;
  tranche_le: Date | null;
  tranche_par: string | null;
  cree_le: Date;
}

export interface DocPrime {
  _id: string;
  livreur_id: string;
  montant: number;
  livraisons: number;
  /** `bloque` : le numéro Mobile Money manque ou est refusé ; Paiements continue d'essayer. */
  statut: 'en_cours' | 'bloque' | 'verse';
  cree_le: Date;
}

export const COLLECTIONS: Collection[] = [
  {
    nom: 'livreurs',
    champs: {
      _id: uuid,
      nom: texte,
      telephone: texte,
      type: parmi('restaurant', 'independant'),
      statut: parmi('en_attente', 'valide', 'suspendu', 'refuse'),
      disponible: booleen,
      moyen: ouNul(parmi('moto', 'velo', 'pied', 'voiture')),
      piece_identite_url: ouNul(texte),
      photo_url: ouNul(texte),
      zones: liste(texte),
      dossier: objet,
      restaurant_id: ouNul(uuid),
      motif: ouNul(texte),
      cree_le: instant,
      modifie_le: instant,
    },
    regle: {
      $or: [
        { type: 'restaurant', restaurant_id: { $type: 'string' } },
        { type: 'independant', restaurant_id: null },
      ],
    },
    index: [
      { key: { restaurant_id: 1 }, name: 'livreurs_restaurant' },
      { key: { type: 1, statut: 1, cree_le: 1 }, name: 'livreurs_statut' },
    ],
  },
  { nom: 'restaurants_noms', champs: { _id: uuid, nom: texte, lu_le: instant } },
  {
    nom: 'collaborations',
    champs: {
      _id: uuid,
      livreur_id: uuid,
      restaurant_id: uuid,
      statut: parmi('demandee', 'acceptee', 'refusee', 'terminee'),
      message: ouNul(texte),
      motif: ouNul(texte),
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      {
        // Une seule demande ou collaboration active par couple livreur-restaurant.
        key: { livreur_id: 1, restaurant_id: 1 },
        name: 'collaborations_active',
        unique: true,
        partialFilterExpression: { statut: { $in: ['demandee', 'acceptee'] } },
      },
      { key: { livreur_id: 1, cree_le: -1 }, name: 'collaborations_livreur' },
      { key: { restaurant_id: 1, cree_le: -1 }, name: 'collaborations_restaurant' },
    ],
  },
  {
    nom: 'courses',
    champs: {
      _id: uuid,
      commande_id: uuid,
      restaurant_id: uuid,
      client_id: uuid,
      livreur_id: ouNul(uuid),
      statut: parmi(
        'a_attribuer',
        'proposee',
        'acceptee',
        'recuperee',
        'livree',
        'annulee',
        'non_remise',
      ),
      mode_paiement: parmi('especes', 'mobile_money'),
      frais_livraison: entier(0),
      a_encaisser: entier(0),
      especes_encaissees: ouNul(entier(0)),
      livraison: ouNul(objet),
      code_chiffre: texte,
      essais_code: entier(0),
      livreur_lat: ouNul(nombre()),
      livreur_lng: ouNul(nombre()),
      livreur_position_le: ouNul(instant),
      prete_vers: ouNul(instant),
      plat_pret: ouNul(booleen),
      plat_remis_le: ouNul(instant),
      livree_le: ouNul(instant),
      non_remise_le: ouNul(instant),
      gain_retire: booleen,
      articles: liste(sousDocument({ nom: texte, quantite: entier(1) })),
      gain_especes: ouNul(entier(0)),
      gain_a_verser: ouNul(entier(0)),
      versement: ouNul(parmi('aucun', 'retenu', 'en_cours', 'bloque', 'verse', 'annule')),
      versement_le: ouNul(instant),
      historique: liste(
        sousDocument({
          ancien: ouNul(texte),
          nouveau: texte,
          livreur_id: ouNul(uuid),
          par_utilisateur_id: ouNul(uuid),
          note: ouNul(texte),
          le: instant,
        }),
      ),
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      { key: { commande_id: 1 }, name: 'courses_commande', unique: true },
      { key: { livreur_id: 1, cree_le: -1 }, name: 'courses_livreur' },
      { key: { restaurant_id: 1, cree_le: -1 }, name: 'courses_restaurant' },
      { key: { client_id: 1 }, name: 'courses_client' },
      {
        key: { versement_le: 1 },
        name: 'courses_gains_retenus',
        partialFilterExpression: { versement: 'retenu' },
      },
    ],
  },
  {
    nom: 'problemes',
    champs: {
      _id: uuid,
      livreur_id: uuid,
      client_id: uuid,
      type: parmi('client_absent', 'code_refuse', 'repas_pris'),
      statut: parmi('attente', 'resolu', 'clos', 'annule'),
      photo_url: texte,
      lat: ouNul(nombre()),
      lng: ouNul(nombre()),
      distance_metres: ouNul(entier(0)),
      signale_le: instant,
      echeance: instant,
    },
    index: [
      { key: { statut: 1, echeance: 1 }, name: 'problemes_attente' },
      { key: { livreur_id: 1 }, name: 'problemes_livreur' },
      { key: { client_id: 1, statut: 1 }, name: 'problemes_client' },
    ],
  },
  {
    nom: 'reclamations',
    champs: {
      _id: uuid,
      course_id: uuid,
      client_id: uuid,
      motif: parmi('non_recue', 'incomplete', 'mauvais_etat', 'signalement_injuste', 'autre'),
      description: ouNul(texte),
      photo_url: ouNul(texte),
      statut: parmi('ouverte', 'acceptee', 'refusee'),
      reponse: ouNul(texte),
      remboursee: booleen,
      gain_retire: booleen,
      cree_le: instant,
      tranchee_le: ouNul(instant),
      tranchee_par: ouNul(uuid),
    },
    index: [
      { key: { course_id: 1 }, name: 'reclamations_course', unique: true },
      { key: { statut: 1, cree_le: 1 }, name: 'reclamations_statut' },
      { key: { client_id: 1 }, name: 'reclamations_client' },
    ],
  },
  {
    nom: 'mesures',
    champs: {
      _id: uuid,
      commande_id: uuid,
      livreur_id: uuid,
      minutes: entier(0),
      livreur_minutes: entier(0),
      a_l_heure: booleen,
      prime_id: ouNul(uuid),
      le: instant,
    },
    index: [{ key: { livreur_id: 1, a_l_heure: 1, prime_id: 1, le: 1 }, name: 'mesures_livreur' }],
  },
  {
    nom: 'avertissements',
    champs: {
      _id: uuid,
      commande_id: uuid,
      livreur_id: uuid,
      minutes: entier(0),
      statut: parmi('actif', 'conteste', 'annule'),
      solde: booleen,
      motif: ouNul(parmi('pluie', 'panne', 'accident', 'client', 'autre')),
      description: ouNul(texte),
      conteste_le: ouNul(instant),
      tranche_le: ouNul(instant),
      tranche_par: ouNul(uuid),
      cree_le: instant,
    },
    index: [
      { key: { livreur_id: 1, cree_le: -1 }, name: 'avertissements_livreur' },
      { key: { statut: 1, cree_le: 1 }, name: 'avertissements_statut' },
    ],
  },
  {
    nom: 'primes',
    champs: {
      _id: uuid,
      livreur_id: uuid,
      montant: entier(1),
      livraisons: entier(1),
      statut: parmi('en_cours', 'bloque', 'verse'),
      cree_le: instant,
    },
    index: [{ key: { livreur_id: 1, cree_le: -1 }, name: 'primes_livreur' }],
  },
];
