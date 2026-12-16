import { Injectable } from '@nestjs/common';
import type { HeureLocale, IsoDate, StatutReservation } from '@resto/contracts';
import type pg from 'pg';
import { Base } from '../db/base.js';

/** Objet `Reservation` de l'OpenAPI. `clientNom` reste absent au sprint 1. */
export interface Reservation {
  id: string;
  restaurantId: string;
  restaurantNom: string;
  clientId: string;
  date: IsoDate;
  heure: HeureLocale;
  personnes: number;
  note?: string;
  statut: StatutReservation;
  creeLe: string;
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
  statut: StatutReservation;
  cree_le: Date;
}

const COLONNES =
  'id, restaurant_id, restaurant_nom, client_id, date, heure, personnes, note, statut, cree_le';

function versReservation(l: Ligne): Reservation {
  return {
    id: l.id,
    restaurantId: l.restaurant_id,
    restaurantNom: l.restaurant_nom,
    clientId: l.client_id,
    date: l.date,
    heure: l.heure,
    personnes: l.personnes,
    ...(l.note !== null ? { note: l.note } : {}),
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
      `INSERT INTO reservations (id, restaurant_id, restaurant_nom, client_id, date, heure, personnes, note, statut)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING ${COLONNES}`,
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
  ): Promise<Reservation> {
    const { rows } = await c.query<Ligne>(
      `UPDATE reservations SET statut = $2, modifie_le = now() WHERE id = $1 RETURNING ${COLONNES}`,
      [id, statut],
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
