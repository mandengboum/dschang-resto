import {
  booleen,
  entier,
  instant,
  liste,
  objet,
  ouNul,
  parmi,
  sousDocument,
  texte,
  uuid,
  type Collection,
} from '@resto/base-mongo';
import type {
  ModeCommande,
  ModePaiement,
  StatutCommande,
  StatutCourse,
  StatutPaiementCommande,
} from '@resto/contracts';
import type { Livraison } from '../commandes/depot.js';

/** Commande avec ses lignes aux prix figés et l'historique de ses statuts. */
export interface DocCommande {
  _id: string;
  restaurant_id: string;
  sequence: number;
  numero: string;
  restaurant_nom: string;
  client_id: string;
  mode: ModeCommande;
  mode_paiement: ModePaiement;
  statut_paiement: StatutPaiementCommande;
  statut: StatutCommande;
  sous_total: number;
  frais_livraison: number;
  total: number;
  commission: number;
  livraison: Livraison | null;
  table_numero: string | null;
  /** Course de livraison suivie d'après `livraisons.course.statut_change`. */
  course_id: string | null;
  /** Renseigné tant qu'un livreur tient la course (proposée, acceptée, récupérée, livrée). */
  livreur_id: string | null;
  statut_course: StatutCourse | null;
  /** Temps de la commande (voir `domaine/estimation.ts`) ; absents d'une commande d'avant les estimations. */
  delai_preparation?: number | null;
  trajet_minutes?: number | null;
  preparation_minutes?: number | null;
  prete_vers?: Date | null;
  prete_vers_initiale?: Date | null;
  promise_le?: Date | null;
  arrivee_vers?: Date | null;
  retards_prevenus?: number | null;
  course_acceptee_le?: Date | null;
  recuperee_le?: Date | null;
  /** Bon de retard déduit de `total` ; `a_charge_restaurant_id` : le restaurant qui le paie, sinon la plateforme. */
  reduction?: { bon_id: string; montant: number; a_charge_restaurant_id: string | null } | null;
  retard?: { minutes: number; restaurant_minutes: number; livreur_minutes: number } | null;
  /** L'admin a donné raison au client : la commande ne compte plus dans ses signalements. */
  signalement_annule: boolean;
  lignes: {
    plat_id: string;
    nom: string;
    prix_unitaire: number;
    quantite: number;
    note: string | null;
  }[];
  historique: {
    ancien: StatutCommande | null;
    nouveau: StatutCommande;
    par_utilisateur_id: string;
    motif: string | null;
    le: Date;
  }[];
  cree_le: Date;
  modifie_le: Date;
}

/** Bon offert après un grand retard ; `_id` est l'id de la commande livrée en retard. */
export interface DocBon {
  _id: string;
  client_id: string;
  /** Restaurant de la commande en retard. */
  restaurant_id: string;
  restaurant_nom: string;
  montant: number;
  a_charge: 'restaurant' | 'plateforme';
  /** Commande payée avec ce bon. */
  utilise_par: string | null;
  cree_le: Date;
  expire_le: Date;
}

/** Dernier numéro attribué par restaurant (DR-0001, DR-0002…) ; `_id` est l'id du restaurant. */
export interface DocCompteur {
  _id: string;
  dernier: number;
}

/** Une ligne par client : deux commandes en espèces simultanées ne passent pas toutes les deux. */
export interface DocVerrouEspeces {
  _id: string;
  le: Date;
}

export const COLLECTIONS: Collection[] = [
  {
    nom: 'commandes',
    champs: {
      _id: uuid,
      restaurant_id: uuid,
      sequence: entier(1),
      numero: texte,
      restaurant_nom: texte,
      client_id: uuid,
      mode: parmi('sur_place', 'emporter', 'livraison'),
      mode_paiement: parmi('especes', 'mobile_money'),
      statut_paiement: parmi('en_attente', 'reussi', 'echoue', 'rembourse', 'a_encaisser'),
      statut: parmi(
        'recue',
        'acceptee',
        'refusee',
        'en_preparation',
        'prete',
        'en_route',
        'livree',
        'servie',
        'annulee',
        'non_remise',
      ),
      sous_total: entier(0),
      frais_livraison: entier(0),
      total: entier(0),
      commission: entier(0),
      livraison: ouNul(objet),
      table_numero: ouNul(texte),
      course_id: ouNul(uuid),
      livreur_id: ouNul(uuid),
      statut_course: ouNul(
        parmi(
          'a_attribuer',
          'proposee',
          'acceptee',
          'recuperee',
          'livree',
          'annulee',
          'non_remise',
        ),
      ),
      delai_preparation: ouNul(entier(0)),
      trajet_minutes: ouNul(entier(0)),
      preparation_minutes: ouNul(entier(0)),
      prete_vers: ouNul(instant),
      prete_vers_initiale: ouNul(instant),
      promise_le: ouNul(instant),
      arrivee_vers: ouNul(instant),
      retards_prevenus: ouNul(entier(0)),
      course_acceptee_le: ouNul(instant),
      recuperee_le: ouNul(instant),
      retard: ouNul(
        sousDocument({
          minutes: entier(1),
          restaurant_minutes: entier(0),
          livreur_minutes: entier(0),
        }),
      ),
      reduction: ouNul(
        sousDocument({ bon_id: uuid, montant: entier(1), a_charge_restaurant_id: ouNul(uuid) }),
      ),
      signalement_annule: booleen,
      lignes: liste(
        sousDocument({
          plat_id: uuid,
          nom: texte,
          prix_unitaire: entier(0),
          quantite: entier(1, 50),
          note: ouNul(texte),
        }),
      ),
      historique: liste(
        sousDocument({
          ancien: ouNul(texte),
          nouveau: texte,
          par_utilisateur_id: uuid,
          motif: ouNul(texte),
          le: instant,
        }),
      ),
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      { key: { restaurant_id: 1, sequence: 1 }, name: 'commandes_numero', unique: true },
      { key: { client_id: 1, cree_le: -1 }, name: 'commandes_client' },
      { key: { restaurant_id: 1, cree_le: -1 }, name: 'commandes_restaurant' },
      { key: { cree_le: -1 }, name: 'commandes_recentes' },
      { key: { livreur_id: 1, statut: 1 }, name: 'commandes_livreur' },
      { key: { statut: 1, arrivee_vers: 1 }, name: 'commandes_retard' },
    ],
  },
  { nom: 'verrous_especes', champs: { _id: uuid, le: instant } },
  {
    nom: 'bons',
    champs: {
      _id: uuid,
      client_id: uuid,
      restaurant_id: uuid,
      restaurant_nom: texte,
      montant: entier(1),
      a_charge: parmi('restaurant', 'plateforme'),
      utilise_par: ouNul(uuid),
      cree_le: instant,
      expire_le: instant,
    },
    index: [{ key: { client_id: 1, expire_le: 1 }, name: 'bons_client' }],
  },
  { nom: 'compteurs_numeros', champs: { _id: uuid, dernier: entier(1) } },
];
