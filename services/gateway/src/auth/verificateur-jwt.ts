import { createPublicKey, verify, type KeyObject } from 'node:crypto';
import { ROLES, type Role } from '@resto/contracts';
import type { Identite, VerificateurJeton } from './verificateur-jeton.js';

// Vérification des jetons d'accès émis par Comptes : JWT EdDSA (Ed25519), 15 min, claims `sub` et `roles`.
// La passerelle n'a que la clé publique (JWT_CLE_PUBLIQUE) ; seul Comptes peut signer.

export const EMETTEUR = 'dschang-resto/comptes';
export const AUDIENCE = 'dschang-resto';

export function clePubliqueDepuisPem(pem: string): KeyObject {
  const cle = createPublicKey(pem.replace(/\\n/g, '\n'));
  if (cle.asymmetricKeyType !== 'ed25519') {
    throw new Error('JWT_CLE_PUBLIQUE doit être une clé publique Ed25519');
  }
  return cle;
}

export class VerificateurJwt implements VerificateurJeton {
  constructor(
    private readonly cle: KeyObject,
    private readonly maintenantS: () => number = () => Math.floor(Date.now() / 1000),
  ) {}

  async verifier(jeton: string): Promise<Identite | null> {
    const parties = jeton.split('.');
    if (parties.length !== 3) return null;
    const [entete, charge, signature] = parties as [string, string, string];
    try {
      if (JSON.parse(Buffer.from(entete, 'base64url').toString()).alg !== 'EdDSA') return null;
      const signee = Buffer.from(`${entete}.${charge}`);
      if (!verify(null, signee, this.cle, Buffer.from(signature, 'base64url'))) return null;
      const c = JSON.parse(Buffer.from(charge, 'base64url').toString());
      if (c.iss !== EMETTEUR || c.aud !== AUDIENCE) return null;
      if (typeof c.exp !== 'number' || c.exp <= this.maintenantS()) return null;
      if (typeof c.sub !== 'string' || !c.sub || !Array.isArray(c.roles)) return null;
      if (!c.roles.every((r: unknown) => (ROLES as readonly unknown[]).includes(r))) return null;
      return { utilisateurId: c.sub, roles: c.roles as Role[] };
    } catch {
      return null;
    }
  }
}
