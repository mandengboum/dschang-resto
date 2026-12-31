import type { Acces } from '@resto/base-mongo';
import {
  REGLES_RETARD,
  reglage,
  TOTAL_MINIMUM_AVEC_BON,
  type IsoDateTime,
  type MontantXaf,
  type ResponsableRetard,
  type StatutBon,
} from '@resto/contracts';
import type { DocBon } from '../db/collections.js';
import type { Retard } from '../domaine/estimation.js';
import { ErreurMetier } from '../http/erreurs.js';

/** Objet `Bon` de l'OpenAPI. */
export interface Bon {
  id: string;
  montant: MontantXaf;
  statut: StatutBon;
  /** Commande livrée en retard qui a donné ce bon. */
  commandeId: string;
  restaurantNom: string;
  creeLe: IsoDateTime;
  expireLe: IsoDateTime;
}

const bons = (a: Acces) => a.col<DocBon>('bons');

/** Réglages lus à chaque usage : ils changent au redémarrage, sans modifier le code. */
export const reglesBon = () => ({
  minutes: reglage(process.env.RETARD_BON_MINUTES, REGLES_RETARD.minutes),
  montant: reglage(process.env.RETARD_BON_MONTANT, REGLES_RETARD.bonMontant),
  validiteJours: reglage(process.env.RETARD_BON_VALIDITE_JOURS, REGLES_RETARD.bonValiditeJours),
});

/** Grand retard : le responsable est celui qui en a causé la plus grande part. */
export function responsableDe(r: Retard): ResponsableRetard | undefined {
  if (r.minutes < Math.max(1, reglesBon().minutes)) return undefined;
  return r.livreurMinutes > r.restaurantMinutes ? 'livreur' : 'restaurant';
}

/** Offre un bon au client, un seul par commande ; `null` s'il existe déjà ou si les bons sont coupés (0). */
export async function offrirBon(
  c: Acces,
  d: {
    commandeId: string;
    clientId: string;
    restaurantId: string;
    restaurantNom: string;
    responsable: ResponsableRetard;
  },
  maintenant = new Date(),
): Promise<DocBon | null> {
  const { montant, validiteJours } = reglesBon();
  if (montant === 0) return null;
  const doc: DocBon = {
    _id: d.commandeId,
    client_id: d.clientId,
    restaurant_id: d.restaurantId,
    restaurant_nom: d.restaurantNom,
    montant,
    a_charge: d.responsable === 'restaurant' ? 'restaurant' : 'plateforme',
    utilise_par: null,
    cree_le: maintenant,
    expire_le: new Date(maintenant.getTime() + validiteJours * 86_400_000),
  };
  return (await bons(c).insererSiAbsent(doc)) ? doc : null;
}

export async function listerBons(a: Acces, clientId: string): Promise<Bon[]> {
  const maintenant = new Date();
  const docs = await bons(a).trouver(
    { client_id: clientId },
    { sort: { expire_le: 1, _id: 1 }, limit: 100 },
  );
  return docs.map((b) => ({
    id: b._id,
    montant: b.montant,
    statut: b.utilise_par ? 'utilise' : b.expire_le <= maintenant ? 'expire' : 'disponible',
    commandeId: b._id,
    restaurantNom: b.restaurant_nom,
    creeLe: b.cree_le.toISOString(),
    expireLe: b.expire_le.toISOString(),
  }));
}

/** Réserve le bon pour la commande `parCommandeId` et donne la réduction ; 422 `BON_INVALIDE` sinon. */
export async function utiliserBon(
  c: Acces,
  d: { bonId: string; clientId: string; parCommandeId: string; total: number },
): Promise<{ bonId: string; montant: MontantXaf; aChargeRestaurantId?: string }> {
  const b = await bons(c).verrouiller({ _id: d.bonId, client_id: d.clientId });
  const montant = b ? Math.min(b.montant, d.total - TOTAL_MINIMUM_AVEC_BON) : 0;
  if (!b || b.utilise_par || b.expire_le <= new Date() || montant <= 0) {
    throw new ErreurMetier('BON_INVALIDE');
  }
  await bons(c).modifier({ _id: b._id }, { $set: { utilise_par: d.parCommandeId } });
  return {
    bonId: b._id,
    montant,
    ...(b.a_charge === 'restaurant' ? { aChargeRestaurantId: b.restaurant_id } : {}),
  };
}

/** Commande refusée ou annulée : le client retrouve son bon, avec sa date de fin d'origine. */
export async function rendreBon(c: Acces, bonId: string, parCommandeId: string): Promise<void> {
  await bons(c).modifier(
    { _id: bonId, utilise_par: parCommandeId },
    { $set: { utilise_par: null } },
  );
}
