import { Injectable } from '@nestjs/common';
import type { Acces } from '@resto/base-mongo';
import type {
  HeureLocale,
  IsoDate,
  MontantXaf,
  StatutPaiement,
  StatutReservation,
} from '@resto/contracts';
import { Base } from '../db/base.js';
import type { DocOccupation, DocReservation } from '../db/collections.js';
import { cleOccupation } from '../domaine/creneaux.js';
import { maintenantLocal, versHeure } from '../domaine/temps.js';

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
  typeTableId: string;
  /** Nom du type de table, figé à la demande ; absent des réservations d'avant les prix. */
  typeTable?: string;
  /** Prix figé à la demande et part de la plateforme ; 0 pour les réservations gratuites d'avant. */
  prix: MontantXaf;
  commission: MontantXaf;
  /** Absent pour une réservation gratuite. */
  statutPaiement?: StatutPaiement;
  /** Limite de paiement ; seulement tant que la demande n'est pas payée. */
  payerAvant?: string;
  creeLe: string;
}

/** Demande que le client n'a pas encore payée : le restaurant ne la voit pas. */
export function aPayer(r: Pick<Reservation, 'statutPaiement'>): boolean {
  return r.statutPaiement === 'en_attente' || r.statutPaiement === 'echoue';
}

/** Ce que le restaurant ajoute en répondant à une demande. */
export interface ReponseRestaurant {
  table?: string;
  message?: string;
}

type Creneau = Pick<Reservation, 'restaurantId' | 'date' | 'heure' | 'typeTableId'>;

const reservations = (a: Acces) => a.col<DocReservation>('reservations');
const occupations = (a: Acces) => a.col<DocOccupation>('occupation_creneaux');
const cleCreneau = (c: Creneau) => [c.restaurantId, c.date, c.heure, c.typeTableId].join('|');

function versReservation(l: DocReservation): Reservation {
  return {
    id: l._id,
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
    typeTableId: l.type_table_id,
    ...(l.type_table !== null ? { typeTable: l.type_table } : {}),
    prix: l.prix,
    commission: l.commission,
    ...(l.statut_paiement !== null ? { statutPaiement: l.statut_paiement } : {}),
    ...(l.payer_avant !== null &&
    l.statut === 'demandee' &&
    (l.statut_paiement === 'en_attente' || l.statut_paiement === 'echoue')
      ? { payerAvant: l.payer_avant.toISOString() }
      : {}),
    creeLe: l.cree_le.toISOString(),
  };
}

@Injectable()
export class DepotReservations {
  constructor(readonly base: Base) {}

  /** Personnes placées par heure de début et type de table (`cleOccupation`), pour une date. */
  async occupation(restaurantId: string, date: IsoDate): Promise<Map<string, number>> {
    const docs = await occupations(this.base.acces).trouver({ restaurant_id: restaurantId, date });
    return new Map(docs.map((r) => [cleOccupation(r.heure, r.type_table_id), r.places_prises]));
  }

  /**
   * Prend `personnes` places d'un type de table sur le créneau si la capacité le permet. Tout se joue sur
   * un seul document : deux réservations simultanées s'y suivent et ne peuvent pas dépasser `capacite`.
   * Renvoie `false` si le créneau est complet.
   */
  async prendrePlaces(
    c: Acces,
    creneau: Creneau,
    personnes: number,
    capacite: number,
  ): Promise<boolean> {
    if (personnes > capacite) return false;
    const _id = cleCreneau(creneau);
    const prises = await occupations(c).modifier(
      { _id, places_prises: { $lte: capacite - personnes } },
      { $inc: { places_prises: personnes } },
    );
    if (prises === 1) return true;
    // Premier client du créneau, ou créneau complet (le document existe déjà).
    return occupations(c).insererSiAbsent({
      _id,
      restaurant_id: creneau.restaurantId,
      date: creneau.date,
      heure: creneau.heure,
      type_table_id: creneau.typeTableId,
      places_prises: personnes,
    });
  }

  async rendrePlaces(c: Acces, r: Creneau & Pick<Reservation, 'personnes'>): Promise<void> {
    await occupations(c).modifier({ _id: cleCreneau(r) }, [
      { $set: { places_prises: { $max: [{ $subtract: ['$places_prises', r.personnes] }, 0] } } },
    ]);
  }

  async inserer(
    c: Acces,
    r: Omit<Reservation, 'creeLe'>,
    parUtilisateurId: string,
  ): Promise<Reservation> {
    const maintenant = new Date();
    const doc: DocReservation = {
      _id: r.id,
      restaurant_id: r.restaurantId,
      restaurant_nom: r.restaurantNom,
      client_id: r.clientId,
      contact_nom: r.clientNom ?? null,
      contact_telephone: r.clientTelephone ?? null,
      date: r.date,
      heure: r.heure,
      personnes: r.personnes,
      note: r.note ?? null,
      table_attribuee: null,
      message_restaurant: null,
      statut: r.statut,
      type_table_id: r.typeTableId,
      type_table: r.typeTable ?? null,
      prix: r.prix,
      commission: r.commission,
      statut_paiement: r.statutPaiement ?? null,
      payer_avant: r.payerAvant ? new Date(r.payerAvant) : null,
      historique: [
        {
          ancien: null,
          nouveau: r.statut,
          par_utilisateur_id: parUtilisateurId,
          le: maintenant,
        },
      ],
      cree_le: maintenant,
      modifie_le: maintenant,
    };
    await reservations(c).inserer(doc);
    return versReservation(doc);
  }

  /** `verrouiller` : réserve le document jusqu'à la fin de la transaction `a`. */
  async lire(id: string, a: Acces = this.base.acces, verrouiller = false) {
    const doc = verrouiller
      ? await reservations(a).verrouiller({ _id: id })
      : await reservations(a).un({ _id: id });
    return doc ? versReservation(doc) : null;
  }

  /** Change le statut et l'ajoute à l'historique. */
  async changerStatut(
    c: Acces,
    r: Pick<Reservation, 'id' | 'statut'>,
    vers: StatutReservation,
    parUtilisateurId: string,
    reponse: ReponseRestaurant = {},
  ): Promise<Reservation> {
    const le = new Date();
    const doc = await reservations(c).modifierEtLire(
      { _id: r.id },
      {
        $set: {
          statut: vers,
          modifie_le: le,
          ...(reponse.table ? { table_attribuee: reponse.table } : {}),
          ...(reponse.message ? { message_restaurant: reponse.message } : {}),
        },
        $push: {
          historique: {
            ancien: r.statut,
            nouveau: vers,
            par_utilisateur_id: parUtilisateurId,
            le,
          },
        },
      },
    );
    return versReservation(doc!);
  }

  async changerPaiement(c: Acces, id: string, statutPaiement: StatutPaiement): Promise<void> {
    await reservations(c).modifier(
      { _id: id },
      { $set: { statut_paiement: statutPaiement, modifie_le: new Date() } },
    );
  }

  /**
   * Demandes à clore par la plateforme : non payées après leur limite, ou payées et restées sans
   * réponse alors que le créneau a commencé avant `debutAvant`.
   */
  async aClore(c: Acces, maintenant: Date, debutAvant: Date, limite = 100): Promise<Reservation[]> {
    // Un créneau commence à la minute pile : avant 10 h 00 min 30 s, c'est avant 10 h 01.
    const borne = maintenantLocal(new Date(debutAvant.getTime() + 59_999));
    const docs = await reservations(c).trouver(
      {
        statut: 'demandee',
        $or: [
          { statut_paiement: { $in: ['en_attente', 'echoue'] }, payer_avant: { $lt: maintenant } },
          { statut_paiement: 'reussi', date: { $lt: borne.date } },
          {
            statut_paiement: 'reussi',
            date: borne.date,
            heure: { $lt: versHeure(borne.minutes) },
          },
        ],
      },
      { sort: { date: 1, heure: 1 }, limit: limite },
    );
    return docs.map(versReservation);
  }

  /** Réservations demandées ou confirmées, à partir de `date`, d'un client ou de restaurants. */
  async aVenir(
    c: Acces,
    clientId: string,
    restaurantIds: readonly string[],
    date: IsoDate,
  ): Promise<Reservation[]> {
    const docs = await reservations(c).trouver(
      {
        $or: [{ client_id: clientId }, { restaurant_id: { $in: restaurantIds } }],
        date: { $gte: date },
        statut: { $in: ['demandee', 'confirmee'] },
      },
      { sort: { date: 1, heure: 1 } },
    );
    return docs.map(versReservation);
  }

  /** Compte supprimé : ses réservations restent dans l'historique du restaurant, sans contact ni note. */
  async anonymiserClient(c: Acces, clientId: string): Promise<void> {
    await reservations(c).modifierTous(
      { client_id: clientId },
      { $set: { contact_nom: null, contact_telephone: null, note: null } },
    );
  }

  async listerParClient(clientId: string): Promise<Reservation[]> {
    const docs = await reservations(this.base.acces).trouver(
      { client_id: clientId },
      { sort: { date: -1, heure: -1, cree_le: -1 } },
    );
    return docs.map(versReservation);
  }

  /** Les demandes que le client n'a pas payées n'y sont pas. */
  async listerParRestaurant(restaurantId: string, date?: IsoDate): Promise<Reservation[]> {
    const docs = await reservations(this.base.acces).trouver(
      {
        restaurant_id: restaurantId,
        ...(date ? { date } : {}),
        statut_paiement: { $in: [null, 'reussi', 'rembourse'] },
      },
      { sort: { date: 1, heure: 1, cree_le: 1 } },
    );
    return docs.map(versReservation);
  }
}
