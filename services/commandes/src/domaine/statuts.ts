import {
  transitionCommandePermise,
  type StatutCourse,
  type ModeCommande,
  type ModePaiement,
  type StatutCommande,
  type StatutPaiementCommande,
} from '@resto/contracts';
import type { CodeErreur } from '../http/erreurs.js';
import { annulableLe, type Temps } from './estimation.js';

export const STATUTS_COMMANDE: readonly StatutCommande[] = [
  'recue',
  'acceptee',
  'refusee',
  'en_preparation',
  'prete',
  'en_route',
  'livree',
  'servie',
  'annulee',
  'non_remise',
];

export const estStatut = (v: unknown): v is StatutCommande =>
  typeof v === 'string' && (STATUTS_COMMANDE as readonly string[]).includes(v);

/** Statuts qui exigent un motif (400 `MOTIF_REQUIS` sinon). */
export const STATUTS_AVEC_MOTIF: readonly StatutCommande[] = ['refusee', 'annulee'];

/**
 * `client` : le client de la commande ; `gestionnaire` : restaurateur propriétaire ou admin ;
 * `livreur` : le livreur qui tient la course de la commande (sprint 2).
 */
export type Acteur = 'client' | 'gestionnaire' | 'livreur';

/** Statuts que seule la course donne, d'après `livraisons.course.statut_change` : `livree` exige le code du client. */
export const STATUTS_LIVRAISON: readonly StatutCommande[] = ['en_route', 'livree', 'non_remise'];

/** Statut de paiement d'une nouvelle commande. */
export function statutPaiementInitial(mode: ModePaiement): StatutPaiementCommande {
  return mode === 'especes' ? 'a_encaisser' : 'en_attente';
}

export interface EtatCommande {
  statut: StatutCommande;
  mode: ModeCommande;
  modePaiement: ModePaiement;
  statutPaiement: StatutPaiementCommande;
  course?: { livreurId?: string; statut: StatutCourse };
  temps?: Temps;
}

export interface Refus {
  code: CodeErreur;
  /** Précision pour `details.raison`. */
  raison?: 'passer_par_la_course';
}

/**
 * Règles de changement de statut, dans l'ordre où elles sont vérifiées.
 * Renvoie le refus à lever, ou `null` si le changement est permis.
 * - Le client ne peut qu'annuler : une commande `recue`, ou `acceptee` que le restaurant n'a pas commencée
 *   `RETARD_ANNULATION_MINUTES` après l'heure où elle devait être prête.
 * - En livraison, personne ne demande `en_route`, `livree` ni `non_remise` : la course les déclenche,
 *   et `livree` y exige le code de remise du client. Un restaurateur qui livre lui-même s'ajoute
 *   comme livreur de son restaurant.
 * - Sinon, `transitionCommandePermise` des contrats (409 `TRANSITION_INTERDITE`).
 * - Une commande Mobile Money ne s'accepte qu'une fois payée (409 `PAIEMENT_EN_ATTENTE`).
 */
export function refusTransition(
  acteur: Acteur,
  commande: EtatCommande,
  vers: StatutCommande,
  maintenant = new Date(),
): Refus | null {
  if (acteur === 'client') {
    if (vers !== 'annulee') return { code: 'ROLE_REQUIS' };
    const limite = commande.statut === 'acceptee' && annulableLe(commande.temps ?? {});
    const oubliee = limite && maintenant >= limite;
    if (commande.statut !== 'recue' && !oubliee) return { code: 'TRANSITION_INTERDITE' };
  }
  if (acteur === 'livreur' && !STATUTS_LIVRAISON.includes(vers)) return { code: 'ROLE_REQUIS' };
  if (commande.mode === 'livraison' && STATUTS_LIVRAISON.includes(vers)) {
    return { code: 'TRANSITION_INTERDITE', raison: 'passer_par_la_course' };
  }
  if (!transitionCommandePermise(commande.statut, vers, commande.mode)) {
    return { code: 'TRANSITION_INTERDITE' };
  }
  if (
    vers === 'acceptee' &&
    commande.modePaiement === 'mobile_money' &&
    commande.statutPaiement !== 'reussi'
  ) {
    return { code: 'PAIEMENT_EN_ATTENTE' };
  }
  return null;
}
