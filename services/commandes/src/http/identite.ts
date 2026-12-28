import type { Role } from '@resto/contracts';
import type { Request } from 'express';
import { ErreurMetier } from './erreurs.js';

/** Identité posée par la passerelle (en-têtes `X-Utilisateur-Id` et `X-Roles`). */
export interface Identite {
  utilisateurId: string;
  roles: Role[];
}

export function lireIdentite(req: Request): Identite | undefined {
  const utilisateurId = req.header('x-utilisateur-id')?.trim().toLowerCase();
  if (!utilisateurId) return undefined;
  const roles = (req.header('x-roles') ?? '')
    .split(',')
    .map((r: string) => r.trim())
    .filter(Boolean) as Role[];
  return { utilisateurId, roles };
}

export function exigerIdentite(req: Request): Identite {
  const identite = lireIdentite(req);
  if (!identite) throw new ErreurMetier('NON_AUTHENTIFIE');
  return identite;
}

export function exigerRole(identite: Identite, ...roles: Role[]): void {
  if (!roles.some((r) => identite.roles.includes(r))) {
    throw new ErreurMetier('ROLE_REQUIS', { roles });
  }
}

export const estAdmin = (identite: Identite) => identite.roles.includes('admin');
