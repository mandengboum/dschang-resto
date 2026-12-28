import { Injectable, Logger } from '@nestjs/common';
import { marquerTraite, type Acces } from '@resto/base-mongo';
import type { Evenement, Langue } from '@resto/contracts';
import { Resolveur } from '../destinataires/resolveur.js';
import { DepotNotifications, type NotificationEnregistree } from '../notifications/depot.js';
import { Diffuseur } from '../push/diffuseur.js';
import { debutCreneau, heureRappel } from '../rappels/horaire.js';
import { composer } from '../textes/textes.js';
import { router, type ContexteRoutage } from './routage.js';

export type ResultatTraitement = { statut: 'traite' | 'doublon'; notifications: number };

/** Statuts qui mettent fin à une réservation : le rappel éventuel est annulé. */
const FIN_RESERVATION = ['annulee', 'refusee', 'honoree', 'absent'];

/**
 * Traite un événement reçu : tient les tables locales (utilisateurs, propriétaires, réservations,
 * rappels), enregistre les notifications dans la boîte, puis les pousse après validation.
 * Un `id` d'enveloppe déjà traité ne produit rien (règle 6).
 */
@Injectable()
export class TraitementEvenements {
  private readonly logger = new Logger('Evenements');

  constructor(
    private readonly depot: DepotNotifications,
    private readonly resolveur: Resolveur,
    private readonly diffuseur: Diffuseur,
  ) {}

  /** Enregistre puis pousse (pour les appels directs et les tests). */
  async traiter(e: Evenement): Promise<ResultatTraitement> {
    const { resultat, pousser } = await this.enregistrer(e);
    await pousser();
    return resultat;
  }

  /**
   * Enregistre les notifications d'un événement, sans les pousser. Le consommateur acquitte le message
   * dès ce retour, puis appelle `pousser` : une longue diffusion (annonce « tous ») ne dépasse pas l'ack_wait.
   */
  async enregistrer(
    e: Evenement,
  ): Promise<{ resultat: ResultatTraitement; pousser: () => Promise<void> }> {
    const rien = async () => undefined;
    if (await this.depot.dejaTraite(e.id)) {
      return { resultat: { statut: 'doublon', notifications: 0 }, pousser: rien };
    }

    // Destinataires et langues avant la transaction : ces lectures passent par NATS (2 s max).
    const ctx: ContexteRoutage = {
      restaurant: (id) => this.resolveur.restaurant(id),
      reservation: (id) => this.depot.reservation(id),
      admins: () => this.depot.admins(),
    };
    const intentions = await router(e, ctx);
    const langues = new Map<string, Langue>();
    for (const i of intentions) {
      if (!langues.has(i.utilisateurId)) {
        langues.set(i.utilisateurId, await this.resolveur.langue(i.utilisateurId));
      }
    }

    const creees = await this.depot.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return null;
      await this.tenirTables(c, e);
      const liste: NotificationEnregistree[] = [];
      for (const i of intentions) {
        const { titre, texte } = composer(i.gabarit, langues.get(i.utilisateurId)!);
        const n = await this.depot.inserer(c, {
          utilisateurId: i.utilisateurId,
          type: i.gabarit.type,
          titre,
          texte,
          ...(i.lien ? { lien: i.lien } : {}),
          origine: e.id,
        });
        if (n) liste.push(n);
      }
      if (e.sujet === 'notifications.annonce.publiee') {
        const d = (e as Evenement<'notifications.annonce.publiee'>).donnees;
        liste.push(...(await this.depot.diffuserAnnonce(c, d.annonceId)));
      }
      return liste;
    });
    if (!creees) return { resultat: { statut: 'doublon', notifications: 0 }, pousser: rien };
    return {
      resultat: { statut: 'traite', notifications: creees.length },
      pousser: () => this.diffuseur.pousser(creees),
    };
  }

  /** Tables locales tenues à partir des événements, dans la transaction de l'idempotence. */
  private async tenirTables(c: Acces, e: Evenement) {
    switch (e.sujet) {
      case 'comptes.utilisateur.cree': {
        const d = (e as Evenement<'comptes.utilisateur.cree'>).donnees;
        await this.depot.noterUtilisateur(c, d.utilisateurId, d.roles, d.langue);
        break;
      }
      case 'comptes.utilisateur.roles_modifies': {
        // Liste complète des rôles : elle remplace celle connue (un rôle retiré ne reçoit plus ses annonces).
        const d = (e as Evenement<'comptes.utilisateur.roles_modifies'>).donnees;
        await this.depot.remplacerRoles(c, d.utilisateurId, d.roles);
        break;
      }
      case 'comptes.utilisateur.supprime': {
        const d = (e as Evenement<'comptes.utilisateur.supprime'>).donnees;
        await this.depot.effacerUtilisateur(c, d.utilisateurId);
        break;
      }
      case 'restaurants.restaurant.soumis': {
        const d = (e as Evenement<'restaurants.restaurant.soumis'>).donnees;
        await this.depot.retenirProprietaire(c, d.restaurantId, d.proprietaireId, d.nom);
        await this.depot.noterUtilisateur(c, d.proprietaireId, ['restaurateur']);
        break;
      }
      case 'restaurants.restaurant.valide':
      case 'restaurants.restaurant.refuse':
      case 'restaurants.restaurant.suspendu': {
        // Nom ou propriétaire ont pu changer : relu par restaurants.restaurant.resume au prochain besoin.
        const d = (e as Evenement<'restaurants.restaurant.valide'>).donnees;
        await this.depot.oublierProprietaire(c, d.restaurantId);
        await this.depot.noterUtilisateur(c, d.proprietaireId, ['restaurateur']);
        break;
      }
      case 'livraisons.livreur.inscrit': {
        const d = (e as Evenement<'livraisons.livreur.inscrit'>).donnees;
        await this.depot.noterUtilisateur(c, d.livreurId, ['livreur']);
        break;
      }
      case 'reservations.reservation.creee': {
        const d = (e as Evenement<'reservations.reservation.creee'>).donnees;
        await this.depot.retenirReservation(c, {
          id: d.reservationId,
          restaurantId: d.restaurantId,
          clientId: d.clientId,
          date: d.date,
          heure: d.heure,
          personnes: d.personnes,
        });
        break;
      }
      case 'reservations.reservation.statut_change': {
        const d = (e as Evenement<'reservations.reservation.statut_change'>).donnees;
        if (d.nouveau === 'confirmee') {
          const r = await this.depot.reservation(d.reservationId);
          if (!r) {
            this.logger.warn(`Réservation ${d.reservationId} inconnue : pas de rappel`);
            break;
          }
          const creneau = debutCreneau(r.date, r.heure);
          await this.depot.programmerRappel(c, d.reservationId, creneau, heureRappel(creneau));
        } else if (FIN_RESERVATION.includes(d.nouveau)) {
          await this.depot.annulerRappel(c, d.reservationId);
        }
        break;
      }
    }
  }
}
