import type { Role } from '@resto/contracts';

// Emplacement de la vérification JWT. Le fil Comptes fournit l'implémentation
// (jeton d'accès de 15 min, claims `sub` et `roles`) et la branche dans AuthModule.

export interface Identite {
  utilisateurId: string;
  roles: Role[];
}

export interface VerificateurJeton {
  /** Renvoie l'identité si le jeton est valide, sinon `null`. */
  verifier(jeton: string): Promise<Identite | null>;
}

export const VERIFICATEUR_JETON = Symbol('VERIFICATEUR_JETON');

/** Par défaut, aucun jeton n'est accepté tant que Comptes n'a pas branché le sien. */
export class VerificateurNonConfigure implements VerificateurJeton {
  async verifier(): Promise<Identite | null> {
    return null;
  }
}
