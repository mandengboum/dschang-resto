import {
  calculerCommission,
  type ModePaiement,
  type ModeCommande,
  type MontantXaf,
  type RequetesInternes,
} from '@resto/contracts';
import { ErreurMetier } from '../http/erreurs.js';

export type Carte = RequetesInternes['restaurants.carte.verifier']['reponse'];

export interface LigneSaisie {
  platId: string;
  quantite: number;
  note?: string;
}

export interface LigneFigee {
  platId: string;
  nom: string;
  prixUnitaire: MontantXaf;
  quantite: number;
  note?: string;
}

export interface Montants {
  lignes: LigneFigee[];
  sousTotal: MontantXaf;
  fraisLivraison: MontantXaf;
  total: MontantXaf;
  commission: MontantXaf;
}

/**
 * Vérifie la commande contre la carte relue chez Restaurants, puis fige les prix.
 * Les prix envoyés par l'app sont ignorés : seuls ceux de la carte comptent (règle 4).
 * Ordre des refus : restaurant fermé, mode non proposé, hors zone, plat indisponible.
 */
export function figerCommande(
  carte: Carte,
  mode: ModeCommande,
  lignes: LigneSaisie[],
  quartier?: string,
  modePaiement: ModePaiement = 'mobile_money',
): Montants {
  if (carte.statut !== 'valide' || !carte.restaurantOuvert) {
    throw new ErreurMetier('RESTAURANT_FERME');
  }
  if (
    (mode === 'livraison' && !carte.services.livraison) ||
    (mode === 'emporter' && !carte.services.emporter)
  ) {
    throw new ErreurMetier('MODE_NON_PROPOSE', { mode });
  }
  if (mode === 'livraison' && carte.zoneLivraison.length > 0) {
    const q = (quartier ?? '').trim().toLowerCase();
    if (!carte.zoneLivraison.some((z) => z.trim().toLowerCase() === q)) {
      throw new ErreurMetier('HORS_ZONE_LIVRAISON', { zoneLivraison: carte.zoneLivraison });
    }
  }

  const plats = new Map(carte.plats.map((p) => [p.platId.toLowerCase(), p]));
  const indisponibles = [
    ...new Set(
      lignes.filter((l) => !plats.get(l.platId.toLowerCase())?.disponible).map((l) => l.platId),
    ),
  ];
  if (indisponibles.length > 0) {
    throw new ErreurMetier('PLAT_INDISPONIBLE', { platIds: indisponibles });
  }

  const figees: LigneFigee[] = lignes.map((l) => {
    const plat = plats.get(l.platId.toLowerCase())!;
    return {
      platId: plat.platId,
      nom: plat.nom,
      prixUnitaire: plat.prix,
      quantite: l.quantite,
      ...(l.note ? { note: l.note } : {}),
    };
  });
  const sousTotal = figees.reduce((s, l) => s + l.prixUnitaire * l.quantite, 0);
  const fraisLivraison = mode === 'livraison' ? carte.fraisLivraison : 0;
  return {
    lignes: figees,
    sousTotal,
    fraisLivraison,
    total: sousTotal + fraisLivraison,
    // Commission sur le sous-total, hors frais de livraison (décision de contrat du 15/12).
    // Rien sur les espèces : l'argent ne passe pas par la plateforme.
    commission: modePaiement === 'especes' ? 0 : calculerCommission(sousTotal),
  };
}
