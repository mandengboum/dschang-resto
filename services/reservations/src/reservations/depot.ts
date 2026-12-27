import { Injectable } from '@nestjs/common';
import type { HeureLocale, IsoDate, StatutReservation } from '@resto/contracts';
import type pg from 'pg';
import { Base } from '../db/base.js';

/** Objet `Reservation` de l'OpenAPI. */
export interface Reservation {
  id: string;
  restaurantId: string;
  restaurantNom: string;
  clientId: string;
  /** Nom et téléphone donnés pour cette réservation ; absents si le compte du client est supprimé. */
  clientNom?: string;
  clientTelephone?: string;
  date: IsoDate;
  heure: HeureLocale;
  personnes: number;
  note?: string;
  /** Table attribuée et message, donnés par le restaurant avec sa réponse. */
  table?: string;
  messageRestaurant?: string;
  statut: StatutReservation;
  creeLe: string;
}

/** Ce que le restaurant ajoute en répondant à une demande. */
export interface ReponseRestaurant {
  table?: string;
  message?: string;
}

interface Ligne {
  id: string;
  restaurant_id: string;
  restaurant_nom: string;
  client_id: string;
  date: string;
  heure: string;
  personnes: number;
  note: string | null;
  contact_nom: string | null;
  contact_telephone: string | null;
  table_attribuee: string | null;
  message_restaurant: string | null;
  statut: StatutReservation;
  cree_le: Date;
}

const COLONNES =
  'id, restaurant_id, restaurant_nom, client_id, contact_nom, contact_telephone, date, heure, personnes, ' +
  'note, table_attribuee, message_restaurant, statut, cree_le';

function versReservation(l: Ligne): Reservation {
  return {
    id: l.id,
    restaurantId: l.restaurant_id,
    restaurantNom: l.restaurant_nom,
    clientId: l.client_id,
    ...(l.contact_nom !== null ? { clientNom: l.contact_nom } : {}),
    ...(l.contact_telephone !== null ? { clientTelephone: l.contact_telephone } : {}),
    date: l.date,
    heure: l.heure,
    personnes: l.personnes,
    ...(l.note !== null ? { note: l.note } : {}),
    ...(l.table_attribuee !== null ? { table: l.table_attribuee } : {}),
    ...(l.message_restaurant !== null ? { messageRestaurant: l.message_restaurant } : {}),
    statut: l.statut,
    creeLe: l.cree_le.toISOString(),
  };
}

@Injectable()
export class DepotReservations {
  constructor(readonly base: Base) {}

  /** Personnes placées par heure de début, pour un restaurant et une date. */
  async occupation(restaurantId: string, date: IsoDate): Promise<Map<HeureLocale, number>> {
    const { rows } = await this.base.pool.query<{ heure: string; places_prises: number }>(
      'SELECT heure, places_prises FROM occupation_creneaux WHERE restaurant_id = $1 AND date = $2',
      [restaurantId, date],
    );
    return new Map(rows.map((r) => [r.heure, r.places_prises]));
  }

  /**
   * Prend `personnes` places sur le créneau si la capacité le permet, en une seule instruction :
   * l'UPSERT verrouille la ligne du créneau, donc deux réservations simultanées ne peuvent pas
   * dépasser `capacite`. Renvoie `false` si le créneau est complet.
   */
  async prendrePlaces(
    c: pg.PoolClient,
    restaurantId: string,
    date: IsoDate,
    heure: HeureLocale,
    personnes: number,
    capacite: number,
  ): Promise<boolean> {
    if (personnes > capacite) return false;
    const { rowCount } = await c.query(
      `INSERT INTO occupation_creneaux AS o (restaurant_id, date, heure, places_prises)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (restaurant_id, date, heure)
       DO UPDATE SET places_prises = o.places_prises + EXCLUDED.places_prises
       WHERE o.places_prises + EXCLUDED.places_prises <= $5`,
      [restaurantId, date, heure, personnes, capacite],
    );
    return rowCount === 1;
  }

  async rendrePlaces(
    c: pg.PoolClient,
    restaurantId: string,
    date: IsoDate,
    heure: HeureLocale,
    personnes: number,
  ): Promise<void> {
    await c.query(
      `UPDATE occupation_creneaux SET places_prises = GREATEST(places_prises - $4, 0)
       WHERE restaurant_id = $1 AND date = $2 AND heure = $3`,
      [restaurantId, date, heure, personnes],
    );
  }

  async inserer(c: pg.PoolClient, r: Omit<Reservation, 'creeLe'>): Promise<Reservation> {
    const { rows } = await c.query<Ligne>(
      `INSERT INTO reservations (id, restaurant_id, restaurant_nom, client_id, date, heure, personnes, note, statut,
         contact_nom, contact_telephone)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11) RETURNING ${COLONNES}`,
      [
        r.id,
        r.restaurantId,
        r.restaurantNom,
        r.clientId,
        r.date,
        r.heure,
        r.personnes,
        r.note ?? null,
        r.statut,
        r.clientNom ?? null,
        r.clientTelephone ?? null,
      ],
    );
    return versReservation(rows[0]!);
  }

  async lire(id: string, c?: pg.PoolClient, verrouiller = false): Promise<Reservation | null> {
    const { rows } = await (c ?? this.base.pool).query<Ligne>(
      `SELECT ${COLONNES} FROM reservations WHERE id = $1${verrouiller ? ' FOR UPDATE' : ''}`,
      [id],
    );
    return rows[0] ? versReservation(rows[0]) : null;
  }

  async changerStatut(
    c: pg.PoolClient,
    id: string,
    statut: StatutReservation,
    reponse: ReponseRestaurant = {},
  ): Promise<Reservation> {
    const { rows } = await c.query<Ligne>(
      `UPDATE reservations
       SET statut = $2, table_attribuee = COALESCE($3, table_attribuee),
           message_restaurant = COALESCE($4, message_restaurant), modifie_le = now()
       WHERE id = $1 RETURNING ${COLONNES}`,
      [id, statut, reponse.table ?? null, reponse.message ?? null],
    );
    return versReservation(rows[0]!);
  }

  async historiser(
    c: pg.PoolClient,
    reservationId: string,
    ancien: StatutReservation | null,
    nouveau: StatutReservation,
    parUtilisateurId: string,
  ): Promise<void> {
    await c.query(
      'INSERT INTO historique_statuts (reservation_id, ancien, nouveau, par_utilisateur_id) VALUES ($1, $2, $3, $4)',
      [reservationId, ancien, nouveau, parUtilisateurId],
    );
  }

  /** Marque un événement reçu comme traité ; `false` s'il l'était déjà (règle 6). */
  async marquerTraite(c: pg.PoolClient, id: string, sujet: string): Promise<boolean> {
    const { rowCount } = await c.query(
      'INSERT INTO evenements_traites (id, sujet) VALUES ($1, $2) ON CONFLICT DO NOTHING',
      [id, sujet],
    );
    return rowCount === 1;
  }

  /** Réservations demandées ou confirmées, à partir de `date`, d'un client ou de restaurants. */
  async aVenir(
    c: pg.PoolClient,
    clientId: string,
    restaurantIds: readonly string[],
    date: IsoDate,
  ): Promise<Reservation[]> {
    const { rows } = await c.query<Ligne>(
      `SELECT ${COLONNES} FROM reservations
       WHERE (client_id = $1 OR restaurant_id = ANY ($2::uuid[])) AND date >= $3
         AND statut IN ('demandee', 'confirmee')
       ORDER BY date, heure FOR UPDATE`,
      [clientId, restaurantIds, date],
    );
    return rows.map(versReservation);
  }

  /** Compte supprimé : ses réservations restent dans l'historique du restaurant, sans contact ni note. */
  async anonymiserClient(c: pg.PoolClient, clientId: string): Promise<void> {
    await c.query(
      `UPDATE reservations SET contact_nom = NULL, contact_telephone = NULL, note = NULL
       WHERE client_id = $1`,
      [clientId],
    );
  }

  async listerParClient(clientId: string): Promise<Reservation[]> {
    const { rows } = await this.base.pool.query<Ligne>(
      `SELECT ${COLONNES} FROM reservations WHERE client_id = $1 ORDER BY date DESC, heure DESC, cree_le DESC`,
      [clientId],
    );
    return rows.map(versReservation);
  }

  async listerParRestaurant(restaurantId: string, date?: IsoDate): Promise<Reservation[]> {
    const { rows } = await this.base.pool.query<Ligne>(
      `SELECT ${COLONNES} FROM reservations
       WHERE restaurant_id = $1 AND ($2::date IS NULL OR date = $2::date)
       ORDER BY date, heure, cree_le`,
      [restaurantId, date ?? null],
    );
    return rows.map(versReservation);
  }
}
