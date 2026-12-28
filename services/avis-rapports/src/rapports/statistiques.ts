import { Injectable } from '@nestjs/common';
import { FUSEAU_HORAIRE, type ModeCommande } from '@resto/contracts';
import { Base } from '../db/base.js';
import { arrondirMoyenne } from '../domaine/avis.js';
import type { Periode } from '../domaine/periode.js';
import { bornesPeriode, joursDeLaPeriode } from '../domaine/temps.js';

/** Réservations qui ne comptent pas (jamais tenues). */
export const RESERVATIONS_EXCLUES = ['refusee', 'annulee'] as const;
/** Réservation que le restaurant (ou l'absence de réponse) a fait échouer : le client est remboursé. */
const RESERVATION_REMBOURSEE = `(statut = 'refusee' OR (statut = 'annulee' AND NOT annulee_par_client))`;
export const NOMBRE_PLATS_CLASSEMENT = 10;
/**
 * Commande payée puis refusée ou annulée (remboursée, ou en cours de remboursement), ou remboursée par
 * l'admin après une réclamation du client.
 */
const REMBOURSEE = `mode_paiement = 'mobile_money' AND (statut_paiement = 'rembourse'
                  OR (statut IN ('refusee', 'annulee') AND statut_paiement = 'reussi'))`;
/**
 * Vente : commande terminée et non remboursée. Une livraison `non_remise` n'en est une que si le
 * restaurant a été payé.
 */
const vente = (t = '') => `(${t}statut_paiement IS DISTINCT FROM 'rembourse' AND
                  (${t}statut IN ('livree', 'servie')
                   OR (${t}statut = 'non_remise' AND ${t}statut_paiement = 'reussi')))`;
const MODES: readonly ModeCommande[] = ['sur_place', 'emporter', 'livraison'];

/** Objet `Statistiques` de l'OpenAPI (plus les champs admin). */
export interface Statistiques {
  du: string;
  au: string;
  commandes: number;
  commandesParStatut: Record<string, number>;
  chiffreAffaires: number;
  panierMoyen: number;
  parMode: Record<ModeCommande, { nombre: number; montant: number }>;
  parJour: { date: string; commandes: number; chiffreAffaires: number }[];
  platsLesPlusVendus: { platId: string; nom: string; quantite: number; chiffreAffaires: number }[];
  reservations: number;
  /** Prix des réservations payées et non remboursées, annulations par le client comprises. */
  reservationsMontant: number;
  /** Part de la plateforme sur les réservations payées, remboursées comprises. */
  reservationsCommissions: number;
  /** Réservations refusées ou annulées par le restaurant, rendues en entier. */
  reservationsRemboursements: number;
  /** `reservationsMontant` moins `reservationsCommissions` ; peut être négatif. */
  reservationsNet: number;
  noteMoyenne?: number;
  /** Commissions de la plateforme : commandes terminées, et commandes payées puis refusées ou annulées par le restaurant. */
  commissions: number;
  /** Part de `commissions` prise sur les commandes remboursées, à la charge du restaurant. */
  commissionsRemboursements: number;
  /** Sommes rendues ou à rendre aux clients (total payé, livraison comprise). */
  remboursements: number;
  /** Chiffre d'affaires moins commissions. */
  net: number;
  restaurantsActifs?: number;
}

/**
 * Statistiques calculées sur la vue de lecture des ventes et sur les avis du service.
 *
 * - Une commande appartient à la journée locale (heure de Dschang) de sa création.
 * - `commandes`, `commandesParStatut`, `parMode.nombre`, `parJour.commandes` : toutes les commandes créées.
 * - Chiffre d'affaires (`chiffreAffaires`, `parMode.montant`, `parJour`, plats) : commandes terminées
 *   (`livree`, `servie`, et `non_remise` si elle est payée) et non remboursées, sur le sous-total des plats, hors frais de livraison, comme la commission.
 * - `panierMoyen` : chiffre d'affaires / commandes terminées, arrondi à l'inférieur.
 * - `reservations` : réservations dont la date tombe dans la période, hors refusées et annulées.
 * - `reservationsMontant`, `…Commissions`, `…Remboursements`, `…Net` : mêmes dates. Annulée par le client,
 *   une réservation reste acquise. Refusée ou annulée par le restaurant, elle est rendue en entier et la
 *   part de la plateforme reste à la charge du restaurant. À part des `commissions` et du `net` des commandes.
 * - `noteMoyenne` : avis publiés pendant la période (absent s'il n'y en a aucun).
 * - `commissions` : la plateforme garde sa commission sur les commandes terminées et sur celles payées par
 *   Mobile Money puis refusées ou annulées par le restaurant. Le client est alors remboursé en entier et
 *   le restaurant supporte cette commission (`commissionsRemboursements`, déduite de son `net`). Annulée
 *   par le client avant acceptation, une commande est remboursée sans commission.
 * - Admin : `restaurantsActifs` = restaurants ayant reçu au moins une commande.
 */
@Injectable()
export class CalculStatistiques {
  constructor(private readonly base: Base) {}

  async calculer(periode: Periode, restaurantId: string | null): Promise<Statistiques> {
    const { debut, fin } = bornesPeriode(periode.du, periode.au);
    const filtre = `cree_le >= $1 AND cree_le < $2 AND ($3::uuid IS NULL OR restaurant_id = $3::uuid)`;
    const q = this.base.pool;

    const [parStatutMode, parJour, plats, reservations, note] = await Promise.all([
      q.query<{
        statut: string;
        mode: ModeCommande;
        n: string;
        montant: string;
        commission: string;
        ventes: string;
        commission_remboursee: string;
        rembourse: string;
      }>(
        `SELECT statut, mode, count(*) AS n,
                count(*) FILTER (WHERE ${vente()}) AS ventes,
                COALESCE(sum(sous_total) FILTER (WHERE ${vente()}), 0) AS montant,
                COALESCE(sum(commission) FILTER (WHERE ${vente()}), 0) AS commission,
                COALESCE(sum(commission) FILTER (WHERE ${REMBOURSEE} AND NOT annulee_par_client), 0) AS commission_remboursee,
                COALESCE(sum(total) FILTER (WHERE ${REMBOURSEE}), 0) AS rembourse
         FROM ventes_commandes WHERE ${filtre}
         GROUP BY statut, mode`,
        [debut, fin, restaurantId],
      ),
      q.query<{ jour: string; n: string; montant: string }>(
        `SELECT to_char((cree_le AT TIME ZONE $4::text), 'YYYY-MM-DD') AS jour, count(*) AS n,
                COALESCE(sum(sous_total) FILTER (WHERE ${vente()}), 0) AS montant
         FROM ventes_commandes WHERE ${filtre}
         GROUP BY 1`,
        [debut, fin, restaurantId, FUSEAU_HORAIRE],
      ),
      q.query<{ plat_id: string; nom: string; quantite: string; montant: string }>(
        `SELECT l.plat_id,
                (array_agg(l.nom ORDER BY c.cree_le DESC))[1] AS nom,
                sum(l.quantite) AS quantite,
                sum(l.quantite * l.prix_unitaire) AS montant
         FROM ventes_lignes l JOIN ventes_commandes c USING (commande_id)
         WHERE c.cree_le >= $1 AND c.cree_le < $2
           AND ($3::uuid IS NULL OR c.restaurant_id = $3::uuid)
           AND ${vente('c.')}
         GROUP BY l.plat_id
         ORDER BY quantite DESC, montant DESC, nom
         LIMIT ${NOMBRE_PLATS_CLASSEMENT}`,
        [debut, fin, restaurantId],
      ),
      q.query<{ n: string; montant: string; commissions: string; rembourse: string }>(
        `SELECT count(*) FILTER (WHERE statut <> ALL($4)) AS n,
                COALESCE(sum(prix) FILTER (WHERE NOT ${RESERVATION_REMBOURSEE}), 0) AS montant,
                COALESCE(sum(commission), 0) AS commissions,
                COALESCE(sum(prix) FILTER (WHERE ${RESERVATION_REMBOURSEE}), 0) AS rembourse
         FROM ventes_reservations
         WHERE date BETWEEN $1::date AND $2::date
           AND ($3::uuid IS NULL OR restaurant_id = $3::uuid)`,
        [periode.du, periode.au, restaurantId, [...RESERVATIONS_EXCLUES]],
      ),
      q.query<{ moyenne: string | null }>(
        `SELECT avg(note) AS moyenne FROM avis
         WHERE statut = 'publie' AND cree_le >= $1 AND cree_le < $2
           AND ($3::uuid IS NULL OR restaurant_id = $3::uuid)`,
        [debut, fin, restaurantId],
      ),
    ]);

    let commandes = 0;
    let terminees = 0;
    let chiffreAffaires = 0;
    let commissions = 0;
    let commissionsRemboursements = 0;
    let remboursements = 0;
    const commandesParStatut: Record<string, number> = {};
    const parMode = Object.fromEntries(
      MODES.map((m) => [m, { nombre: 0, montant: 0 }]),
    ) as Statistiques['parMode'];
    for (const r of parStatutMode.rows) {
      const n = Number(r.n);
      const montant = Number(r.montant);
      commandes += n;
      commandesParStatut[r.statut] = (commandesParStatut[r.statut] ?? 0) + n;
      terminees += Number(r.ventes);
      chiffreAffaires += montant;
      commissions += Number(r.commission) + Number(r.commission_remboursee);
      commissionsRemboursements += Number(r.commission_remboursee);
      remboursements += Number(r.rembourse);
      const mode = parMode[r.mode];
      if (mode) {
        mode.nombre += n;
        mode.montant += montant;
      }
    }

    const jours = new Map(parJour.rows.map((r) => [r.jour, r]));
    const resa = reservations.rows[0]!;
    const reservationsMontant = Number(resa.montant);
    const reservationsCommissions = Number(resa.commissions);
    const stats: Statistiques = {
      du: periode.du,
      au: periode.au,
      commandes,
      commandesParStatut,
      chiffreAffaires,
      panierMoyen: terminees ? Math.floor(chiffreAffaires / terminees) : 0,
      parMode,
      parJour: joursDeLaPeriode(periode.du, periode.au).map((date) => ({
        date,
        commandes: Number(jours.get(date)?.n ?? 0),
        chiffreAffaires: Number(jours.get(date)?.montant ?? 0),
      })),
      platsLesPlusVendus: plats.rows.map((p) => ({
        platId: p.plat_id,
        nom: p.nom,
        quantite: Number(p.quantite),
        chiffreAffaires: Number(p.montant),
      })),
      reservations: Number(resa.n),
      reservationsMontant,
      reservationsCommissions,
      reservationsRemboursements: Number(resa.rembourse),
      reservationsNet: reservationsMontant - reservationsCommissions,
      commissions,
      commissionsRemboursements,
      remboursements,
      net: chiffreAffaires - commissions,
    };
    if (note.rows[0]!.moyenne !== null) stats.noteMoyenne = arrondirMoyenne(note.rows[0]!.moyenne);

    if (restaurantId === null) {
      const actifs = await q.query<{ n: string }>(
        'SELECT count(DISTINCT restaurant_id) AS n FROM ventes_commandes WHERE cree_le >= $1 AND cree_le < $2',
        [debut, fin],
      );
      stats.restaurantsActifs = Number(actifs.rows[0]!.n);
    }
    return stats;
  }
}
