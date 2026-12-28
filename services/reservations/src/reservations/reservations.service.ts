import { Inject, Injectable } from '@nestjs/common';
import {
  COMMISSION_RESERVATION,
  UTILISATEUR_SYSTEME,
  type Evenement,
  type HeureLocale,
  type IsoDate,
  type StatutReservation,
} from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import type pg from 'pg';
import { creneauxDisponibles, tranchesDuJour } from '../domaine/creneaux.js';
import { acteurPermis, occupe, transitionAutorisee, type Acteur } from '../domaine/statuts.js';
import { estCommence, maintenantLocal, versMinutes } from '../domaine/temps.js';
import { ajouterEvenement } from '../evenements/outbox.js';
import { ErreurMetier } from '../http/erreurs.js';
import { estAdmin, exigerRole, type Identite } from '../http/identite.js';
import {
  SOURCE_RESTAURANTS,
  type ConfigReservation,
  type SourceRestaurants,
} from '../restaurants/source-restaurants.js';
import { aPayer, DepotReservations, type ReponseRestaurant, type Reservation } from './depot.js';

/** Horloge injectable, pour tester les règles « pas dans le passé ». */
export const HORLOGE = Symbol('HORLOGE');
export type Horloge = () => Date;

/** Temps laissé au client pour payer ; les places sont gardées pendant ce temps. */
export const DELAI_PAIEMENT_MS = 30 * 60_000;
/** Une demande payée restée sans réponse ce temps après le début du créneau est refusée et remboursée. */
export const DELAI_REPONSE_MS = 2 * 60 * 60_000;

export type EvenementPaiementReservation = Evenement<
  | 'paiements.reservation.initie'
  | 'paiements.reservation.reussi'
  | 'paiements.reservation.echoue'
  | 'paiements.reservation.rembourse'
>;

export interface DemandeReservation {
  restaurantId: string;
  date: IsoDate;
  heure: HeureLocale;
  personnes: number;
  /** Au nom de qui, et à quel numéro le restaurant peut joindre le client. */
  clientNom: string;
  clientTelephone: string;
  note?: string;
  /** Facultatif si le restaurant n'a qu'un type de table. */
  typeTableId?: string;
}

@Injectable()
export class ReservationsService {
  constructor(
    private readonly depot: DepotReservations,
    @Inject(SOURCE_RESTAURANTS) private readonly restaurants: SourceRestaurants,
    @Inject(HORLOGE) private readonly horloge: Horloge,
  ) {}

  /** Configuration d'un restaurant qui accepte les réservations, sinon 404 ou 409. */
  private async configOuverte(restaurantId: string): Promise<ConfigReservation> {
    const config = await this.restaurants.configReservation(restaurantId);
    if (!config) throw new ErreurMetier('RESTAURANT_INTROUVABLE');
    if (config.statut !== 'valide' || !config.actif || !config.typesTable.length) {
      throw new ErreurMetier('RESERVATIONS_FERMEES');
    }
    return config;
  }

  /** Restaurateur propriétaire du restaurant, ou admin. */
  private async exigerGestionnaire(identite: Identite, restaurantId: string): Promise<void> {
    exigerRole(identite, 'restaurateur', 'admin');
    if (estAdmin(identite)) return;
    if (!(await this.restaurants.estProprietaire(restaurantId, identite.utilisateurId))) {
      throw new ErreurMetier('NON_PROPRIETAIRE');
    }
  }

  async listerCreneaux(restaurantId: string, date: IsoDate, personnes: number) {
    const config = await this.configOuverte(restaurantId);
    const maintenant = this.horloge();
    if (date < maintenantLocal(maintenant).date) return [];
    return creneauxDisponibles({
      date,
      config,
      occupation: await this.depot.occupation(restaurantId, date),
      maintenant,
    }).filter((c) => c.placesRestantes >= personnes);
  }

  async reserver(identite: Identite, demande: DemandeReservation): Promise<Reservation> {
    exigerRole(identite, 'client');
    const config = await this.configOuverte(demande.restaurantId);
    const maintenant = this.horloge();
    if (demande.date < maintenantLocal(maintenant).date) throw new ErreurMetier('DATE_PASSEE');
    const grille = tranchesDuJour(demande.date, config).map((t) => t.heure);
    if (!grille.includes(demande.heure)) {
      throw new ErreurMetier('CRENEAU_INVALIDE', { creneaux: grille });
    }
    if (estCommence(demande.date, versMinutes(demande.heure)!, maintenant)) {
      throw new ErreurMetier('DATE_PASSEE');
    }

    const type = demande.typeTableId
      ? config.typesTable.find((t) => t.id === demande.typeTableId)
      : config.typesTable.length === 1
        ? config.typesTable[0]
        : undefined;
    if (!type) throw new ErreurMetier('TYPE_TABLE_INVALIDE', { typesTable: config.typesTable });

    // La demande est annoncée au restaurant (`creee`) une fois payée : voir `surPaiement`.
    return this.depot.base.transaction(async (c) => {
      const place = await this.depot.prendrePlaces(
        c,
        demande.restaurantId,
        demande.date,
        demande.heure,
        type.id,
        demande.personnes,
        type.places,
      );
      if (!place) throw new ErreurMetier('CRENEAU_COMPLET');
      const reservation = await this.depot.inserer(c, {
        id: randomUUID(),
        restaurantId: demande.restaurantId,
        restaurantNom: config.nom,
        clientId: identite.utilisateurId,
        clientNom: demande.clientNom,
        clientTelephone: demande.clientTelephone,
        date: demande.date,
        heure: demande.heure,
        personnes: demande.personnes,
        ...(demande.note ? { note: demande.note } : {}),
        statut: 'demandee',
        typeTableId: type.id,
        typeTable: type.nom,
        prix: type.prix,
        commission: COMMISSION_RESERVATION,
        statutPaiement: 'en_attente',
        payerAvant: new Date(maintenant.getTime() + DELAI_PAIEMENT_MS).toISOString(),
      });
      await this.depot.historiser(c, reservation.id, null, 'demandee', identite.utilisateurId);
      return reservation;
    });
  }

  listerMesReservations(identite: Identite): Promise<Reservation[]> {
    return this.depot.listerParClient(identite.utilisateurId);
  }

  async listerReservationsRestaurant(identite: Identite, restaurantId: string, date?: IsoDate) {
    await this.exigerGestionnaire(identite, restaurantId);
    return this.depot.listerParRestaurant(restaurantId, date);
  }

  async changerStatut(
    identite: Identite,
    reservationId: string,
    vers: StatutReservation,
    reponse: ReponseRestaurant = {},
    correlationId?: string,
  ): Promise<Reservation> {
    const actuelle = await this.depot.lire(reservationId);
    if (!actuelle) throw new ErreurMetier('RESERVATION_INTROUVABLE');

    // Droits, vérifiés hors transaction pour ne pas garder de verrou pendant la requête NATS.
    const estClient = actuelle.clientId === identite.utilisateurId;
    const gestionnairePossible = identite.roles.some((r) => r === 'restaurateur' || r === 'admin');
    let acteur: Acteur;
    if (estClient && (vers === 'annulee' || !gestionnairePossible)) {
      acteur = 'client';
    } else if (gestionnairePossible) {
      await this.exigerGestionnaire(identite, actuelle.restaurantId);
      acteur = 'gestionnaire';
    } else {
      // Ni le client de la réservation, ni un gestionnaire : on ne révèle pas son existence.
      throw new ErreurMetier('RESERVATION_INTROUVABLE');
    }
    if (!acteurPermis(acteur, vers))
      throw new ErreurMetier('ROLE_REQUIS', { roles: ['restaurateur'] });

    return this.depot.base.transaction(async (c) => {
      const r = (await this.depot.lire(reservationId, c, true))!;
      if (!transitionAutorisee(r.statut, vers)) {
        throw new ErreurMetier('TRANSITION_INTERDITE', { de: r.statut, vers });
      }
      if (vers !== 'annulee' && aPayer(r)) throw new ErreurMetier('PAIEMENT_EN_ATTENTE');
      // Honorée ou absent seulement une fois le créneau commencé (évite un « absent » saisi la veille).
      if (
        (vers === 'honoree' || vers === 'absent') &&
        !estCommence(r.date, versMinutes(r.heure)!, this.horloge())
      ) {
        throw new ErreurMetier('CRENEAU_NON_COMMENCE');
      }
      return this.appliquerStatut(c, r, vers, identite.utilisateurId, {
        parClient: acteur === 'client',
        reponse: acteur === 'gestionnaire' ? reponse : {},
        correlationId,
      });
    });
  }

  /**
   * Change le statut dans la transaction : places rendues, historique, événement. Une réservation
   * payée que le client n'a pas annulée lui-même est remboursée en entier si elle n'a pas lieu.
   */
  private async appliquerStatut(
    c: pg.PoolClient,
    r: Reservation,
    vers: StatutReservation,
    parUtilisateurId: string,
    o: { parClient: boolean; reponse?: ReponseRestaurant; correlationId?: string | undefined },
  ): Promise<Reservation> {
    const maj = await this.depot.changerStatut(c, r.id, vers, o.reponse);
    if (occupe(r.statut) && !occupe(vers)) await this.depot.rendrePlaces(c, r);
    await this.depot.historiser(c, r.id, r.statut, vers, parUtilisateurId);
    // Jamais payée, donc jamais annoncée : rien à dire au restaurant.
    if (aPayer(r)) return maj;
    const rembourse =
      (vers === 'refusee' || vers === 'annulee') && !o.parClient && r.statutPaiement === 'reussi';
    await ajouterEvenement(
      c,
      'reservations.reservation.statut_change',
      {
        reservationId: r.id,
        restaurantId: r.restaurantId,
        clientId: r.clientId,
        ancien: r.statut,
        nouveau: vers,
        parUtilisateurId,
        ...(rembourse ? { rembourse } : {}),
      },
      o.correlationId,
    );
    if (rembourse) await this.demanderRemboursement(c, r, o.correlationId);
    return maj;
  }

  private demanderRemboursement(c: pg.PoolClient, r: Reservation, correlationId?: string) {
    return ajouterEvenement(
      c,
      'reservations.reservation.a_rembourser',
      {
        reservationId: r.id,
        restaurantId: r.restaurantId,
        clientId: r.clientId,
        montant: r.prix,
      },
      correlationId,
    );
  }

  /** Paiements → Réservations : prix à encaisser ; `null` si ce client n'a pas cette réservation. */
  async montant(reservationId: string, clientId: string) {
    const r = await this.depot.lire(reservationId);
    if (!r || r.clientId !== clientId.toLowerCase()) return null;
    const aTemps = !r.payerAvant || new Date(r.payerAvant) > this.horloge();
    return { total: r.prix, payable: r.statut === 'demandee' && aPayer(r) && aTemps };
  }

  /**
   * Suit le paiement. Réussi, il annonce la demande au restaurant ; arrivé trop tard (demande déjà
   * annulée ou expirée), il est rendu au client. Un paiement réussi n'est écrasé que par son
   * remboursement, même si les messages arrivent dans le désordre.
   */
  async surPaiement(e: EvenementPaiementReservation): Promise<'applique' | 'doublon' | 'ignore'> {
    return this.depot.base.transaction(async (c) => {
      if (!(await this.depot.marquerTraite(c, e.id, e.sujet))) return 'doublon';
      const r = await this.depot.lire(e.donnees.reservationId, c, true);
      if (!r) return 'ignore';
      if (e.sujet === 'paiements.reservation.rembourse') {
        await this.depot.changerPaiement(c, r.id, 'rembourse');
        return 'applique';
      }
      if (!aPayer(r)) return 'ignore';
      if (e.sujet !== 'paiements.reservation.reussi') {
        const statut = e.sujet === 'paiements.reservation.initie' ? 'en_attente' : 'echoue';
        await this.depot.changerPaiement(c, r.id, statut);
        return 'applique';
      }
      await this.depot.changerPaiement(c, r.id, 'reussi');
      if (r.statut !== 'demandee') {
        await this.demanderRemboursement(c, r, e.correlationId);
        return 'applique';
      }
      await ajouterEvenement(
        c,
        'reservations.reservation.creee',
        {
          reservationId: r.id,
          restaurantId: r.restaurantId,
          clientId: r.clientId,
          date: r.date,
          heure: r.heure,
          personnes: r.personnes,
          ...(r.typeTable ? { typeTable: r.typeTable } : {}),
          prix: r.prix,
          commission: r.commission,
        },
        e.correlationId,
      );
      return 'applique';
    });
  }

  /**
   * Libère les places des demandes non payées à temps, et refuse (avec remboursement) les demandes
   * payées auxquelles le restaurant n'a pas répondu. Renvoie le nombre de demandes closes.
   */
  async cloreSansSuite(): Promise<number> {
    const maintenant = this.horloge();
    return this.depot.base.transaction(async (c) => {
      const liste = await this.depot.aClore(
        c,
        maintenant,
        new Date(maintenant.getTime() - DELAI_REPONSE_MS),
      );
      for (const r of liste) {
        await this.appliquerStatut(c, r, aPayer(r) ? 'annulee' : 'refusee', UTILISATEUR_SYSTEME, {
          parClient: false,
        });
      }
      return liste.length;
    });
  }

  /**
   * Compte supprimé : les réservations à venir du client et de ses restaurants sont annulées
   * (l'autre partie est prévenue par l'événement habituel ; les clients d'un restaurant retiré sont
   * remboursés), puis le contact du client est effacé.
   */
  async surCompteSupprime(
    e: Evenement<'comptes.utilisateur.supprime'>,
  ): Promise<'applique' | 'doublon'> {
    const { utilisateurId, restaurantIds } = e.donnees;
    const { date } = maintenantLocal(this.horloge());
    return this.depot.base.transaction(async (c) => {
      if (!(await this.depot.marquerTraite(c, e.id, e.sujet))) return 'doublon';
      for (const r of await this.depot.aVenir(c, utilisateurId, restaurantIds, date)) {
        await this.appliquerStatut(c, r, 'annulee', utilisateurId, {
          parClient: r.clientId === utilisateurId,
          correlationId: e.correlationId,
        });
      }
      await this.depot.anonymiserClient(c, utilisateurId);
      return 'applique';
    });
  }
}
