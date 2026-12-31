import {
  booleen,
  entier,
  instant,
  ouNul,
  parmi,
  texte,
  uuid,
  type Collection,
} from '@resto/base-mongo';
import type { PaiementEnregistre } from '../domaine/modele.js';

/**
 * Paiement Mobile Money. Aucune donnée de compte stockée hormis le numéro masqué.
 * `commande_id` porte l'id de ce qui est payé, commande ou réservation (UUID : jamais le même pour les deux).
 */
export interface DocPaiement {
  _id: string;
  objet: 'commande' | 'reservation';
  commande_id: string;
  client_id: string;
  montant: number;
  operateur: 'mtn' | 'orange';
  fournisseur: string;
  statut: PaiementEnregistre['statut'];
  raison: string | null;
  telephone_masque: string;
  reference_agregateur: string | null;
  cree_le: Date;
  modifie_le: Date;
}

/** Commande ou réservation refusée ou annulée : un paiement réussi, avant ou après, est à rembourser. */
export interface DocCommandeClose {
  _id: string;
  close_le: Date;
}

/** Remboursement, au plus un par paiement (`_id` = id du paiement), toujours du montant entier payé. */
export interface DocRemboursement {
  _id: string;
  /** Notre référence chez l'agrégateur ; change seulement après un échec confirmé par lui. */
  reference_id: string;
  statut: 'a_faire' | 'envoye' | 'fait';
  reference_agregateur: string | null;
  essais: number;
  raison: string | null;
  prochain_essai: Date;
  cree_le: Date;
  modifie_le: Date;
}

/** Somme à envoyer au livreur ; `_id` est l'id de la course, ou de la prime : jamais deux pour la même. */
export interface DocVersement {
  _id: string;
  /** Absente sur les premiers versements : ce sont des gains. */
  nature?: 'gain' | 'prime';
  /** `null` pour une prime de ponctualité. */
  commande_id: string | null;
  restaurant_id: string | null;
  livreur_id: string;
  montant: number;
  statut: 'a_faire' | 'envoye' | 'fait';
  /** Notre référence chez l'agrégateur ; change seulement après un échec confirmé par lui. */
  reference_id: string;
  reference_agregateur: string | null;
  /** Écrits avant l'envoi : une réponse perdue est reprise chez le même agrégateur. */
  fournisseur: string | null;
  operateur: 'mtn' | 'orange' | null;
  telephone_masque: string | null;
  essais: number;
  raison: string | null;
  /** Le livreur a été prévenu que son numéro manque ou est refusé. */
  signale: boolean;
  prochain_essai: Date;
  cree_le: Date;
  modifie_le: Date;
}

export const COLLECTIONS: Collection[] = [
  {
    nom: 'paiements',
    champs: {
      _id: uuid,
      objet: parmi('commande', 'reservation'),
      commande_id: uuid,
      client_id: uuid,
      montant: entier(0),
      operateur: parmi('mtn', 'orange'),
      fournisseur: texte,
      statut: parmi('en_attente', 'reussi', 'echoue', 'rembourse'),
      raison: ouNul(texte),
      telephone_masque: texte,
      reference_agregateur: ouNul(texte),
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      // Une commande n'a jamais deux paiements actifs (protège contre deux POST simultanés).
      {
        key: { commande_id: 1 },
        name: 'paiements_un_actif_par_commande',
        unique: true,
        partialFilterExpression: { statut: { $in: ['en_attente', 'reussi'] } },
      },
      {
        key: { fournisseur: 1, reference_agregateur: 1 },
        name: 'paiements_reference',
        unique: true,
        partialFilterExpression: { reference_agregateur: { $type: 'string' } },
      },
      {
        key: { cree_le: 1 },
        name: 'paiements_en_attente',
        partialFilterExpression: { statut: 'en_attente' },
      },
    ],
  },
  { nom: 'commandes_closes', champs: { _id: uuid, close_le: instant } },
  {
    nom: 'remboursements',
    champs: {
      _id: uuid,
      reference_id: uuid,
      statut: parmi('a_faire', 'envoye', 'fait'),
      reference_agregateur: ouNul(texte),
      essais: entier(0),
      raison: ouNul(texte),
      prochain_essai: instant,
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      {
        key: { prochain_essai: 1 },
        name: 'remboursements_a_traiter',
        partialFilterExpression: { statut: { $in: ['a_faire', 'envoye'] } },
      },
    ],
  },
  {
    nom: 'versements',
    champs: {
      _id: uuid,
      nature: parmi('gain', 'prime'),
      commande_id: ouNul(uuid),
      restaurant_id: ouNul(uuid),
      livreur_id: uuid,
      montant: entier(1),
      statut: parmi('a_faire', 'envoye', 'fait'),
      reference_id: uuid,
      reference_agregateur: ouNul(texte),
      fournisseur: ouNul(texte),
      operateur: ouNul(parmi('mtn', 'orange')),
      telephone_masque: ouNul(texte),
      essais: entier(0),
      raison: ouNul(texte),
      signale: booleen,
      prochain_essai: instant,
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      {
        key: { prochain_essai: 1 },
        name: 'versements_a_traiter',
        partialFilterExpression: { statut: { $in: ['a_faire', 'envoye'] } },
      },
      { key: { livreur_id: 1, cree_le: -1 }, name: 'versements_livreur' },
    ],
  },
];
