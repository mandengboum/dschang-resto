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
import type { StatutAvis } from '@resto/contracts';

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
