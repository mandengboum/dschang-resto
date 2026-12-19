import type { Evenement, ModePaiement, MontantXaf, StatutCommande, Uuid } from '@resto/contracts';
import type { PaiementEnregistre } from './domaine/modele.js';

/** Persistance des paiements et de l'outbox (même transaction). */
export interface DepotPaiements {
  /**
   * Enregistre un paiement `en_attente` et son événement `initie`.
   * Lève `ConflitPaiementActif` si la commande a déjà un paiement `en_attente` ou `reussi`.
   */
  creer(p: PaiementEnregistre, evenement: Evenement<'paiements.paiement.initie'>): Promise<void>;
  lire(id: Uuid): Promise<PaiementEnregistre | null>;
  /** Paiement `en_attente` ou `reussi` de la commande, s'il existe. */
  actifPourCommande(commandeId: Uuid): Promise<PaiementEnregistre | null>;
  definirReference(id: Uuid, referenceAgregateur: string): Promise<void>;
  /**
   * Passe un paiement `en_attente` à `reussi` ou `echoue` et ajoute l'événement à l'outbox.
   * Renvoie `false` (et n'écrit rien) si le paiement n'était plus `en_attente` : c'est l'idempotence.
   */
  finaliser(
    id: Uuid,
    changement: { statut: 'reussi' | 'echoue'; raison?: string; referenceAgregateur?: string },
    evenement: (p: PaiementEnregistre) => Evenement,
  ): Promise<boolean>;
  enAttenteDepuis(avant: Date, limite: number): Promise<PaiementEnregistre[]>;
}

export class ConflitPaiementActif extends Error {}

export interface Outbox {
  /** Publie les événements en attente ; renvoie le nombre publié. */
  publierEnAttente(publier: (e: Evenement) => Promise<void>, limite?: number): Promise<number>;
}

export type ReponseMontant =
  { total: MontantXaf; modePaiement: ModePaiement; statut: StatutCommande } | 'introuvable';

/** Accès à Commandes (requête NATS `commandes.commande.montant`). */
export interface SourceCommandes {
  /** Lève `CommandesIndisponible` si Commandes ne répond pas dans le délai. */
  montant(commandeId: Uuid, clientId: Uuid): Promise<ReponseMontant>;
}

export class CommandesIndisponible extends Error {}

/** Réponses rejouées pour `Idempotency-Key` (24 h). */
export interface MagasinIdempotence {
  reserver(cle: string, empreinte: string): Promise<ResultatReservation>;
  enregistrer(cle: string, empreinte: string, reponse: ReponseEnregistree): Promise<void>;
  liberer(cle: string): Promise<void>;
}

export interface ReponseEnregistree {
  statut: number;
  corps: unknown;
}

export type ResultatReservation =
  { etat: 'nouvelle' } | { etat: 'rejeu'; reponse: ReponseEnregistree } | { etat: 'conflit' };

/** Le magasin d'idempotence ne répond pas (Redis absent) : 503. */
export class IdempotenceIndisponible extends Error {}

export const DUREE_IDEMPOTENCE_S = 24 * 60 * 60;
