import { Logger } from '@nestjs/common';
import { createSign } from 'node:crypto';
import type { EnvoyeurPush, MessagePush, ResultatPush } from './envoyeur.js';

/** Champs utiles du fichier JSON de compte de service Firebase. */
export interface CompteService {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

const PORTEE = 'https://www.googleapis.com/auth/firebase.messaging';
const URL_JETON = 'https://oauth2.googleapis.com/token';

/**
 * Lit le compte de service dans `FCM_COMPTE_SERVICE` (JSON brut ou encodé en base64).
 * Renvoie `null` si la variable est absente : on utilise alors l'envoyeur console.
 */
export function lireCompteService(valeur = process.env.FCM_COMPTE_SERVICE): CompteService | null {
  if (!valeur?.trim()) return null;
  const texte = valeur.trim().startsWith('{')
    ? valeur
    : Buffer.from(valeur, 'base64').toString('utf8');
  const compte = JSON.parse(texte) as CompteService;
  if (!compte.project_id || !compte.client_email || !compte.private_key) {
    throw new Error('FCM_COMPTE_SERVICE incomplet (project_id, client_email, private_key)');
  }
  return compte;
}

const base64url = (b: Buffer | string) => Buffer.from(b).toString('base64url');

/**
 * Firebase Cloud Messaging, API HTTP v1, sans SDK : un jeton OAuth est obtenu en signant un JWT
 * RS256 avec la clé du compte de service, puis gardé jusqu'à une minute avant son expiration.
 */
export class EnvoyeurFcm implements EnvoyeurPush {
  private readonly logger = new Logger('FCM');
  private acces?: { jeton: string; expire: number };

  constructor(
    private readonly compte: CompteService,
    private readonly fetcher: typeof fetch = fetch,
    private readonly maintenant: () => number = Date.now,
  ) {}

  private async jetonAcces(): Promise<string> {
    if (this.acces && this.acces.expire > this.maintenant() + 60_000) return this.acces.jeton;
    const iat = Math.floor(this.maintenant() / 1000);
    const aud = this.compte.token_uri ?? URL_JETON;
    const entete = base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
    const corps = base64url(
      JSON.stringify({ iss: this.compte.client_email, scope: PORTEE, aud, iat, exp: iat + 3600 }),
    );
    const signature = createSign('RSA-SHA256')
      .update(`${entete}.${corps}`)
      .sign(this.compte.private_key)
      .toString('base64url');
    const res = await this.fetcher(aud, {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: `${entete}.${corps}.${signature}`,
      }).toString(),
    });
    if (!res.ok) throw new Error(`jeton OAuth refusé (${res.status})`);
    const r = (await res.json()) as { access_token: string; expires_in: number };
    this.acces = { jeton: r.access_token, expire: this.maintenant() + r.expires_in * 1000 };
    return r.access_token;
  }

  async envoyer(jeton: string, message: MessagePush): Promise<ResultatPush> {
    try {
      const acces = await this.jetonAcces();
      const res = await this.fetcher(
        `https://fcm.googleapis.com/v1/projects/${this.compte.project_id}/messages:send`,
        {
          method: 'POST',
          headers: { authorization: `Bearer ${acces}`, 'content-type': 'application/json' },
          body: JSON.stringify({
            message: {
              token: jeton,
              notification: { title: message.titre, body: message.texte },
              data: message.donnees,
              // Commandes et courses n'attendent pas : réveil immédiat, avec le son par défaut.
              android: { priority: 'HIGH', notification: { sound: 'default' } },
              apns: { payload: { aps: { sound: 'default' } } },
              webpush: {
                headers: { Urgency: 'high' },
                notification: { icon: 'icons/Icon-192.png' },
              },
            },
          }),
        },
      );
      if (res.ok) return 'ok';
      const erreur = (await res.json().catch(() => ({}))) as {
        error?: { status?: string; details?: { errorCode?: string }[] };
      };
      const codes = (erreur.error?.details ?? []).map((d) => d.errorCode);
      if (codes.includes('UNREGISTERED')) return 'jeton_invalide';
      this.logger.warn(
        `Push refusé (${res.status} ${erreur.error?.status ?? ''} ${codes.join(',')})`,
      );
      return 'echec';
    } catch (e) {
      this.logger.warn(`Push impossible : ${(e as Error).message}`);
      return 'echec';
    }
  }
}
