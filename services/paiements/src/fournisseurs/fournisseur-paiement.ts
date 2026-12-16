import type { MontantXaf, Operateur, TelephoneE164, Uuid } from '@resto/contracts';

/**
 * Point de branchement d'un agrégateur Mobile Money.
 * Sprint 1 : `simulateur`. Sprint 3 : l'agrégateur réel choisi par MB, sans toucher au reste du service.
 */
export interface FournisseurPaiement {
  /** Nom utilisé dans la route `/paiements/notifications/{agregateur}`. */
  readonly nom: string;

  /** Lance la demande ; le client valide sur son téléphone. Le résultat arrive par notification. */
  initier(demande: DemandePaiement): Promise<{ referenceAgregateur: string }>;

  /**
   * Vérifie la signature d'une notification et la lit.
   * Renvoie `null` si la signature ou le contenu est invalide (→ 401).
   */
  verifierNotification(corpsBrut: Buffer, enTetes: EnTetes): NotificationPaiement | null;

  /** Statut chez l'agrégateur, pour rattraper une notification perdue. */
  lireStatut(referenceAgregateur: string): Promise<StatutFournisseur>;
}

export interface DemandePaiement {
  /** Notre référence, renvoyée dans la notification. */
  paiementId: Uuid;
  montant: MontantXaf;
  operateur: Operateur;
  telephone: TelephoneE164;
}

export interface NotificationPaiement {
  paiementId: Uuid;
  referenceAgregateur: string;
  statut: 'reussi' | 'echoue';
  raison?: string;
  /** Montant encaissé selon l'agrégateur, comparé au montant attendu. */
  montant?: MontantXaf;
}

export interface StatutFournisseur {
  statut: 'en_attente' | 'reussi' | 'echoue';
  raison?: string;
}

export type EnTetes = Record<string, string | string[] | undefined>;
