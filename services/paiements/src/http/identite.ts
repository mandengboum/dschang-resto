import type { Request } from 'express';
import { ErreurMetier } from '../erreurs.js';

/** Identité posée par la passerelle après vérification du jeton. */
export function identite(req: Request): { utilisateurId: string; roles: string[] } {
  const utilisateurId = req.headers['x-utilisateur-id'];
  if (typeof utilisateurId !== 'string' || !utilisateurId)
    throw new ErreurMetier('NON_AUTHENTIFIE');
  const roles = String(req.headers['x-roles'] ?? '')
    .split(',')
    .map((r) => r.trim())
    .filter(Boolean);
  return { utilisateurId: utilisateurId.toLowerCase(), roles };
}
