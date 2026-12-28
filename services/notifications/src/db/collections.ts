import {
  booleen,
  entier,
  instant,
  jour,
  liste,
  ouNul,
  parmi,
  texte,
  uuid,
  type Collection,
} from '@resto/base-mongo';
import type { Langue, Role } from '@resto/contracts';

/**
 * Appareil Firebase Cloud Messaging ; `_id` est son jeton. Un jeton appartient à un seul utilisateur
 * (le dernier qui l'a enregistré).
 */
export interface DocAppareil {
  _id: string;
  utilisateur_id: string;
  plateforme: string;
  cree_le: Date;
  maj_le: Date;
}

/** Notification de la boîte : texte déjà composé dans la langue du destinataire. */
export interface DocNotification {
  _id: string;
  utilisateur_id: string;
  type: string;
  titre: string;
  texte: string;
  lien: string | null;
  lue: boolean;
  /** Événement d'origine (ou rappel, ou annonce) : un seul exemplaire par destinataire. */
  origine: string;
  cree_le: Date;
}

/** Utilisateur connu, pour la langue de secours et le ciblage des annonces par rôle. */
export interface DocUtilisateur {
  _id: string;
  roles: Role[];
  langue: Langue | null;
  maj_le: Date;
}

/** Propriétaire d'un restaurant (cache des événements et réponses de Restaurants) ; `_id` : le restaurant. */
export interface DocProprietaire {
  _id: string;
  proprietaire_id: string;
  nom: string | null;
  maj_le: Date;
}

/** Réservation vue passer (date et heure ne sont que dans `reservations.reservation.creee`). */
export interface DocReservation {
  _id: string;
  restaurant_id: string;
  client_id: string;
  date: string;
  heure: string;
  personnes: number;
}

/** Rappel programmé ; `_id` est l'id de la réservation. */
export interface DocRappel {
  _id: string;
  /** Début du créneau : un rappel dont le créneau est passé n'est pas envoyé. */
  creneau_le: Date;
  /** Heure d'envoi (créneau − 2 h). */
  envoyer_le: Date;
  envoye_le: Date | null;
}

/** Annonce de l'admin, distribuée par le consommateur de `notifications.annonce.publiee`. */
export interface DocAnnonce {
  _id: string;
  admin_id: string;
  cible: 'tous' | 'client' | 'restaurateur' | 'livreur';
  titre_fr: string;
  titre_en: string;
  texte_fr: string;
  texte_en: string;
  cree_le: Date;
}

export const COLLECTIONS: Collection[] = [
  {
    nom: 'appareils',
    champs: {
      _id: texte,
      utilisateur_id: uuid,
      plateforme: parmi('android', 'ios', 'web'),
      cree_le: instant,
      maj_le: instant,
    },
    index: [{ key: { utilisateur_id: 1 }, name: 'appareils_utilisateur' }],
  },
  {
    nom: 'notifications',
    champs: {
      _id: uuid,
      utilisateur_id: uuid,
      type: texte,
      titre: texte,
      texte,
      lien: ouNul(texte),
      lue: booleen,
      origine: texte,
      cree_le: instant,
    },
    index: [
      { key: { origine: 1, utilisateur_id: 1 }, name: 'notifications_origine', unique: true },
      { key: { utilisateur_id: 1, cree_le: -1, _id: -1 }, name: 'notifications_boite' },
      { key: { utilisateur_id: 1, lue: 1 }, name: 'notifications_non_lues' },
    ],
  },
  {
    nom: 'utilisateurs',
    champs: {
      _id: uuid,
      roles: liste(texte),
      langue: ouNul(parmi('fr', 'en')),
      maj_le: instant,
    },
    index: [{ key: { roles: 1 }, name: 'utilisateurs_roles' }],
  },
  {
    nom: 'proprietaires',
    champs: { _id: uuid, proprietaire_id: uuid, nom: ouNul(texte), maj_le: instant },
    index: [{ key: { proprietaire_id: 1 }, name: 'proprietaires_utilisateur' }],
  },
  {
    nom: 'reservations',
    champs: {
      _id: uuid,
      restaurant_id: uuid,
      client_id: uuid,
      date: jour,
      heure: texte,
      personnes: entier(1),
    },
    index: [{ key: { client_id: 1 }, name: 'reservations_client' }],
  },
  {
    nom: 'rappels',
    champs: { _id: uuid, creneau_le: instant, envoyer_le: instant, envoye_le: ouNul(instant) },
    index: [{ key: { envoye_le: 1, envoyer_le: 1 }, name: 'rappels_a_envoyer' }],
  },
  {
    nom: 'annonces',
    champs: {
      _id: uuid,
      admin_id: uuid,
      cible: parmi('tous', 'client', 'restaurateur', 'livreur'),
      titre_fr: texte,
      titre_en: texte,
      texte_fr: texte,
      texte_en: texte,
      cree_le: instant,
    },
  },
];
