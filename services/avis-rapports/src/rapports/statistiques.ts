import { Injectable } from '@nestjs/common';
import { FUSEAU_HORAIRE, type ModeCommande } from '@resto/contracts';
import { Base } from '../db/base.js';
import type { DocAvis, DocVente, DocVenteReservation } from '../db/collections.js';
import { arrondirMoyenne } from '../domaine/avis.js';
import type { Periode } from '../domaine/periode.js';
import { bornesPeriode, joursDeLaPeriode } from '../domaine/temps.js';

/** Réservations qui ne comptent pas (jamais tenues). */
export const RESERVATIONS_EXCLUES = ['refusee', 'annulee'] as const;
export const NOMBRE_PLATS_CLASSEMENT = 10;

// Expressions d'agrégation MongoDB. Un champ `null` (événement pas encore reçu) ne vaut aucune des valeurs
// comparées, et n'ajoute rien à une somme.
const et = (...e: object[]) => ({ $and: e });
const ou = (...e: object[]) => ({ $or: e });
const vaut = (champ: string, ...valeurs: string[]) => ({ $in: [`$${champ}`, valeurs] });
const non = (e: object | string) => ({ $not: [e] });
const sommeSi = (condition: object, valeur: string | number) => ({
  $sum: { $cond: [condition, valeur, 0] },
});

/** Réservation que le restaurant (ou l'absence de réponse) a fait échouer : le client est remboursé. */
const RESERVATION_REMBOURSEE = ou(
  vaut('statut', 'refusee'),
  et(vaut('statut', 'annulee'), non('$annulee_par_client')),
);
/**
 * Commande payée puis refusée ou annulée (remboursée, ou en cours de remboursement), ou remboursée par
 * l'admin après une réclamation du client.
 */
const REMBOURSEE = et(
  vaut('mode_paiement', 'mobile_money'),
  ou(
    vaut('statut_paiement', 'rembourse'),
    et(vaut('statut', 'refusee', 'annulee'), vaut('statut_paiement', 'reussi')),
  ),
);
/**
 * Vente : commande terminée et non remboursée. Une livraison `non_remise` n'en est une que si le
 * restaurant a été payé.
 */
const VENTE = et(
  non(vaut('statut_paiement', 'rembourse')),
  ou(
    vaut('statut', 'livree', 'servie'),
    et(vaut('statut', 'non_remise'), vaut('statut_paiement', 'reussi')),
  ),
);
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
  /** Bons de retard utilisés, à la charge du restaurant (admin : de tous les restaurants). */
  bonsRestaurants: number;
  /** Admin : bons de retard utilisés, payés par la plateforme. */
  bonsPlateforme?: number;
  /** Chiffre d'affaires moins commissions et `bonsRestaurants`. */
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
 * - `bonsRestaurants` : bons offerts après un grand retard du restaurant, comptés quand un client s'en sert
 *   dans une commande vendue, même chez un autre restaurant ; déduits de son `net`.
 * - Admin : `restaurantsActifs` = restaurants ayant reçu au moins une commande.
 */
@Injectable()
export class CalculStatistiques {
  constructor(private readonly base: Base) {}

  async calculer(periode: Periode, restaurantId: string | null): Promise<Statistiques> {
    const { debut, fin } = bornesPeriode(periode.du, periode.au);
    const duRestaurant = restaurantId === null ? {} : { restaurant_id: restaurantId };
    const creees = { cree_le: { $gte: debut, $lt: fin }, ...duRestaurant };
    const ventes = this.base.acces.col<DocVente>('ventes_commandes');
    const lesReservations = this.base.acces.col<DocVenteReservation>('ventes_reservations');
    const avis = this.base.acces.col<DocAvis>('avis');

    const [parStatutMode, parJour, plats, reservations, note, bons] = await Promise.all([
      ventes.agreger<{
        _id: { statut: string; mode: ModeCommande };
        n: number;
        ventes: number;
        montant: number;
        commission: number;
        commission_remboursee: number;
        rembourse: number;
      }>([
        { $match: creees },
        {
          $group: {
            _id: { statut: '$statut', mode: '$mode' },
            n: { $sum: 1 },
            ventes: sommeSi(VENTE, 1),
            montant: sommeSi(VENTE, '$sous_total'),
            commission: sommeSi(VENTE, '$commission'),
            commission_remboursee: sommeSi(
              et(REMBOURSEE, non('$annulee_par_client')),
              '$commission',
            ),
            rembourse: sommeSi(REMBOURSEE, '$total'),
          },
        },
      ]),
      ventes.agreger<{ _id: string; n: number; montant: number }>([
        { $match: creees },
        {
          $group: {
            _id: {
              $dateToString: { date: '$cree_le', format: '%Y-%m-%d', timezone: FUSEAU_HORAIRE },
            },
            n: { $sum: 1 },
            montant: sommeSi(VENTE, '$sous_total'),
          },
        },
      ]),
      ventes.agreger<{ _id: string; nom: string; quantite: number; montant: number }>([
        { $match: { ...creees, $expr: VENTE } },
        // Le nom affiché est celui de la vente la plus récente.
        { $sort: { cree_le: -1 } },
        { $unwind: '$lignes' },
        {
          $group: {
            _id: '$lignes.plat_id',
            nom: { $first: '$lignes.nom' },
            quantite: { $sum: '$lignes.quantite' },
            montant: { $sum: { $multiply: ['$lignes.quantite', '$lignes.prix_unitaire'] } },
          },
        },
        { $sort: { quantite: -1, montant: -1, nom: 1 } },
        { $limit: NOMBRE_PLATS_CLASSEMENT },
      ]),
      lesReservations.agreger<{
        n: number;
        montant: number;
        commissions: number;
        rembourse: number;
      }>([
        { $match: { date: { $gte: periode.du, $lte: periode.au }, ...duRestaurant } },
        {
          $group: {
            _id: null,
            n: sommeSi(non(vaut('statut', ...RESERVATIONS_EXCLUES)), 1),
            montant: sommeSi(non(RESERVATION_REMBOURSEE), '$prix'),
            commissions: { $sum: '$commission' },
            rembourse: sommeSi(RESERVATION_REMBOURSEE, '$prix'),
          },
        },
      ]),
      avis.agreger<{ moyenne: number | null }>([
        { $match: { statut: 'publie', ...creees } },
        { $group: { _id: null, moyenne: { $avg: '$note' } } },
      ]),
      ventes.agreger<{ restaurants: number; plateforme: number }>([
        {
          $match: {
            cree_le: creees.cree_le,
            reduction: { $gt: 0 },
            ...(restaurantId === null ? {} : { reduction_restaurant_id: restaurantId }),
            $expr: VENTE,
          },
        },
        {
          $group: {
            _id: null,
            restaurants: sommeSi({ $ne: ['$reduction_restaurant_id', null] }, '$reduction'),
            plateforme: sommeSi({ $eq: ['$reduction_restaurant_id', null] }, '$reduction'),
          },
        },
      ]),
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
    for (const r of parStatutMode) {
      const { n, montant } = r;
      const { statut } = r._id;
      commandes += n;
      commandesParStatut[statut] = (commandesParStatut[statut] ?? 0) + n;
      terminees += r.ventes;
      chiffreAffaires += montant;
      commissions += r.commission + r.commission_remboursee;
      commissionsRemboursements += r.commission_remboursee;
      remboursements += r.rembourse;
      const mode = parMode[r._id.mode];
      if (mode) {
        mode.nombre += n;
        mode.montant += montant;
      }
    }

    const jours = new Map(parJour.map((r) => [r._id, r]));
    const resa = reservations[0] ?? { n: 0, montant: 0, commissions: 0, rembourse: 0 };
    const reservationsMontant = resa.montant;
    const reservationsCommissions = resa.commissions;
    const bonsRestaurants = bons[0]?.restaurants ?? 0;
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
        commandes: jours.get(date)?.n ?? 0,
        chiffreAffaires: jours.get(date)?.montant ?? 0,
      })),
      platsLesPlusVendus: plats.map((p) => ({
        platId: p._id,
        nom: p.nom,
        quantite: p.quantite,
        chiffreAffaires: p.montant,
      })),
      reservations: resa.n,
      reservationsMontant,
      reservationsCommissions,
      reservationsRemboursements: resa.rembourse,
      reservationsNet: reservationsMontant - reservationsCommissions,
      commissions,
      commissionsRemboursements,
      remboursements,
      bonsRestaurants,
      ...(restaurantId === null ? { bonsPlateforme: bons[0]?.plateforme ?? 0 } : {}),
      net: chiffreAffaires - commissions - bonsRestaurants,
    };
    const moyenne = note[0]?.moyenne;
    if (typeof moyenne === 'number') stats.noteMoyenne = arrondirMoyenne(moyenne);

    if (restaurantId === null) {
      const [actifs] = await ventes.agreger<{ n: number }>([
        { $match: creees },
        { $group: { _id: '$restaurant_id' } },
        { $count: 'n' },
      ]);
      stats.restaurantsActifs = actifs?.n ?? 0;
    }
    return stats;
  }
}
