import {
  Inject,
  Injectable,
  Logger,
  OnApplicationBootstrap,
  OnApplicationShutdown,
} from '@nestjs/common';
import { TRANSITIONS_COMMANDE, type Evenement, type StatutCommande } from '@resto/contracts';
import type pg from 'pg';
import { Base } from '../db/base.js';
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
      const { rowCount } = await c.query(
        'INSERT INTO evenements_traites (id, sujet) VALUES ($1, $2) ON CONFLICT DO NOTHING',
        [e.id, e.sujet],
      );
      if (rowCount !== 1) return 'doublon' as const;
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

  private async appliquerDans(c: pg.PoolClient, e: EvenementVentes): Promise<void> {
    const le = e.produitLe;
    switch (e.sujet) {
      // Compte supprimé : la note reste dans la moyenne du restaurant, sans nom ni commentaire.
      case 'comptes.utilisateur.supprime': {
        const d = (e as Evenement<'comptes.utilisateur.supprime'>).donnees;
        await c.query(
          'UPDATE avis SET client_nom = NULL, commentaire = NULL, modifie_le = now() WHERE client_id = $1',
          [d.utilisateurId],
        );
        break;
      }
      case 'commandes.commande.creee': {
        const d = (e as Evenement<'commandes.commande.creee'>).donnees;
        await c.query(
          `INSERT INTO ventes_commandes (commande_id, restaurant_id, client_id, mode, mode_paiement, statut,
             statut_paiement, sous_total, frais_livraison, total, commission, cree_le)
           VALUES ($1, $2, $3, $4, $5, 'recue',
             CASE WHEN $5 = 'especes' THEN 'a_encaisser' ELSE 'en_attente' END, $6, $7, $8, $9, $10)
           ON CONFLICT (commande_id) DO UPDATE SET
             mode_paiement = EXCLUDED.mode_paiement,
             statut_paiement = COALESCE(ventes_commandes.statut_paiement, EXCLUDED.statut_paiement),
             sous_total = EXCLUDED.sous_total, frais_livraison = EXCLUDED.frais_livraison,
             total = EXCLUDED.total, commission = EXCLUDED.commission,
             cree_le = LEAST(ventes_commandes.cree_le, EXCLUDED.cree_le)`,
          [
            d.commandeId,
            d.restaurantId,
            d.clientId,
            d.mode,
            d.modePaiement,
            d.sousTotal,
            d.fraisLivraison,
            d.total,
            d.commission,
            le,
          ],
        );
        // Depuis le sprint 2, les lignes figées sont dans l'événement : pas besoin de relire la commande.
        if (d.lignes) {
          await c.query('DELETE FROM ventes_lignes WHERE commande_id = $1', [d.commandeId]);
          for (const [rang, l] of d.lignes.entries()) {
            await c.query(
              `INSERT INTO ventes_lignes (commande_id, rang, plat_id, nom, prix_unitaire, quantite)
               VALUES ($1, $2, $3, $4, $5, $6)`,
              [d.commandeId, rang, l.platId, l.nom, l.prixUnitaire, l.quantite],
            );
          }
          await c.query(
            'UPDATE ventes_commandes SET lignes_chargees = true WHERE commande_id = $1',
            [d.commandeId],
          );
        }
        return;
      }
      case 'commandes.commande.statut_change': {
        const d = (e as Evenement<'commandes.commande.statut_change'>).donnees;
        const { rows } = await c.query<{ statut: string }>(
          'SELECT statut FROM ventes_commandes WHERE commande_id = $1 FOR UPDATE',
          [d.commandeId],
        );
        const parClient = d.nouveau === 'annulee' && d.parUtilisateurId === d.clientId;
        if (!rows[0]) {
          await c.query(
            `INSERT INTO ventes_commandes (commande_id, restaurant_id, client_id, mode, statut, cree_le,
               annulee_par_client)
             VALUES ($1, $2, $3, $4, $5, $6, $7)`,
            [d.commandeId, d.restaurantId, d.clientId, d.mode, d.nouveau, le, parClient],
          );
        } else if (!estTerminal(rows[0].statut)) {
          await c.query(
            'UPDATE ventes_commandes SET statut = $2, annulee_par_client = $3 WHERE commande_id = $1',
            [d.commandeId, d.nouveau, parClient],
          );
        }
        return;
      }
      case 'commandes.commande.paiement_change': {
        const d = (e as Evenement<'commandes.commande.paiement_change'>).donnees;
        // Un paiement réussi n'est écrasé que par son remboursement (même règle que Commandes).
        await c.query(
          `UPDATE ventes_commandes SET statut_paiement = $2
           WHERE commande_id = $1 AND statut_paiement IS DISTINCT FROM 'rembourse'
             AND (statut_paiement IS DISTINCT FROM 'reussi' OR $2 = 'rembourse')`,
          [d.commandeId, d.nouveau],
        );
        return;
      }
      case 'reservations.reservation.creee': {
        const d = (e as Evenement<'reservations.reservation.creee'>).donnees;
        await c.query(
          `INSERT INTO ventes_reservations (reservation_id, restaurant_id, client_id, date, personnes, statut, prix, commission)
           VALUES ($1, $2, $3, $4, $5, 'demandee', $6, $7)
           ON CONFLICT (reservation_id) DO UPDATE SET date = EXCLUDED.date, personnes = EXCLUDED.personnes,
             prix = EXCLUDED.prix, commission = EXCLUDED.commission`,
          [
            d.reservationId,
            d.restaurantId,
            d.clientId,
            d.date,
            d.personnes,
            d.prix ?? 0,
            d.commission ?? 0,
          ],
        );
        return;
      }
      case 'reservations.reservation.statut_change': {
        const d = (e as Evenement<'reservations.reservation.statut_change'>).donnees;
        await c.query(
          `INSERT INTO ventes_reservations (reservation_id, restaurant_id, client_id, statut, annulee_par_client)
           VALUES ($1, $2, $3, $4, $5)
           ON CONFLICT (reservation_id) DO UPDATE SET statut = EXCLUDED.statut,
             annulee_par_client = EXCLUDED.annulee_par_client
           WHERE ventes_reservations.statut NOT IN ('refusee', 'annulee', 'honoree', 'absent')`,
          [
            d.reservationId,
            d.restaurantId,
            d.clientId,
            d.nouveau,
            d.nouveau === 'annulee' && !d.rembourse,
          ],
        );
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
      const { rows } = await this.base.pool.query<{ commande_id: string }>(
        ids
          ? 'SELECT commande_id FROM ventes_commandes WHERE commande_id = ANY($1) AND NOT lignes_chargees'
          : `SELECT commande_id FROM ventes_commandes
             WHERE NOT lignes_chargees AND essais_lignes < ${ESSAIS_LIGNES_MAX}
             ORDER BY cree_le LIMIT $1`,
        [ids ?? lot],
      );
      let completees = 0;
      for (const { commande_id } of rows) {
        let commande;
        try {
          commande = await this.sources.lireCommande(commande_id);
        } catch (e) {
          this.logger.warn(`Lignes de ${commande_id} non relues : ${(e as Error).message}`);
          break; // Commandes injoignable : inutile d'insister sur les suivantes
        }
        await this.base.transaction(async (c) => {
          if (!commande) {
            await c.query(
              'UPDATE ventes_commandes SET essais_lignes = essais_lignes + 1 WHERE commande_id = $1',
              [commande_id],
            );
            return;
          }
          const verrou = await c.query(
            'SELECT 1 FROM ventes_commandes WHERE commande_id = $1 AND NOT lignes_chargees FOR UPDATE',
            [commande_id],
          );
          if (!verrou.rowCount) return;
          for (const [rang, l] of (commande.lignes ?? []).entries()) {
            await c.query(
              `INSERT INTO ventes_lignes (commande_id, rang, plat_id, nom, prix_unitaire, quantite)
               VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT DO NOTHING`,
              [commande_id, rang, l.platId, l.nom, l.prixUnitaire, l.quantite],
            );
          }
          // Montants manquants si `creee` n'est pas encore arrivé : on les prend dans la commande.
          await c.query(
            `UPDATE ventes_commandes SET lignes_chargees = true,
               mode_paiement = COALESCE(mode_paiement, $2),
               sous_total = COALESCE(sous_total, $3),
               frais_livraison = COALESCE(frais_livraison, $4),
               total = COALESCE(total, $5)
             WHERE commande_id = $1`,
            [
              commande_id,
              commande.modePaiement,
              commande.sousTotal,
              commande.fraisLivraison,
              commande.total,
            ],
          );
          completees++;
        });
      }
      return completees;
    } finally {
      if (!ids) this.chargementEnCours = false;
    }
  }

  /** Vide la vue de lecture, avant de rejouer les flux depuis le début. */
  async vider(): Promise<void> {
    await this.base.transaction(async (c) => {
      await c.query('TRUNCATE ventes_lignes, ventes_commandes, ventes_reservations');
      await c.query('DELETE FROM evenements_traites WHERE sujet = ANY($1)', [
        [...SUJETS_COMMANDES, ...SUJETS_RESERVATIONS],
      ]);
    });
  }
}
