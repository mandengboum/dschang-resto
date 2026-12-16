import type { Request } from 'express';
import type { Identite, VerificateurJeton } from './verificateur-jeton.js';

/** `undefined` : aucun jeton ; `null` : jeton présent mais invalide. */
export async function identifier(
  req: Request,
  verificateur: VerificateurJeton,
): Promise<Identite | null | undefined> {
  const jeton = req.headers.authorization?.match(/^Bearer (.+)$/i)?.[1];
  if (!jeton) return undefined;
  return verificateur.verifier(jeton);
}
