import {
  booleen,
  entier,
  instant,
  jour,
  liste,
  ouNul,
  parmi,
  sousDocument,
  texte,
  uuid,
  type Collection,
} from '@resto/base-mongo';
import {
  CIBLES_COMMENTAIRE,
  MOTIFS_SIGNALEMENT,
  TYPES_CONTENU_AVIS,
  type CibleCommentaire,
  type MotifSignalement,
  type StatutAvis,
  type TypeContenuAvis,
} from '@resto/contracts';

/** Avis d'un client sur un restaurant (un seul par couple, modifiable) et réponse du restaurateur. */
export interface DocAvis {
  _id: string;
  restaurant_id: string;
  client_id: string;
  client_nom: string | null;
  note: number;
  commentaire: string | null;
  statut: StatutAvis;
  motif_moderation: string | null;
  modere_par: string | null;
  reponse_texte: string | null;
  reponse_le: Date | null;
  cree_le: Date;
  modifie_le: Date;
}

/** Commentaire public d'un client, ou réponse (`parent_id`) sous un commentaire. Un seul niveau de réponses. */
export interface DocCommentaire {
  _id: string;
  restaurant_id: string;
  cible: CibleCommentaire;
  plat_id: string | null;
  plat_nom: string | null;
  parent_id: string | null;
  auteur_id: string;
  auteur_nom: string | null;
  auteur_type: 'client' | 'restaurant';
  texte: string;
  /** `supprime` : retiré par son auteur, texte effacé. */
  statut: StatutAvis | 'supprime';
  motif_moderation: string | null;
  modere_par: string | null;
  /** Dernière correction du texte par l'auteur. */
  corrige_le: Date | null;
  cree_le: Date;
}

export interface DocJaime {
  /** `<commentaire>:<utilisateur>` : un seul « J'aime » par personne. */
  _id: string;
  commentaire_id: string;
  utilisateur_id: string;
  cree_le: Date;
}

/** Étoiles données par un restaurant à un livreur, une fois par course (modifiable). */
export interface DocNoteLivreur {
  _id: string;
  course_id: string;
  commande_id: string;
  restaurant_id: string;
  restaurant_nom: string | null;
  livreur_id: string;
  livreur_nom: string | null;
  auteur_id: string;
  note: number;
  commentaire: string | null;
  statut: StatutAvis;
  motif_moderation: string | null;
  modere_par: string | null;
  cree_le: Date;
  modifie_le: Date;
}

export interface DocSignalement {
  /** `<type>:<contenu>:<auteur>` : un seul signalement par personne et par contenu. */
  _id: string;
  type: TypeContenuAvis;
  contenu_id: string;
  auteur_id: string;
  motif: MotifSignalement;
  /** Un admin a décidé depuis : le signalement ne remonte plus. */
  traite: boolean;
  cree_le: Date;
}

/**
 * Vue de lecture d'une commande, construite uniquement depuis les événements `commandes.*` (jamais la base
 * Commandes). Les montants sont `null` tant que `commandes.commande.creee` n'est pas reçu.
 */
export interface DocVente {
  _id: string;
  restaurant_id: string;
  client_id: string;
  mode: string;
  mode_paiement: string | null;
  statut: string;
  statut_paiement: string | null;
  sous_total: number | null;
  frais_livraison: number | null;
  total: number | null;
  commission: number | null;
  /** Bon de retard déduit du total, et le restaurant qui le paie (`null` : la plateforme). */
  reduction?: number;
  reduction_restaurant_id?: string | null;
  /** Annulée par le client avant acceptation : aucune commission pour le restaurant. */
  annulee_par_client: boolean;
  lignes: { plat_id: string; nom: string; prix_unitaire: number; quantite: number }[];
  lignes_chargees: boolean;
  essais_lignes: number;
  cree_le: Date;
}

/** Vue de lecture d'une réservation. Prix et commission à 0 pour les réservations gratuites. */
export interface DocVenteReservation {
  _id: string;
  restaurant_id: string;
  client_id: string;
  date: string | null;
  personnes: number | null;
  statut: string;
  prix: number;
  commission: number;
  annulee_par_client: boolean;
}

export const COLLECTIONS: Collection[] = [
  {
    nom: 'avis',
    champs: {
      _id: uuid,
      restaurant_id: uuid,
      client_id: uuid,
      client_nom: ouNul(texte),
      note: entier(1, 5),
      commentaire: ouNul(texte),
      statut: parmi('publie', 'masque'),
      motif_moderation: ouNul(texte),
      modere_par: ouNul(uuid),
      reponse_texte: ouNul(texte),
      reponse_le: ouNul(instant),
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      { key: { restaurant_id: 1, client_id: 1 }, name: 'avis_unique', unique: true },
      { key: { restaurant_id: 1, statut: 1, cree_le: -1 }, name: 'avis_restaurant' },
      { key: { statut: 1, cree_le: -1 }, name: 'avis_statut' },
      { key: { client_id: 1 }, name: 'avis_client' },
    ],
  },
  {
    nom: 'commentaires',
    champs: {
      _id: uuid,
      restaurant_id: uuid,
      cible: parmi(...CIBLES_COMMENTAIRE),
      plat_id: ouNul(uuid),
      plat_nom: ouNul(texte),
      parent_id: ouNul(uuid),
      auteur_id: uuid,
      auteur_nom: ouNul(texte),
      auteur_type: parmi('client', 'restaurant'),
      texte,
      statut: parmi('publie', 'masque', 'supprime'),
      motif_moderation: ouNul(texte),
      modere_par: ouNul(uuid),
      corrige_le: ouNul(instant),
      cree_le: instant,
    },
    index: [
      {
        key: { restaurant_id: 1, parent_id: 1, statut: 1, cree_le: -1 },
        name: 'commentaires_restaurant',
      },
      { key: { parent_id: 1, cree_le: 1 }, name: 'commentaires_reponses' },
      { key: { auteur_id: 1, cree_le: -1 }, name: 'commentaires_auteur' },
      { key: { statut: 1, cree_le: -1 }, name: 'commentaires_statut' },
    ],
  },
  {
    nom: 'jaimes',
    champs: { _id: texte, commentaire_id: uuid, utilisateur_id: uuid, cree_le: instant },
    index: [
      { key: { commentaire_id: 1 }, name: 'jaimes_commentaire' },
      { key: { utilisateur_id: 1 }, name: 'jaimes_utilisateur' },
    ],
  },
  {
    nom: 'notes_livreurs',
    champs: {
      _id: uuid,
      course_id: uuid,
      commande_id: uuid,
      restaurant_id: uuid,
      restaurant_nom: ouNul(texte),
      livreur_id: uuid,
      livreur_nom: ouNul(texte),
      auteur_id: uuid,
      note: entier(1, 5),
      commentaire: ouNul(texte),
      statut: parmi('publie', 'masque'),
      motif_moderation: ouNul(texte),
      modere_par: ouNul(uuid),
      cree_le: instant,
      modifie_le: instant,
    },
    index: [
      { key: { course_id: 1 }, name: 'notes_livreurs_course', unique: true },
      { key: { livreur_id: 1, statut: 1, cree_le: -1 }, name: 'notes_livreurs_livreur' },
      { key: { restaurant_id: 1, cree_le: -1 }, name: 'notes_livreurs_restaurant' },
    ],
  },
  {
    nom: 'signalements',
    champs: {
      _id: texte,
      type: parmi(...TYPES_CONTENU_AVIS),
      contenu_id: uuid,
      auteur_id: uuid,
      motif: parmi(...MOTIFS_SIGNALEMENT),
      traite: booleen,
      cree_le: instant,
    },
    index: [
      { key: { type: 1, traite: 1, contenu_id: 1 }, name: 'signalements_contenu' },
      { key: { auteur_id: 1 }, name: 'signalements_auteur' },
    ],
  },
  {
    nom: 'ventes_commandes',
    champs: {
      _id: uuid,
      restaurant_id: uuid,
      client_id: uuid,
      mode: texte,
      mode_paiement: ouNul(texte),
      statut: texte,
      statut_paiement: ouNul(texte),
      sous_total: ouNul(entier()),
      frais_livraison: ouNul(entier()),
      total: ouNul(entier()),
      commission: ouNul(entier()),
      reduction: entier(0),
      reduction_restaurant_id: ouNul(uuid),
      annulee_par_client: booleen,
      lignes: liste(
        sousDocument({ plat_id: uuid, nom: texte, prix_unitaire: entier(), quantite: entier() }),
      ),
      lignes_chargees: booleen,
      essais_lignes: entier(0),
      cree_le: instant,
    },
    index: [
      { key: { restaurant_id: 1, cree_le: 1 }, name: 'ventes_restaurant' },
      { key: { cree_le: 1 }, name: 'ventes_date' },
      { key: { client_id: 1, restaurant_id: 1, statut: 1 }, name: 'ventes_client' },
      {
        key: { reduction_restaurant_id: 1, cree_le: 1 },
        name: 'ventes_bons',
        partialFilterExpression: { reduction_restaurant_id: { $type: 'string' } },
      },
      {
        key: { cree_le: 1, essais_lignes: 1 },
        name: 'ventes_lignes_a_charger',
        partialFilterExpression: { lignes_chargees: false },
      },
    ],
  },
  {
    nom: 'ventes_reservations',
    champs: {
      _id: uuid,
      restaurant_id: uuid,
      client_id: uuid,
      date: ouNul(jour),
      personnes: ouNul(entier()),
      statut: texte,
      prix: entier(0),
      commission: entier(0),
      annulee_par_client: booleen,
    },
    index: [
      { key: { restaurant_id: 1, date: 1 }, name: 'ventes_reservations_restaurant' },
      { key: { date: 1 }, name: 'ventes_reservations_date' },
    ],
  },
];
