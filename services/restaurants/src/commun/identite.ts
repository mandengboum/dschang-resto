import { createParamDecorator, type ExecutionContext } from '@nestjs/common';
import type { Request } from 'express';
import type { Role } from '@resto/contracts';
import { nonAuthentifie, roleRequis } from './erreurs.js';

/** Identité posée par la passerelle (`X-Utilisateur-Id`, `X-Roles`), absente si l'appel est anonyme. */
export interface Identite {
  utilisateurId?: string;
  roles: Role[];
}

export function lireIdentite(req: Request): Identite {
  const id = req.headers['x-utilisateur-id'];
  const roles = req.headers['x-roles'];
  return {
    utilisateurId: typeof id === 'string' && id ? id.toLowerCase() : undefined,
    roles: (typeof roles === 'string' ? roles.split(',') : [])
      .map((r) => r.trim())
      .filter(Boolean) as Role[],
  };
}

export const Moi = createParamDecorator((_: unknown, ctx: ExecutionContext): Identite =>
  lireIdentite(ctx.switchToHttp().getRequest<Request>()),
);

export const estAdmin = (i: Identite) => i.roles.includes('admin');

/** Exige un utilisateur connecté ; avec `role`, exige aussi ce rôle. */
export function exiger(i: Identite, role?: Role): string {
  if (!i.utilisateurId) throw nonAuthentifie();
  if (role && !i.roles.includes(role)) throw roleRequis(role);
  return i.utilisateurId;
}
