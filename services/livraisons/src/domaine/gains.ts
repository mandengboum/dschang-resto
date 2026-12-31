import type { ModePaiement } from '@resto/contracts';

/**
 * Le gain d'une course est le montant de livraison fixé par le restaurant, en entier.
 * - Commande en espèces livrée : le livreur garde ce montant sur ce qu'il a encaissé et remet le reste au
 *   restaurant. Le montant qu'il déclare n'y change rien : le client a donné son code, donc il a payé.
 * - Commande en espèces non remise : il garde ce qu'il a pu encaisser, la plateforme verse le reste.
 * - Mobile Money : la plateforme a reçu l'argent du client, elle verse tout.
 */
export function calculerGain(c: {
  statut: 'livree' | 'non_remise';
  modePaiement: ModePaiement;
  fraisLivraison: number;
  especesEncaissees: number;
}): { especes: number; aVerser: number } {
  if (c.modePaiement !== 'especes') return { especes: 0, aVerser: c.fraisLivraison };
  const especes =
    c.statut === 'livree' ? c.fraisLivraison : Math.min(c.fraisLivraison, c.especesEncaissees);
  return { especes, aVerser: c.fraisLivraison - especes };
}
