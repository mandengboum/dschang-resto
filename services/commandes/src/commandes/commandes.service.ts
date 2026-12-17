import { Inject, Injectable } from '@nestjs/common';
import type { ModeCommande, ModePaiement, StatutCommande } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import { figerCommande, type LigneSaisie } from '../domaine/prix.js';
import {
  refusTransition,
  statutPaiementInitial,
  STATUTS_AVEC_MOTIF,
  type Acteur,
} from '../domaine/statuts.js';
import { bornesJourLocal } from '../domaine/temps.js';
import { ajouterEvenement } from '../evenements/outbox.js';
import { ErreurMetier } from '../http/erreurs.js';
import { estAdmin, exigerRole, type Identite } from '../http/identite.js';
import { SOURCE_RESTAURANTS, type SourceRestaurants } from '../restaurants/source-restaurants.js';
import { DepotCommandes, versApi, type Commande, type Livraison } from './depot.js';

export interface DemandeCommande {
  restaurantId: string;
  mode: ModeCommande;
  modePaiement: ModePaiement;
  lignes: LigneSaisie[];
  livraison?: Livraison;
  table?: string;
}

@Injectable()
export class CommandesService {
  constructor(
    private readonly depot: DepotCommandes,
    @Inject(SOURCE_RESTAURANTS) private readonly restaurants: SourceRestaurants,
  ) {}

  /** Restaurateur propriétaire du restaurant, ou admin. */
  private async estGestionnaire(identite: Identite, restaurantId: string): Promise<boolean> {
    if (estAdmin(identite)) return true;
    if (!identite.roles.includes('restaurateur')) return false;
    return this.restaurants.estProprietaire(restaurantId, identite.utilisateurId);
  }

  async passer(
    identite: Identite,
    demande: DemandeCommande,
    correlationId?: string,
  ): Promise<Commande> {
    exigerRole(identite, 'client');
    const platIds = [...new Set(demande.lignes.map((l) => l.platId.toLowerCase()))];
    const carte = await this.restaurants.verifierCarte(demande.restaurantId, platIds);
    if (!carte) throw new ErreurMetier('RESTAURANT_INTROUVABLE');
    const montants = figerCommande(
      carte,
      demande.mode,
      demande.lignes,
      demande.livraison?.quartier,
    );

    const commande = await this.depot.base.transaction(async (c) => {
      const creee = await this.depot.inserer(
        c,
        {
          id: randomUUID(),
          restaurantId: demande.restaurantId,
          restaurantNom: carte.nom,
          clientId: identite.utilisateurId,
          mode: demande.mode,
          modePaiement: demande.modePaiement,
          statutPaiement: statutPaiementInitial(demande.modePaiement),
          ...montants,
          ...(demande.mode === 'livraison' && demande.livraison
            ? { livraison: demande.livraison }
            : {}),
          ...(demande.mode === 'sur_place' && demande.table ? { table: demande.table } : {}),
        },
        identite.utilisateurId,
      );
      await ajouterEvenement(
        c,
        'commandes.commande.creee',
        {
          commandeId: creee.id,
          restaurantId: creee.restaurantId,
          clientId: creee.clientId,
          mode: creee.mode,
          modePaiement: creee.modePaiement,
          sousTotal: creee.sousTotal,
          fraisLivraison: creee.fraisLivraison,
          total: creee.total,
          commission: creee.commission,
        },
        correlationId,
      );
      return creee;
    });
    return versApi(commande);
  }

  /** Commande visible par son client, le restaurateur du restaurant ou un admin ; sinon 404. */
  async lire(identite: Identite, commandeId: string): Promise<Commande> {
    const commande = await this.depot.lire(commandeId);
    if (
      !commande ||
      (commande.clientId !== identite.utilisateurId &&
        !(await this.estGestionnaire(identite, commande.restaurantId)))
    ) {
      throw new ErreurMetier('COMMANDE_INTROUVABLE');
    }
    return versApi(commande);
  }

  async listerMesCommandes(identite: Identite, page: number, taillePage: number) {
    const { elements, total } = await this.depot.listerParClient(
      identite.utilisateurId,
      page,
      taillePage,
    );
    return { elements: elements.map(versApi), page, taillePage, total };
  }

  async listerCommandesRestaurant(
    identite: Identite,
    restaurantId: string,
    filtres: { statuts?: StatutCommande[]; date?: string },
  ): Promise<Commande[]> {
    exigerRole(identite, 'restaurateur', 'admin');
    if (!(await this.estGestionnaire(identite, restaurantId))) {
      throw new ErreurMetier('NON_PROPRIETAIRE');
    }
    const commandes = await this.depot.listerParRestaurant(restaurantId, {
      ...(filtres.statuts ? { statuts: filtres.statuts } : {}),
      ...(filtres.date ? bornesJourLocal(filtres.date) : {}),
    });
    return commandes.map(versApi);
  }

  async changerStatut(
    identite: Identite,
    commandeId: string,
    vers: StatutCommande,
    motif: string | undefined,
    correlationId?: string,
  ): Promise<Commande> {
    if (STATUTS_AVEC_MOTIF.includes(vers) && !motif) throw new ErreurMetier('MOTIF_REQUIS');
    const actuelle = await this.depot.lire(commandeId);
    if (!actuelle) throw new ErreurMetier('COMMANDE_INTROUVABLE');

    // Droits, vérifiés hors transaction pour ne pas garder de verrou pendant la requête NATS.
    const estClient = actuelle.clientId === identite.utilisateurId;
    const gestionnairePossible = identite.roles.some((r) => r === 'restaurateur' || r === 'admin');
    let acteur: Acteur;
    if (estClient && (vers === 'annulee' || !gestionnairePossible)) {
      acteur = 'client';
    } else if (gestionnairePossible) {
      if (!(await this.estGestionnaire(identite, actuelle.restaurantId))) {
        if (!estClient) throw new ErreurMetier('NON_PROPRIETAIRE');
        acteur = 'client';
      } else {
        acteur = 'gestionnaire';
      }
    } else {
      // Ni le client de la commande, ni un gestionnaire : on ne révèle pas son existence.
      throw new ErreurMetier('COMMANDE_INTROUVABLE');
    }

    const maj = await this.depot.base.transaction(async (c) => {
      const cmd = (await this.depot.lire(commandeId, c, true))!;
      const refus = refusTransition(acteur, cmd, vers);
      if (refus === 'ROLE_REQUIS') throw new ErreurMetier(refus, { roles: ['restaurateur'] });
      if (refus) throw new ErreurMetier(refus, { de: cmd.statut, vers });
      await this.depot.changerStatut(c, cmd.id, vers);
      await this.depot.historiser(c, cmd.id, cmd.statut, vers, identite.utilisateurId, motif);
      await ajouterEvenement(
        c,
        'commandes.commande.statut_change',
        {
          commandeId: cmd.id,
          restaurantId: cmd.restaurantId,
          clientId: cmd.clientId,
          mode: cmd.mode,
          ancien: cmd.statut,
          nouveau: vers,
          parUtilisateurId: identite.utilisateurId,
          ...(motif ? { motif } : {}),
        },
        correlationId,
      );
      return (await this.depot.lire(cmd.id, c))!;
    });
    return versApi(maj);
  }
}
