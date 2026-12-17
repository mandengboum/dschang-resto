import { createHmac, timingSafeEqual } from 'node:crypto';

/** Préfixe de l'en-tête `X-Signature` : `sha256=<hex>`. */
const PREFIXE = 'sha256=';

/** Signature HMAC-SHA256 du corps brut, au format de l'en-tête `X-Signature`. */
export function signer(corpsBrut: Buffer | string, secret: string): string {
  return PREFIXE + createHmac('sha256', secret).update(corpsBrut).digest('hex');
}

/**
 * Vérifie l'en-tête `X-Signature` contre le corps brut, en temps constant.
 * Toute forme inattendue (absent, mauvais préfixe, hex invalide, longueur) est refusée.
 */
export function signatureValide(
  corpsBrut: Buffer | string,
  enTete: string | string[] | undefined,
  secret: string,
): boolean {
  if (!secret || typeof enTete !== 'string' || !enTete.startsWith(PREFIXE)) return false;
  const recue = enTete.slice(PREFIXE.length);
  if (!/^[0-9a-f]{64}$/i.test(recue)) return false;
  const attendue = createHmac('sha256', secret).update(corpsBrut).digest();
  return timingSafeEqual(Buffer.from(recue, 'hex'), attendue);
}
