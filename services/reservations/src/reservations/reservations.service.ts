import { Inject, Injectable } from '@nestjs/common';
import type { Evenement, HeureLocale, IsoDate, StatutReservation } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { creneauxDisponibles, grilleDuJour } from '../domaine/creneaux.js';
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
import { DepotReservations, type ReponseRestaurant, type Reservation } from './depot.js';

/** Horloge injectable, pour tester les règles « pas dans le passé ». */
export const HORLOGE = Symbol('HORLOGE');
export type Horloge = () => Date;

export interface DemandeReservation {
  restaurantId: string;
  date: IsoDate;
  heure: HeureLocale;
  personnes: number;
  /** Au nom de qui, et à quel numéro le restaurant peut joindre le client. */
  clientNom: string;
  clientTelephone: string;
  note?: string;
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
    if (config.statut !== 'valide' || !config.actif || config.placesParCreneau <= 0) {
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
      horaires: config.horaires,
      dureeCreneauMinutes: config.dureeCreneauMinutes,
      placesParCreneau: config.placesParCreneau,
      occupation: await this.depot.occupation(restaurantId, date),
      maintenant,
    }).filter((c) => c.placesRestantes >= personnes);
  }

  async reserver(
    identite: Identite,
    demande: DemandeReservation,
    correlationId?: string,
  ): Promise<Reservation> {
    exigerRole(identite, 'client');
    const config = await this.configOuverte(demande.restaurantId);
    const maintenant = this.horloge();
    if (demande.date < maintenantLocal(maintenant).date) throw new ErreurMetier('DATE_PASSEE');
    const grille = grilleDuJour(demande.date, config.horaires, config.dureeCreneauMinutes);
    if (!grille.includes(demande.heure)) {
      throw new ErreurMetier('CRENEAU_INVALIDE', { creneaux: grille });
    }
    if (estCommence(demande.date, versMinutes(demande.heure)!, maintenant)) {
      throw new ErreurMetier('DATE_PASSEE');
    }

    return this.depot.base.transaction(async (c) => {
      const place = await this.depot.prendrePlaces(
        c,
        demande.restaurantId,
        demande.date,
        demande.heure,
        demande.personnes,
        config.placesParCreneau,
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
      });
      await this.depot.historiser(c, reservation.id, null, 'demandee', identite.utilisateurId);
      await ajouterEvenement(
        c,
        'reservations.reservation.creee',
        {
          reservationId: reservation.id,
          restaurantId: reservation.restaurantId,
          clientId: reservation.clientId,
          date: reservation.date,
          heure: reservation.heure,
          personnes: reservation.personnes,
        },
        correlationId,
      );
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
      // Honorée ou absent seulement une fois le créneau commencé (évite un « absent » saisi la veille).
      if (
        (vers === 'honoree' || vers === 'absent') &&
        !estCommence(r.date, versMinutes(r.heure)!, this.horloge())
      ) {
        throw new ErreurMetier('CRENEAU_NON_COMMENCE');
      }
      const maj = await this.depot.changerStatut(
        c,
        r.id,
        vers,
        acteur === 'gestionnaire' ? reponse : {},
      );
      if (occupe(r.statut) && !occupe(vers)) {
        await this.depot.rendrePlaces(c, r.restaurantId, r.date, r.heure, r.personnes);
      }
      await this.depot.historiser(c, r.id, r.statut, vers, identite.utilisateurId);
      await ajouterEvenement(
        c,
        'reservations.reservation.statut_change',
        {
          reservationId: r.id,
          restaurantId: r.restaurantId,
          clientId: r.clientId,
          ancien: r.statut,
          nouveau: vers,
          parUtilisateurId: identite.utilisateurId,
        },
        correlationId,
      );
      return maj;
    });
  }

  /**
   * Compte supprimé : les réservations à venir du client et de ses restaurants sont annulées
   * (l'autre partie est prévenue par l'événement habituel), puis le contact du client est effacé.
   */
  async surCompteSupprime(
    e: Evenement<'comptes.utilisateur.supprime'>,
  ): Promise<'applique' | 'doublon'> {
    const { utilisateurId, restaurantIds } = e.donnees;
    const { date } = maintenantLocal(this.horloge());
    return this.depot.base.transaction(async (c) => {
      if (!(await this.depot.marquerTraite(c, e.id, e.sujet))) return 'doublon';
      for (const r of await this.depot.aVenir(c, utilisateurId, restaurantIds, date)) {
        await this.depot.changerStatut(c, r.id, 'annulee');
        await this.depot.rendrePlaces(c, r.restaurantId, r.date, r.heure, r.personnes);
        await this.depot.historiser(c, r.id, r.statut, 'annulee', utilisateurId);
        await ajouterEvenement(
          c,
          'reservations.reservation.statut_change',
          {
            reservationId: r.id,
            restaurantId: r.restaurantId,
            clientId: r.clientId,
            ancien: r.statut,
            nouveau: 'annulee',
            parUtilisateurId: utilisateurId,
          },
          e.correlationId,
        );
      }
      await this.depot.anonymiserClient(c, utilisateurId);
      return 'applique';
    });
  }
}
