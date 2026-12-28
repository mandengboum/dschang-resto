import type { MontantXaf, Operateur, StatutCommande, StatutPaiement, Uuid } from '@resto/contracts';

export interface PaiementEnregistre {
  id: Uuid;
  /** Ce qui est payé : une commande (défaut) ou une réservation. */
  objet?: 'commande' | 'reservation';
  /** Id de la commande, ou de la réservation si `objet` vaut `reservation`. */
  commandeId: Uuid;
  clientId: Uuid;
  montant: MontantXaf;
  operateur: Operateur;
  /** Nom du fournisseur (`simulateur` au sprint 1). */
  fournisseur: string;
  statut: StatutPaiement;
  raison?: string;
  telephoneMasque: string;
  referenceAgregateur?: string;
  creeLe: Date;
}

/** Objet `Paiement` de l'OpenAPI. */
export interface PaiementApi {
  id: Uuid;
  commandeId?: Uuid;
  reservationId?: Uuid;
  montant: MontantXaf;
  operateur: Operateur;
  statut: StatutPaiement;
  raison?: string;
  telephoneMasque: string;
  referenceAgregateur?: string;
  creeLe: string;
}

export function versApi(p: PaiementEnregistre): PaiementApi {
  return {
    id: p.id,
    ...(p.objet === 'reservation' ? { reservationId: p.commandeId } : { commandeId: p.commandeId }),
    montant: p.montant,
    operateur: p.operateur,
    statut: p.statut,
    ...(p.raison ? { raison: p.raison } : {}),
    telephoneMasque: p.telephoneMasque,
    ...(p.referenceAgregateur ? { referenceAgregateur: p.referenceAgregateur } : {}),
    creeLe: p.creeLe.toISOString(),
  };
}

/** Statuts de commande pour lesquels un paiement n'a plus de sens. */
export const STATUTS_COMMANDE_NON_PAYABLES: readonly StatutCommande[] = ['refusee', 'annulee'];
