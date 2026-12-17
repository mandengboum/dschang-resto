import { Injectable } from '@nestjs/common';
import type { ErreurInterne, ReponseInterne, RequetesInternes } from '@resto/contracts';
import { DepotCommandes, versApi } from '../commandes/depot.js';
import { estUuid } from '../http/validation.js';

const INTROUVABLE: ErreurInterne = { erreur: { code: 'COMMANDE_INTROUVABLE' } };
const INVALIDE: ErreurInterne = { erreur: { code: 'VALIDATION' } };

/** Réponses aux requêtes internes servies par Commandes, indépendantes du transport NATS. */
@Injectable()
export class RepondeurRequetes {
  constructor(private readonly depot: DepotCommandes) {}

  /** Passerelle → Commandes : objet `Commande` complet, pour les flux SSE. */
  async lire(
    requete: Partial<RequetesInternes['commandes.commande.lire']['requete']>,
  ): Promise<ReponseInterne<'commandes.commande.lire'>> {
    if (!estUuid(requete?.commandeId)) return INVALIDE;
    const commande = await this.depot.lire(requete.commandeId);
    return commande ? { ...versApi(commande) } : INTROUVABLE;
  }

  /** Paiements → Commandes : montant à encaisser. Une commande d'un autre client est « introuvable ». */
  async montant(
    requete: Partial<RequetesInternes['commandes.commande.montant']['requete']>,
  ): Promise<ReponseInterne<'commandes.commande.montant'>> {
    if (!estUuid(requete?.commandeId) || !estUuid(requete?.clientId)) return INVALIDE;
    const commande = await this.depot.lire(requete.commandeId);
    if (!commande || commande.clientId.toLowerCase() !== requete.clientId.toLowerCase()) {
      return INTROUVABLE;
    }
    return { total: commande.total, modePaiement: commande.modePaiement, statut: commande.statut };
  }
}
