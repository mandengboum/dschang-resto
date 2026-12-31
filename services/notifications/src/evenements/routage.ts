import type { Evenement, StatutPaiementCommande, SujetEvenement } from '@resto/contracts';
import { STATUTS_COMMANDE_NOTIFIES, type Gabarit } from '../textes/textes.js';

/** Une notification à créer pour un utilisateur. */
export interface Intention {
  utilisateurId: string;
  gabarit: Gabarit;
  lien?: string;
}

export interface RestaurantConnu {
  proprietaireId: string;
  nom?: string;
}

export interface ReservationConnue {
  date: string;
  heure: string;
  personnes: number;
}

/** Ce dont le routage a besoin pour trouver les destinataires (restaurateur, date d'une réservation). */
export interface ContexteRoutage {
  /** `null` : restaurant inconnu de Restaurants. Lève une erreur si Restaurants ne répond pas. */
  restaurant(restaurantId: string): Promise<RestaurantConnu | null>;
  reservation(reservationId: string): Promise<ReservationConnue | null>;
  /** Administrateurs connus de ce service. */
  admins(): Promise<string[]>;
}

/** Sujets consommés par Notifications, par flux émetteur. */
export const SUJETS_ECOUTES = [
  'comptes.utilisateur.cree',
  'comptes.utilisateur.roles_modifies',
  'comptes.utilisateur.supprime',
  'restaurants.restaurant.soumis',
  'restaurants.restaurant.valide',
  'restaurants.restaurant.refuse',
  'restaurants.restaurant.suspendu',
  'commandes.commande.creee',
  'commandes.commande.statut_change',
  'commandes.commande.paiement_change',
  'commandes.commande.estimation_change',
  'commandes.bon.offert',
  'reservations.reservation.creee',
  'reservations.reservation.statut_change',
  'livraisons.livreur.inscrit',
  'livraisons.livreur.statut_change',
  'livraisons.avertissement.donne',
  'livraisons.avertissement.conteste',
  'livraisons.avertissement.tranche',
  'livraisons.prime.a_verser',
  'livraisons.collaboration.demandee',
  'livraisons.collaboration.acceptee',
  'livraisons.collaboration.refusee',
  'livraisons.course.statut_change',
  'livraisons.course.plat_remis',
  'livraisons.course.code_bloque',
  'livraisons.probleme.signale',
  'livraisons.reclamation.ouverte',
  'livraisons.reclamation.tranchee',
  'paiements.versement.reussi',
  'paiements.versement.echoue',
  'paiements.prime.reussi',
  'paiements.prime.echoue',
  'avis.avis.publie',
  'avis.reponse.publiee',
  'avis.commentaire.publie',
  'avis.livreur.note',
  'avis.contenu.signale',
  'avis.contenu.retire',
  'notifications.annonce.publiee',
] as const satisfies readonly SujetEvenement[];

const TYPES_PAIEMENT: Partial<
  Record<StatutPaiementCommande, 'paiement_reussi' | 'paiement_echoue' | 'paiement_rembourse'>
> = {
  reussi: 'paiement_reussi',
  echoue: 'paiement_echoue',
  rembourse: 'paiement_rembourse',
};

export type SujetEcoute = (typeof SUJETS_ECOUTES)[number];

const nomDe = async (ctx: ContexteRoutage, restaurantId: string) =>
  (await ctx.restaurant(restaurantId).catch(() => null))?.nom;

/**
 * Destinataires et contenu des notifications d'un événement. Les annonces (diffusées à un rôle)
 * et la tenue des tables locales sont traitées à part, dans `TraitementEvenements`.
 */
export async function router(e: Evenement, ctx: ContexteRoutage): Promise<Intention[]> {
  const pourProprietaire = async (restaurantId: string, gabarit: Gabarit, lien?: string) => {
    const r = await ctx.restaurant(restaurantId);
    return r ? [{ utilisateurId: r.proprietaireId, gabarit, ...(lien ? { lien } : {}) }] : [];
  };

  const pourAdmins = async (gabarit: Gabarit, lien: string) =>
    (await ctx.admins()).map((utilisateurId) => ({ utilisateurId, gabarit, lien }));

  switch (e.sujet) {
    case 'restaurants.restaurant.soumis': {
      const d = (e as Evenement<'restaurants.restaurant.soumis'>).donnees;
      return pourAdmins(
        { type: 'restaurant_a_valider', restaurant: d.nom },
        `/restaurants/${d.restaurantId}`,
      );
    }
    case 'restaurants.restaurant.valide':
    case 'restaurants.restaurant.refuse':
    case 'restaurants.restaurant.suspendu': {
      const d = (e as Evenement<'restaurants.restaurant.refuse'>).donnees;
      const restaurant = await nomDe(ctx, d.restaurantId);
      const decision = e.sujet.split('.')[2] as 'valide' | 'refuse' | 'suspendu';
      return [
        {
          utilisateurId: d.proprietaireId,
          gabarit: {
            type: 'restaurant_decide',
            decision,
            ...(restaurant ? { restaurant } : {}),
            ...(d.motif ? { motif: d.motif } : {}),
          },
          lien: `/restaurants/${d.restaurantId}`,
        },
      ];
    }
    case 'livraisons.livreur.inscrit': {
      const d = (e as Evenement<'livraisons.livreur.inscrit'>).donnees;
      // Un livreur ajouté par un restaurant est validé d'office.
      if (d.type !== 'independant') return [];
      return pourAdmins({ type: 'livreur_a_valider' }, `/livreurs/${d.livreurId}`);
    }
    case 'livraisons.livreur.statut_change': {
      const d = (e as Evenement<'livraisons.livreur.statut_change'>).donnees;
      if (d.nouveau === 'en_attente') return [];
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: { type: 'livreur_decide', decision: d.nouveau },
          lien: `/livreurs/${d.livreurId}`,
        },
      ];
    }
    case 'commandes.commande.creee': {
      const d = (e as Evenement<'commandes.commande.creee'>).donnees;
      return pourProprietaire(
        d.restaurantId,
        { type: 'commande_nouvelle', mode: d.mode, total: d.total },
        `/commandes/${d.commandeId}`,
      );
    }
    case 'commandes.commande.statut_change': {
      const d = (e as Evenement<'commandes.commande.statut_change'>).donnees;
      const lien = `/commandes/${d.commandeId}`;
      // Le client a annulé lui-même : c'est le restaurateur qu'il faut prévenir.
      if (d.nouveau === 'annulee' && d.parUtilisateurId === d.clientId) {
        return pourProprietaire(d.restaurantId, { type: 'commande_annulee_client' }, lien);
      }
      if (!STATUTS_COMMANDE_NOTIFIES.includes(d.nouveau)) return [];
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.clientId,
          gabarit: {
            type: 'commande_statut',
            nouveau: d.nouveau,
            ...(restaurant ? { restaurant } : {}),
            ...(d.motif ? { motif: d.motif } : {}),
            ...(d.mode === 'emporter' ? { aEmporter: true } : {}),
          },
          lien,
        },
      ];
    }
    case 'commandes.commande.paiement_change': {
      const d = (e as Evenement<'commandes.commande.paiement_change'>).donnees;
      // Espèces encaissées à la remise : pas de notification de paiement.
      if (d.ancien === 'a_encaisser') return [];
      const type = TYPES_PAIEMENT[d.nouveau];
      if (!type) return [];
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        // Le restaurant est prévenu aussi : le remboursement change ses ventes.
        ...(type === 'paiement_rembourse'
          ? await pourProprietaire(
              d.restaurantId,
              { type: 'commande_remboursee' },
              `/commandes/${d.commandeId}`,
            )
          : []),
        {
          utilisateurId: d.clientId,
          gabarit: {
            type,
            ...(restaurant ? { restaurant } : {}),
          },
          lien: `/commandes/${d.commandeId}`,
        },
      ];
    }
    case 'commandes.commande.estimation_change': {
      const d = (e as Evenement<'commandes.commande.estimation_change'>).donnees;
      // À l'acceptation, le client reçoit déjà « votre commande a été acceptée ».
      if (d.cause === 'acceptation') return [];
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.clientId,
          gabarit: {
            type: 'commande_retard',
            cause: d.cause,
            arriveeVers: d.arriveeVers,
            ...(restaurant ? { restaurant } : {}),
          },
          lien: `/commandes/${d.commandeId}`,
        },
      ];
    }
    case 'commandes.bon.offert': {
      const d = (e as Evenement<'commandes.bon.offert'>).donnees;
      const lien = `/commandes/${d.commandeId}`;
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.clientId,
          gabarit: {
            type: 'bon_offert',
            montant: d.montant,
            expireLe: d.expireLe,
            ...(restaurant ? { restaurant } : {}),
          },
          lien,
        },
        ...(d.aCharge === 'restaurant'
          ? await pourProprietaire(
              d.restaurantId,
              { type: 'bon_a_charge', montant: d.montant, minutes: d.minutes },
              lien,
            )
          : []),
      ];
    }
    case 'livraisons.avertissement.donne': {
      const d = (e as Evenement<'livraisons.avertissement.donne'>).donnees;
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: {
            type: 'avertissement',
            minutes: d.minutes,
            ...(d.restants !== undefined ? { restants: d.restants } : {}),
            ...(d.coursesParJour !== undefined ? { coursesParJour: d.coursesParJour } : {}),
          },
          lien: '/livreurs/moi/ponctualite',
        },
      ];
    }
    case 'livraisons.avertissement.conteste': {
      const d = (e as Evenement<'livraisons.avertissement.conteste'>).donnees;
      return pourAdmins({ type: 'raison_a_examiner', motif: d.motif }, '/avertissements');
    }
    case 'livraisons.avertissement.tranche': {
      const d = (e as Evenement<'livraisons.avertissement.tranche'>).donnees;
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: { type: 'raison_tranchee', annule: d.annule },
          lien: '/livreurs/moi/ponctualite',
        },
      ];
    }
    case 'livraisons.prime.a_verser': {
      const d = (e as Evenement<'livraisons.prime.a_verser'>).donnees;
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: { type: 'prime_gagnee', montant: d.montant, livraisons: d.livraisons },
          lien: '/livreurs/moi/ponctualite',
        },
      ];
    }
    case 'reservations.reservation.creee': {
      const d = (e as Evenement<'reservations.reservation.creee'>).donnees;
      return pourProprietaire(
        d.restaurantId,
        {
          type: 'reservation_nouvelle',
          date: d.date,
          heure: d.heure,
          personnes: d.personnes,
          ...(d.typeTable ? { typeTable: d.typeTable } : {}),
        },
        `/reservations/${d.reservationId}`,
      );
    }
    case 'reservations.reservation.statut_change': {
      const d = (e as Evenement<'reservations.reservation.statut_change'>).donnees;
      const lien = `/reservations/${d.reservationId}`;
      const resa = await ctx.reservation(d.reservationId);
      const quand = resa ? { date: resa.date, heure: resa.heure } : {};
      if (d.nouveau === 'annulee' && d.parUtilisateurId === d.clientId) {
        return pourProprietaire(
          d.restaurantId,
          { type: 'reservation_annulee_client', ...quand },
          lien,
        );
      }
      if (!['confirmee', 'refusee', 'annulee'].includes(d.nouveau)) return [];
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.clientId,
          gabarit: {
            type: 'reservation_statut',
            nouveau: d.nouveau,
            ...(d.rembourse ? { rembourse: true } : {}),
            ...(restaurant ? { restaurant } : {}),
            ...quand,
          },
          lien,
        },
      ];
    }
    case 'livraisons.course.statut_change': {
      const d = (e as Evenement<'livraisons.course.statut_change'>).donnees;
      // Refus ou abandon par le livreur lui-même : le restaurateur doit en choisir un autre.
      if (d.nouveau === 'a_attribuer' && d.livreurId && d.parUtilisateurId === d.livreurId) {
        return pourProprietaire(
          d.restaurantId,
          { type: 'course_refusee' },
          `/commandes/${d.commandeId}`,
        );
      }
      const restaurant = await nomDe(ctx, d.restaurantId);
      if (d.nouveau === 'non_remise' && d.probleme) {
        const lien = `/commandes/${d.commandeId}`;
        return [
          {
            utilisateurId: d.clientId,
            gabarit: {
              type: 'livraison_non_remise',
              probleme: d.probleme,
              ...(restaurant ? { restaurant } : {}),
            },
            lien,
          },
          ...(await pourProprietaire(
            d.restaurantId,
            { type: 'course_non_remise', probleme: d.probleme },
            lien,
          )),
        ];
      }
      if (d.nouveau !== 'proposee' || !d.livreurId) return [];
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: { type: 'course_proposee', ...(restaurant ? { restaurant } : {}) },
          lien: `/commandes/${d.commandeId}/course`,
        },
      ];
    }
    case 'livraisons.course.plat_remis': {
      const d = (e as Evenement<'livraisons.course.plat_remis'>).donnees;
      if (d.dejaRecupere) return [];
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: { type: 'plat_remis', ...(restaurant ? { restaurant } : {}) },
          lien: `/commandes/${d.commandeId}/course`,
        },
      ];
    }
    case 'livraisons.course.code_bloque': {
      const d = (e as Evenement<'livraisons.course.code_bloque'>).donnees;
      return pourProprietaire(
        d.restaurantId,
        { type: 'code_bloque' },
        `/commandes/${d.commandeId}`,
      );
    }
    case 'livraisons.probleme.signale': {
      const d = (e as Evenement<'livraisons.probleme.signale'>).donnees;
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.clientId,
          gabarit: {
            type: 'livraison_probleme',
            echeance: d.echeance,
            ...(restaurant ? { restaurant } : {}),
          },
          lien: `/commandes/${d.commandeId}`,
        },
      ];
    }
    case 'livraisons.reclamation.ouverte': {
      const d = (e as Evenement<'livraisons.reclamation.ouverte'>).donnees;
      const lien = `/commandes/${d.commandeId}`;
      return [
        ...(await pourProprietaire(
          d.restaurantId,
          { type: 'reclamation_ouverte', motif: d.motif },
          lien,
        )),
        ...(await pourAdmins({ type: 'reclamation_a_trancher', motif: d.motif }, lien)),
      ];
    }
    case 'livraisons.reclamation.tranchee': {
      const d = (e as Evenement<'livraisons.reclamation.tranchee'>).donnees;
      return [
        {
          utilisateurId: d.clientId,
          gabarit: {
            type: 'reclamation_tranchee',
            acceptee: d.decision === 'acceptee',
            remboursee: d.rembourser,
            ...(d.reponse ? { reponse: d.reponse } : {}),
          },
          lien: `/commandes/${d.commandeId}`,
        },
      ];
    }
    case 'paiements.versement.reussi':
    case 'paiements.versement.echoue': {
      const d = (e as Evenement<'paiements.versement.reussi'>).donnees;
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: {
            type: e.sujet === 'paiements.versement.reussi' ? 'gain_verse' : 'gain_bloque',
            montant: d.montant,
          },
          lien: `/commandes/${d.commandeId}/course`,
        },
      ];
    }
    case 'paiements.prime.reussi':
    case 'paiements.prime.echoue': {
      const d = (e as Evenement<'paiements.prime.reussi'>).donnees;
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: {
            type: e.sujet === 'paiements.prime.reussi' ? 'prime_versee' : 'prime_bloquee',
            montant: d.montant,
          },
          lien: '/livreurs/moi/ponctualite',
        },
      ];
    }
    case 'livraisons.collaboration.demandee': {
      const d = (e as Evenement<'livraisons.collaboration.demandee'>).donnees;
      return pourProprietaire(
        d.restaurantId,
        { type: 'collaboration_demandee' },
        `/collaborations/${d.collaborationId}`,
      );
    }
    case 'livraisons.collaboration.acceptee':
    case 'livraisons.collaboration.refusee': {
      const d = (e as Evenement<'livraisons.collaboration.acceptee'>).donnees;
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: {
            type: 'collaboration_decidee',
            acceptee: e.sujet === 'livraisons.collaboration.acceptee',
            ...(restaurant ? { restaurant } : {}),
          },
          lien: `/collaborations/${d.collaborationId}`,
        },
      ];
    }
    case 'avis.avis.publie': {
      const d = (e as Evenement<'avis.avis.publie'>).donnees;
      return pourProprietaire(
        d.restaurantId,
        { type: 'avis_publie', note: d.note },
        `/restaurants/${d.restaurantId}/avis`,
      );
    }
    case 'avis.reponse.publiee': {
      const d = (e as Evenement<'avis.reponse.publiee'>).donnees;
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.clientId,
          gabarit: { type: 'avis_reponse', ...(restaurant ? { restaurant } : {}) },
          lien: `/restaurants/${d.restaurantId}/avis`,
        },
      ];
    }
    case 'avis.commentaire.publie': {
      const d = (e as Evenement<'avis.commentaire.publie'>).donnees;
      const lien = `/restaurants/${d.restaurantId}/avis`;
      const plat = d.platNom ? { plat: d.platNom } : {};
      const auRestaurant = d.parRestaurant
        ? []
        : await pourProprietaire(
            d.restaurantId,
            { type: 'commentaire_nouveau', reponse: d.parentAuteurId !== undefined, ...plat },
            lien,
          );
      const parent = d.parentAuteurId;
      // Répondre à soi-même, ou au restaurant déjà prévenu : pas de seconde notification.
      if (!parent || parent === d.auteurId || auRestaurant.some((n) => n.utilisateurId === parent))
        return auRestaurant;
      return [
        ...auRestaurant,
        { utilisateurId: parent, gabarit: { type: 'commentaire_reponse', ...plat }, lien },
      ];
    }
    case 'avis.livreur.note': {
      const d = (e as Evenement<'avis.livreur.note'>).donnees;
      const restaurant = await nomDe(ctx, d.restaurantId);
      return [
        {
          utilisateurId: d.livreurId,
          gabarit: { type: 'livreur_note', note: d.note, ...(restaurant ? { restaurant } : {}) },
          lien: `/livreurs/${d.livreurId}`,
        },
      ];
    }
    case 'avis.contenu.signale':
      return pourAdmins({ type: 'contenu_signale' }, '/admin/avis');
    case 'avis.contenu.retire': {
      const d = (e as Evenement<'avis.contenu.retire'>).donnees;
      return [
        {
          utilisateurId: d.auteurId,
          gabarit: { type: 'contenu_retire', motif: d.motif },
          lien: `/restaurants/${d.restaurantId}/avis`,
        },
      ];
    }
    default:
      return [];
  }
}
