import type { StatutCommande, StatutPaiementCommande } from '@resto/contracts';
import { ajouterEvenement, type Acces } from '@resto/base-mongo';
import { rendreBon } from '../bons/bons.js';
import { tempsApres } from '../domaine/estimation.js';
import type { CommandeStockee, DepotCommandes } from './depot.js';

/**
 * Applique un changement de statut déjà autorisé : statut, historique et événement
 * `commandes.commande.statut_change`, dans la transaction `c`. L'heure prévue est recalculée, et annoncée
 * (`estimation_change`) à l'acceptation ou si elle recule. Renvoie la commande à jour (en mémoire).
 */
export async function appliquerStatut(
  depot: DepotCommandes,
  c: Acces,
  cmd: CommandeStockee,
  vers: StatutCommande,
  parUtilisateurId: string,
  motif?: string,
  correlationId?: string,
  preparationMinutes?: number,
): Promise<CommandeStockee> {
  const { champs, retard } = tempsApres(cmd.temps, cmd.mode, vers, new Date(), preparationMinutes);
  if (retard) champs.retardsPrevenus = (cmd.temps.retardsPrevenus ?? 0) + 1;
  await depot.majTemps(c, cmd.id, champs);
  await depot.changerStatut(c, cmd.id, cmd.statut, vers, parUtilisateurId, motif);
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
  if (cmd.bonId && (vers === 'refusee' || vers === 'annulee')) {
    await rendreBon(c, cmd.bonId, cmd.id);
  }
  const apres = { ...cmd, statut: vers, temps: { ...cmd.temps, ...champs } };
  if (vers === 'acceptee') await annoncerEstimation(c, apres, 'acceptation', correlationId);
  else if (retard) await annoncerEstimation(c, apres, 'retard', correlationId);
  return apres;
}

/** Publie l'heure prévue de la commande (`commandes.commande.estimation_change`), dans la transaction `c`. */
export async function annoncerEstimation(
  c: Acces,
  cmd: CommandeStockee,
  cause: 'acceptation' | 'ajout' | 'retard',
  correlationId?: string,
) {
  const { preteVers, arriveeVers } = cmd.temps;
  if (!preteVers || !arriveeVers) return;
  await ajouterEvenement(
    c,
    'commandes.commande.estimation_change',
    {
      commandeId: cmd.id,
      restaurantId: cmd.restaurantId,
      clientId: cmd.clientId,
      mode: cmd.mode,
      cause,
      preteVers: preteVers.toISOString(),
      arriveeVers: arriveeVers.toISOString(),
    },
    correlationId,
  );
}

/** Change `statutPaiement` et publie `commandes.commande.paiement_change`, dans la transaction `c`. */
export async function appliquerStatutPaiement(
  depot: DepotCommandes,
  c: Acces,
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
