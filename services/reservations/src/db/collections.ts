import {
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
import type { StatutPaiement, StatutReservation } from '@resto/contracts';

/** Réservation de table et historique de ses statuts. */
export interface DocReservation {
  _id: string;
  restaurant_id: string;
  restaurant_nom: string;
  client_id: string;
  /** Contact donné par le client ; `null` après la suppression de son compte. */
  contact_nom: string | null;
  contact_telephone: string | null;
  /** `AAAA-MM-JJ` et `HH:MM`, heure de Dschang : se comparent et se trient comme du texte. */
  date: string;
  heure: string;
  personnes: number;
  note: string | null;
  table_attribuee: string | null;
  message_restaurant: string | null;
  statut: StatutReservation;
  type_table_id: string;
  type_table: string | null;
  prix: number;
  commission: number;
  /** `null` pour une réservation gratuite. */
  statut_paiement: StatutPaiement | null;
  payer_avant: Date | null;
  historique: {
    ancien: StatutReservation | null;
    nouveau: StatutReservation;
    par_utilisateur_id: string;
    le: Date;
  }[];
  cree_le: Date;
  modifie_le: Date;
}

/** Personnes placées (réservations demandées ou confirmées) sur un créneau, par type de table. */
export interface DocOccupation {
  /** `cleCreneau` : un seul document par restaurant, date, heure et type de table. */
  _id: string;
  restaurant_id: string;
  date: string;
  heure: string;
  type_table_id: string;
  places_prises: number;
}

const heure = { bsonType: 'string', pattern: '^([01][0-9]|2[0-3]):[0-5][0-9]$' };

export const COLLECTIONS: Collection[] = [
  {
    nom: 'reservations',
    champs: {
      _id: uuid,
      restaurant_id: uuid,
      restaurant_nom: texte,
      client_id: uuid,
      contact_nom: ouNul(texte),
      contact_telephone: ouNul(texte),
      date: jour,
      heure,
      personnes: entier(1, 50),
      note: ouNul(texte),
      table_attribuee: ouNul(texte),
      message_restaurant: ouNul(texte),
      statut: parmi('demandee', 'confirmee', 'refusee', 'annulee', 'honoree', 'absent'),
      type_table_id: uuid,
      type_table: ouNul(texte),
      prix: entier(0),
      commission: entier(0),
      statut_paiement: ouNul(parmi('en_attente', 'reussi', 'echoue', 'rembourse')),
      payer_avant: ouNul(instant),
      historique: liste(
        sousDocument({
          ancien: ouNul(texte),
          nouveau: texte,
          par_utilisateur_id: uuid,
          le: instant,
        }),
      ),
      cree_le: instant,
      modifie_le: instant,
    },
    regle: { $expr: { $lte: ['$commission', '$prix'] } },
    index: [
      { key: { restaurant_id: 1, date: 1, heure: 1 }, name: 'reservations_restaurant_date' },
      { key: { client_id: 1, date: -1 }, name: 'reservations_client' },
      {
        key: { date: 1, heure: 1 },
        name: 'reservations_demandees',
        partialFilterExpression: { statut: 'demandee' },
      },
    ],
  },
  {
    nom: 'occupation_creneaux',
    champs: {
      _id: texte,
      restaurant_id: uuid,
      date: jour,
      heure,
      type_table_id: uuid,
      places_prises: entier(0),
    },
    index: [{ key: { restaurant_id: 1, date: 1 }, name: 'occupation_restaurant_date' }],
  },
];
