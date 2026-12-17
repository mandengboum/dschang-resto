import { createPrivateKey, createPublicKey, sign, verify, type KeyObject } from 'node:crypto';
import { ROLES, type Role } from '@resto/contracts';

// JWT EdDSA (Ed25519) avec node:crypto, sans dépendance.
// Comptes signe avec JWT_CLE_PRIVEE ; la passerelle vérifie avec JWT_CLE_PUBLIQUE.

const ENTETE = Buffer.from(JSON.stringify({ alg: 'EdDSA', typ: 'JWT' })).toString('base64url');

export interface ClaimsAcces {
  sub: string;
  roles: Role[];
  iss: string;
  aud: string;
  iat: number;
  exp: number;
}

export function clePrivee(pem: string): KeyObject {
  const cle = createPrivateKey(pem);
  if (cle.asymmetricKeyType !== 'ed25519')
    throw new Error('JWT_CLE_PRIVEE doit être une clé Ed25519');
  return cle;
}

export function clePublique(pem: string): KeyObject {
  const cle = createPublicKey(pem);
  if (cle.asymmetricKeyType !== 'ed25519')
    throw new Error('JWT_CLE_PUBLIQUE doit être une clé Ed25519');
  return cle;
}

export function signerJwt(claims: ClaimsAcces, cle: KeyObject): string {
  const charge = Buffer.from(JSON.stringify(claims)).toString('base64url');
  const signature = sign(null, Buffer.from(`${ENTETE}.${charge}`), cle).toString('base64url');
  return `${ENTETE}.${charge}.${signature}`;
}

/** Renvoie les claims si signature, émetteur, audience et dates sont valides ; sinon `null`. */
export function verifierJwt(
  jeton: string,
  cle: KeyObject,
  attendu: { iss: string; aud: string },
  maintenantS = Math.floor(Date.now() / 1000),
): ClaimsAcces | null {
  const parties = jeton.split('.');
  if (parties.length !== 3) return null;
  const [entete, charge, signature] = parties as [string, string, string];
  try {
    const h = JSON.parse(Buffer.from(entete, 'base64url').toString());
    if (h.alg !== 'EdDSA') return null;
    const ok = verify(
      null,
      Buffer.from(`${entete}.${charge}`),
      cle,
      Buffer.from(signature, 'base64url'),
    );
    if (!ok) return null;
    const c = JSON.parse(Buffer.from(charge, 'base64url').toString()) as ClaimsAcces;
    if (c.iss !== attendu.iss || c.aud !== attendu.aud) return null;
    if (typeof c.exp !== 'number' || c.exp <= maintenantS) return null;
    if (typeof c.sub !== 'string' || !Array.isArray(c.roles)) return null;
    if (!c.roles.every((r) => (ROLES as readonly string[]).includes(r))) return null;
    return c;
  } catch {
    return null;
  }
}
