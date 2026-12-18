import type { StatutCommande, StatutPaiementCommande } from '@resto/contracts';
import type pg from 'pg';
import { ajouterEvenement } from '../evenements/outbox.js';
import type { CommandeStockee, DepotCommandes } from './depot.js';

/**
 * Applique un changement de statut déjà autorisé : statut, historique et événement
 * `commandes.commande.statut_change`, dans la transaction `c`. Renvoie la commande à jour (en mémoire).
 */
export async function appliquerStatut(
  depot: DepotCommandes,
  c: pg.PoolClient,
  cmd: CommandeStockee,
  vers: StatutCommande,
  parUtilisateurId: string,
  motif?: string,
  correlationId?: string,
): Promise<CommandeStockee> {
  await depot.changerStatut(c, cmd.id, vers);
  await depot.historiser(c, cmd.id, cmd.statut, vers, parUtilisateurId, motif);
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
      parUtilisateurId,
      ...(motif ? { motif } : {}),
    },
    correlationId,
  );
  return { ...cmd, statut: vers };
}

/** Change `statutPaiement` et publie `commandes.commande.paiement_change`, dans la transaction `c`. */
export async function appliquerStatutPaiement(
  depot: DepotCommandes,
  c: pg.PoolClient,
  cmd: CommandeStockee,
  nouveau: StatutPaiementCommande,
  correlationId?: string,
): Promise<CommandeStockee> {
  await depot.changerStatutPaiement(c, cmd.id, nouveau);
  await ajouterEvenement(
    c,
    'commandes.commande.paiement_change',
    {
      commandeId: cmd.id,
      restaurantId: cmd.restaurantId,
      clientId: cmd.clientId,
      ancien: cmd.statutPaiement,
      nouveau,
    },
    correlationId,
  );
  return { ...cmd, statutPaiement: nouveau };
}
