import {
  Inject,
  Injectable,
  Logger,
  OnApplicationBootstrap,
  OnApplicationShutdown,
} from '@nestjs/common';
import { marquerTraite, type Acces, type DocEvenementTraite } from '@resto/base-mongo';
import { TRANSITIONS_COMMANDE, type Evenement, type StatutCommande } from '@resto/contracts';
import { Base } from '../db/base.js';
import type {
  DocAvis,
  DocCommentaire,
  DocJaime,
  DocNoteLivreur,
  DocSignalement,
  DocVente,
  DocVenteReservation,
} from '../db/collections.js';
import { SOURCES, type SourcesExternes } from '../sources/sources.js';

/** Événements qui alimentent la vue de lecture des ventes. */
export const SUJETS_COMMANDES = [
  'commandes.commande.creee',
  'commandes.commande.statut_change',
  'commandes.commande.paiement_change',
] as const;
export const SUJETS_RESERVATIONS = [
  'reservations.reservation.creee',
  'reservations.reservation.statut_change',
] as const;

export const SUJETS_COMPTES = ['comptes.utilisateur.supprime'] as const;

export type EvenementVentes = Evenement<
  | (typeof SUJETS_COMMANDES)[number]
  | (typeof SUJETS_RESERVATIONS)[number]
  | (typeof SUJETS_COMPTES)[number]
>;

const ventes = (a: Acces) => a.col<DocVente>('ventes_commandes');
const ventesReservations = (a: Acces) => a.col<DocVenteReservation>('ventes_reservations');

type LigneLue = { platId: string; nom: string; prixUnitaire: number; quantite: number };
const versLignes = (lignes: readonly LigneLue[]): DocVente['lignes'] =>
  lignes.map((l) => ({
    plat_id: l.platId,
    nom: l.nom,
    prix_unitaire: l.prixUnitaire,
    quantite: l.quantite,
  }));

const RESERVATION_FINIE = ['refusee', 'annulee', 'honoree', 'absent'];

/** Au-delà, une commande sans lignes (introuvable chez Commandes) n'est plus relue. */
const ESSAIS_LIGNES_MAX = 20;

const estTerminal = (s: string) =>
  (TRANSITIONS_COMMANDE[s as StatutCommande] ?? ['?']).length === 0;

/**
 * Vue de lecture des ventes, construite uniquement à partir des événements (jamais la base Commandes).
 *
 * - Un `id` d'enveloppe déjà traité est ignoré (règle 6) : rejouer le flux ne compte rien deux fois.
 * - Les événements peuvent arriver dans le désordre (renvoi après un échec) : un `statut_change` reçu
 *   avant `creee` crée la ligne sans montants, que `creee` complète ; un statut terminal n'est jamais
 *   remplacé par un statut plus ancien.
 * - Les lignes de commande viennent de `creee` (sprint 2). Pour un événement plus ancien qui ne les a pas,
 *   elles sont relues une fois par `commandes.commande.lire`, hors du traitement de l'événement, et
 *   retentées tant qu'elles manquent.
 */
@Injectable()
export class ProjectionVentes implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Ventes');
  private minuterie?: NodeJS.Timeout;
  private chargementEnCours = false;

  constructor(
    private readonly base: Base,
    @Inject(SOURCES) private readonly sources: SourcesExternes,
  ) {}

  onApplicationBootstrap() {
    const intervalle = Number(process.env.LIGNES_INTERVALLE_MS ?? 30_000);
    if (intervalle > 0) {
      this.minuterie = setInterval(
        () => void this.chargerLignes().catch(() => undefined),
        intervalle,
      );
      this.minuterie.unref();
    }
  }

  onApplicationShutdown() {
    clearInterval(this.minuterie);
  }

  /** Applique un événement ; renvoie ce qui a été fait, pour les journaux et les tests. */
  async appliquer(e: EvenementVentes): Promise<'applique' | 'doublon'> {
    const resultat = await this.base.transaction(async (c) => {
      if (!(await marquerTraite(c, e.id, e.sujet))) return 'doublon' as const;
      await this.appliquerDans(c, e);
      return 'applique' as const;
    });
    if (
      resultat === 'applique' &&
      e.sujet === 'commandes.commande.creee' &&
      !(e as Evenement<'commandes.commande.creee'>).donnees.lignes
    ) {
      // Sans attendre : un Commandes lent ne doit pas retenir le consommateur.
      void this.chargerLignes([
        (e as Evenement<'commandes.commande.creee'>).donnees.commandeId,
      ]).catch(() => undefined);
    }
    return resultat;
  }

  private async appliquerDans(c: Acces, e: EvenementVentes): Promise<void> {
    const le = new Date(e.produitLe);
    switch (e.sujet) {
      // Compte supprimé : la note reste dans la moyenne du restaurant, sans nom ni commentaire.
      case 'comptes.utilisateur.supprime': {
        const d = (e as Evenement<'comptes.utilisateur.supprime'>).donnees;
        await c
          .col<DocAvis>('avis')
          .modifierTous(
            { client_id: d.utilisateurId },
            { $set: { client_nom: null, commentaire: null, modifie_le: new Date() } },
          );
        // Ses commentaires disparaissent (avec leurs réponses), ses « J'aime » et ses notes reçues aussi.
        await c
          .col<DocCommentaire>('commentaires')
          .modifierTous(
            { auteur_id: d.utilisateurId },
            { $set: { auteur_nom: null, texte: '', statut: 'supprime' } },
          );
        await c.col<DocJaime>('jaimes').effacerTous({ utilisateur_id: d.utilisateurId });
        await c.col<DocNoteLivreur>('notes_livreurs').effacerTous({ livreur_id: d.utilisateurId });
        await c
          .col<DocNoteLivreur>('notes_livreurs')
          .modifierTous({ auteur_id: d.utilisateurId }, { $set: { commentaire: null } });
        await c.col<DocSignalement>('signalements').effacerTous({ auteur_id: d.utilisateurId });
        return;
      }
      case 'commandes.commande.creee': {
        const d = (e as Evenement<'commandes.commande.creee'>).donnees;
        const connue = await ventes(c).verrouiller({ _id: d.commandeId });
        const champs = {
          mode_paiement: d.modePaiement,
          statut_paiement:
            connue?.statut_paiement ??
            (d.modePaiement === 'especes' ? 'a_encaisser' : 'en_attente'),
          sous_total: d.sousTotal,
          frais_livraison: d.fraisLivraison,
          total: d.total,
          commission: d.commission,
          reduction: d.reduction?.montant ?? 0,
          reduction_restaurant_id: d.reduction?.aChargeRestaurantId ?? null,
          cree_le: connue && connue.cree_le < le ? connue.cree_le : le,
          // Depuis le sprint 2, les lignes figées sont dans l'événement : pas besoin de relire la commande.
          ...(d.lignes ? { lignes: versLignes(d.lignes), lignes_chargees: true } : {}),
        };
        if (connue) await ventes(c).modifier({ _id: d.commandeId }, { $set: champs });
        else {
          await ventes(c).inserer({
            _id: d.commandeId,
            restaurant_id: d.restaurantId,
            client_id: d.clientId,
            mode: d.mode,
            statut: 'recue',
            annulee_par_client: false,
            lignes: [],
            lignes_chargees: false,
            essais_lignes: 0,
            ...champs,
          });
        }
        return;
      }
      case 'commandes.commande.statut_change': {
        const d = (e as Evenement<'commandes.commande.statut_change'>).donnees;
        const parClient = d.nouveau === 'annulee' && d.parUtilisateurId === d.clientId;
        const connue = await ventes(c).verrouiller({ _id: d.commandeId });
        if (!connue) {
          await ventes(c).inserer({
            _id: d.commandeId,
            restaurant_id: d.restaurantId,
            client_id: d.clientId,
            mode: d.mode,
            mode_paiement: null,
            statut: d.nouveau,
            statut_paiement: null,
            sous_total: null,
            frais_livraison: null,
            total: null,
            commission: null,
            reduction: 0,
            reduction_restaurant_id: null,
            annulee_par_client: parClient,
            lignes: [],
            lignes_chargees: false,
            essais_lignes: 0,
            cree_le: le,
          });
        } else if (!estTerminal(connue.statut)) {
          await ventes(c).modifier(
            { _id: d.commandeId },
            { $set: { statut: d.nouveau, annulee_par_client: parClient } },
          );
        }
        return;
      }
      case 'commandes.commande.paiement_change': {
        const d = (e as Evenement<'commandes.commande.paiement_change'>).donnees;
        // Un paiement réussi n'est écrasé que par son remboursement (même règle que Commandes).
        const definitifs = d.nouveau === 'rembourse' ? ['rembourse'] : ['rembourse', 'reussi'];
        await ventes(c).modifier(
          { _id: d.commandeId, statut_paiement: { $nin: definitifs } },
          { $set: { statut_paiement: d.nouveau } },
        );
        return;
      }
      case 'reservations.reservation.creee': {
        const d = (e as Evenement<'reservations.reservation.creee'>).donnees;
        await ventesReservations(c).modifier(
          { _id: d.reservationId },
          {
            $set: {
              date: d.date,
              personnes: d.personnes,
              prix: d.prix ?? 0,
              commission: d.commission ?? 0,
            },
            $setOnInsert: {
              restaurant_id: d.restaurantId,
              client_id: d.clientId,
              statut: 'demandee',
              annulee_par_client: false,
            },
          },
          { upsert: true },
        );
        return;
      }
      case 'reservations.reservation.statut_change': {
        const d = (e as Evenement<'reservations.reservation.statut_change'>).donnees;
        const champs = {
          statut: d.nouveau,
          annulee_par_client: d.nouveau === 'annulee' && !d.rembourse,
        };
        const connue = await ventesReservations(c).verrouiller({ _id: d.reservationId });
        if (!connue) {
          await ventesReservations(c).inserer({
            _id: d.reservationId,
            restaurant_id: d.restaurantId,
            client_id: d.clientId,
            date: null,
            personnes: null,
            prix: 0,
            commission: 0,
            ...champs,
          });
        } else if (!RESERVATION_FINIE.includes(connue.statut)) {
          await ventesReservations(c).modifier({ _id: d.reservationId }, { $set: champs });
        }
        return;
      }
    }
  }

  /**
   * Relit par `commandes.commande.lire` les lignes des commandes qui n'en ont pas encore.
   * Renvoie le nombre de commandes complétées. Commandes injoignable : on réessaiera plus tard.
   */
  async chargerLignes(ids?: string[], lot = 50): Promise<number> {
    if (!ids && this.chargementEnCours) return 0;
    if (!ids) this.chargementEnCours = true;
    try {
      const aCharger = await ventes(this.base.acces).trouver(
        ids
          ? { _id: { $in: ids }, lignes_chargees: false }
          : { lignes_chargees: false, essais_lignes: { $lt: ESSAIS_LIGNES_MAX } },
        { projection: { _id: 1 }, ...(ids ? {} : { sort: { cree_le: 1 }, limit: lot }) },
      );
      let completees = 0;
      for (const { _id } of aCharger) {
        let commande;
        try {
          commande = await this.sources.lireCommande(_id);
        } catch (e) {
          this.logger.warn(`Lignes de ${_id} non relues : ${(e as Error).message}`);
          break; // Commandes injoignable : inutile d'insister sur les suivantes
        }
        if (!commande) {
          await ventes(this.base.acces).modifier({ _id }, { $inc: { essais_lignes: 1 } });
          continue;
        }
        // Montants manquants si `creee` n'est pas encore arrivé : on les prend dans la commande.
        const completer = (champ: string, valeur: unknown) => ({
          [champ]: { $ifNull: [`$${champ}`, { $literal: valeur }] },
        });
        // Une seule écriture, sans effet si `creee` a apporté les lignes entre-temps.
        completees += await ventes(this.base.acces).modifier({ _id, lignes_chargees: false }, [
          {
            $set: {
              lignes: { $literal: versLignes(commande.lignes ?? []) },
              lignes_chargees: true,
              ...completer('mode_paiement', commande.modePaiement),
              ...completer('sous_total', commande.sousTotal),
              ...completer('frais_livraison', commande.fraisLivraison),
              ...completer('total', commande.total),
            },
          },
        ]);
      }
      return completees;
    } finally {
      if (!ids) this.chargementEnCours = false;
    }
  }

  /** Vide la vue de lecture, avant de rejouer les flux depuis le début. */
  async vider(): Promise<void> {
    // Sans transaction : la vue peut être longue. Interrompu, il suffit de relancer la reconstruction.
    await ventes(this.base.acces).effacerTous({});
    await ventesReservations(this.base.acces).effacerTous({});
    await this.base.acces
      .col<DocEvenementTraite>('evenements_traites')
      .effacerTous({ sujet: { $in: [...SUJETS_COMMANDES, ...SUJETS_RESERVATIONS] } });
  }
}
