import { createPublicKey, verify, type JsonWebKey } from 'node:crypto';
import { ErreurMetier } from '../commun/erreurs.js';
import type { IdentiteGoogle, VerificateurGoogle } from '../domaine/modele.js';

const URL_CLES = 'https://www.googleapis.com/oauth2/v3/certs';
const EMETTEURS = ['accounts.google.com', 'https://accounts.google.com'];
/** Tolérance d'horloge entre ce serveur et Google. */
const TOLERANCE_S = 60;

interface ClesGoogle {
  cles: Map<string, JsonWebKey>;
  expireLe: number;
}

/**
 * Vérifie un jeton d'identité Google (« ID token », JWT RS256) sans dépendance :
 * clés publiques de Google (mises en cache selon `Cache-Control`), signature, émetteur,
 * audience (un des identifiants clients de GOOGLE_CLIENT_IDS), expiration et e-mail vérifié.
 */
export class VerificateurGoogleHttp implements VerificateurGoogle {
  private cache?: ClesGoogle;
  readonly configure: boolean;

  constructor(
    private readonly audiences: string[],
    private readonly o: { envoyer?: typeof fetch; maintenant?: () => number } = {},
  ) {
    this.configure = audiences.length > 0;
  }

  private maintenantS() {
    return Math.floor((this.o.maintenant?.() ?? Date.now()) / 1000);
  }

  private async cles(forcer = false): Promise<Map<string, JsonWebKey>> {
    if (!forcer && this.cache && this.cache.expireLe > Date.now()) return this.cache.cles;
    let r: Response;
    try {
      r = await (this.o.envoyer ?? fetch)(URL_CLES, { signal: AbortSignal.timeout(5000) });
    } catch {
      throw new ErreurMetier('SERVICE_INDISPONIBLE');
    }
    if (!r.ok) throw new ErreurMetier('SERVICE_INDISPONIBLE');
    const corps = (await r.json()) as { keys?: Array<JsonWebKey & { kid?: string }> };
    const maxAge = Number(/max-age=(\d+)/.exec(r.headers.get('cache-control') ?? '')?.[1] ?? 3600);
    const cles = new Map((corps.keys ?? []).filter((k) => k.kid).map((k) => [k.kid!, k]));
    this.cache = { cles, expireLe: Date.now() + maxAge * 1000 };
    return cles;
  }

  async verifier(idToken: string): Promise<IdentiteGoogle> {
    if (!this.configure) throw new ErreurMetier('SERVICE_INDISPONIBLE', { raison: 'google' });
    const invalide = () => new ErreurMetier('GOOGLE_JETON_INVALIDE');
    const parties = idToken.split('.');
    if (parties.length !== 3) throw invalide();
    const [e, c, s] = parties as [string, string, string];
    let entete: { alg?: string; kid?: string };
    let claims: Record<string, unknown>;
    try {
      entete = JSON.parse(Buffer.from(e, 'base64url').toString());
      claims = JSON.parse(Buffer.from(c, 'base64url').toString());
    } catch {
      throw invalide();
    }
    if (entete.alg !== 'RS256' || !entete.kid) throw invalide();
    // Clé inconnue : Google a peut-être fait tourner ses clés, on relit une fois.
    const jwk = (await this.cles()).get(entete.kid) ?? (await this.cles(true)).get(entete.kid);
    if (!jwk) throw invalide();
    const ok = verify(
      'RSA-SHA256',
      Buffer.from(`${e}.${c}`),
      createPublicKey({ key: jwk, format: 'jwk' }),
      Buffer.from(s, 'base64url'),
    );
    if (!ok) throw invalide();

    const maintenant = this.maintenantS();
    const aud = claims.aud;
    if (!EMETTEURS.includes(claims.iss as string)) throw invalide();
    if (typeof aud !== 'string' || !this.audiences.includes(aud)) throw invalide();
    if (typeof claims.exp !== 'number' || claims.exp + TOLERANCE_S < maintenant) throw invalide();
    if (typeof claims.iat === 'number' && claims.iat - TOLERANCE_S > maintenant) throw invalide();
    const verifie = claims.email_verified === true || claims.email_verified === 'true';
    if (typeof claims.sub !== 'string' || typeof claims.email !== 'string' || !verifie)
      throw invalide();
    return {
      sub: claims.sub,
      email: claims.email.trim().toLowerCase(),
      ...(typeof claims.name === 'string' && claims.name.trim() && { nom: claims.name.trim() }),
      ...(typeof claims.picture === 'string' &&
        claims.picture.startsWith('https://') && { photoUrl: claims.picture }),
    };
  }
}

/** Identifiants clients OAuth acceptés (web, Android, iOS), séparés par des virgules. */
export function audiencesGoogle(env = process.env): string[] {
  return (env.GOOGLE_CLIENT_IDS ?? '')
    .split(',')
    .map((x) => x.trim())
    .filter(Boolean);
}
