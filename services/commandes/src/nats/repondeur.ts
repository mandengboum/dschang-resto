import { Injectable } from '@nestjs/common';
import {
  CODES_ERREUR_METIER,
  type ErreurInterne,
  type ReponseInterne,
  type RequetesInternes,
} from '@resto/contracts';
import { DepotCommandes, versApi } from '../commandes/depot.js';
import { estUuid } from '../http/validation.js';

const INTROUVABLE: ErreurInterne = { erreur: { code: 'COMMANDE_INTROUVABLE' } };
const INVALIDE: ErreurInterne = { erreur: { code: 'VALIDATION' } };
const CODE_NON_LIVRAISON: keyof typeof CODES_ERREUR_METIER.commandes = 'MODE_NON_LIVRAISON';

/** Réponses aux requêtes internes servies par Commandes, indépendantes du transport NATS. */
@Injectable()
export class RepondeurRequetes {
  constructor(private readonly depot: DepotCommandes) {}

  /** Passerelle → Commandes : objet `Commande` complet, pour les flux SSE. */
  async lire(
    requete: Partial<RequetesInternes['commandes.commande.lire']['requete']>,
  ): Promise<ReponseInterne<'commandes.commande.lire'>> {
    if (!estUuid(requete?.commandeId)) return INVALIDE;
    const commande = await this.depot.lire(requete.commandeId.toLowerCase());
    return commande ? { ...versApi(commande) } : INTROUVABLE;
  }

  /** Paiements → Commandes : montant à encaisser. Une commande d'un autre client est « introuvable ». */
  async montant(
    requete: Partial<RequetesInternes['commandes.commande.montant']['requete']>,
  ): Promise<ReponseInterne<'commandes.commande.montant'>> {
    if (!estUuid(requete?.commandeId) || !estUuid(requete?.clientId)) return INVALIDE;
    const commande = await this.depot.lire(requete.commandeId.toLowerCase());
    if (!commande || commande.clientId !== requete.clientId.toLowerCase()) {
      return INTROUVABLE;
    }
    return { total: commande.total, modePaiement: commande.modePaiement, statut: commande.statut };
  }

  /** Comptes → Commandes : une suppression de compte attend la fin de ces commandes. */
  async enCours(
    requete: Partial<RequetesInternes['commandes.utilisateur.en_cours']['requete']>,
  ): Promise<ReponseInterne<'commandes.utilisateur.en_cours'>> {
    const ids = requete?.restaurantIds;
    if (!estUuid(requete?.utilisateurId) || !Array.isArray(ids) || !ids.every(estUuid))
      return INVALIDE;
    return {
      enCours: await this.depot.compterEnCours(
        requete.utilisateurId.toLowerCase(),
        ids.map((id) => id.toLowerCase()),
      ),
    };
  }

  /** Avis → Commandes : le client a-t-il une commande `livree` ou `servie` dans ce restaurant ? */
  async aCommande(
    requete: Partial<RequetesInternes['commandes.client.a_commande']['requete']>,
  ): Promise<ReponseInterne<'commandes.client.a_commande'>> {
    if (!estUuid(requete?.clientId) || !estUuid(requete?.restaurantId)) return INVALIDE;
    const commandeId = await this.depot.derniereCommandeTerminee(
      requete.clientId.toLowerCase(),
      requete.restaurantId.toLowerCase(),
    );
    return commandeId ? { commandeTerminee: true, commandeId } : { commandeTerminee: false };
  }

  /**
   * Livraisons → Commandes : adresse, téléphone et somme à encaisser à la remise
   * (total en espèces non encore réglé, sinon 0). Commande sans livraison : `MODE_NON_LIVRAISON`.
   */
  async livraison(
    requete: Partial<RequetesInternes['commandes.commande.livraison']['requete']>,
  ): Promise<ReponseInterne<'commandes.commande.livraison'>> {
    if (!estUuid(requete?.commandeId)) return INVALIDE;
    const c = await this.depot.lire(requete.commandeId.toLowerCase());
    if (!c) return INTROUVABLE;
    if (c.mode !== 'livraison' || !c.livraison) return { erreur: { code: CODE_NON_LIVRAISON } };
    return {
      restaurantId: c.restaurantId,
      clientId: c.clientId,
      mode: c.mode,
      statut: c.statut,
      aEncaisser: c.modePaiement === 'especes' && c.statutPaiement !== 'reussi' ? c.total : 0,
      livraison: c.livraison,
    };
  }
}
