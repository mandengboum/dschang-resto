import { Body, Controller, Get, Headers, HttpCode, Param, Post, Query } from '@nestjs/common';
import type { Role, StatutCompte } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import * as v from '../commun/validation.js';
import { ComptesService } from '../domaine/comptes.service.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ROLES: readonly Role[] = ['client', 'restaurateur', 'livreur', 'admin'];
const STATUTS: readonly StatutCompte[] = ['actif', 'suspendu'];

/** Identité posée par la passerelle après vérification du jeton. */
function identite(id?: string, roles?: string) {
  if (!id || !UUID.test(id)) throw new ErreurMetier('NON_AUTHENTIFIE');
  return {
    utilisateurId: id.toLowerCase(),
    roles: (roles ?? '')
      .split(',')
      .map((r) => r.trim())
      .filter(Boolean) as Role[],
  };
}

function entier(nom: string, brut: unknown, defaut: number, max: number): number {
  if (brut === undefined) return defaut;
  const n = Number(brut);
  if (!Number.isInteger(n) || n < 1 || n > max)
    throw new ErreurMetier('VALIDATION', { champ: nom });
  return n;
}

function parmi<T extends string>(nom: string, brut: unknown, valeurs: readonly T[]): T | undefined {
  if (brut === undefined || brut === '') return undefined;
  if (!valeurs.includes(brut as T)) throw new ErreurMetier('VALIDATION', { champ: nom });
  return brut as T;
}

@Controller('admin/utilisateurs')
export class AdminController {
  constructor(private readonly comptes: ComptesService) {}

  @Get()
  lister(
    @Headers('x-utilisateur-id') id: string | undefined,
    @Headers('x-roles') roles: string | undefined,
    @Query() q: Record<string, unknown>,
  ) {
    const qui = identite(id, roles);
    const recherche = typeof q.q === 'string' ? q.q.trim().slice(0, 100) : undefined;
    const role = parmi('role', q.role, ROLES);
    const statut = parmi('statut', q.statut, STATUTS);
    return this.comptes.listerAdmin(
      qui.roles,
      {
        ...(role ? { role } : {}),
        ...(statut ? { statut } : {}),
        ...(recherche ? { q: recherche } : {}),
      },
      entier('page', q.page, 1, 100_000),
      entier('taillePage', q.taillePage, 20, 50),
    );
  }

  @Post(':utilisateurId/statut')
  @HttpCode(200)
  changerStatut(
    @Headers('x-utilisateur-id') id: string | undefined,
    @Headers('x-roles') roles: string | undefined,
    @Param('utilisateurId') cible: string,
    @Body() corps: unknown,
  ) {
    const qui = identite(id, roles);
    if (!UUID.test(cible)) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    const c = v.corpsObjet(corps);
    const statut = parmi('statut', c.statut, STATUTS);
    if (!statut) throw new ErreurMetier('VALIDATION', { champ: 'statut' });
    const motif =
      typeof c.motif === 'string' && c.motif.trim() ? c.motif.trim().slice(0, 300) : undefined;
    return this.comptes.changerStatutAdmin(qui, cible.toLowerCase(), statut, motif);
  }

  @Post(':utilisateurId/roles')
  @HttpCode(200)
  changerRoles(
    @Headers('x-utilisateur-id') id: string | undefined,
    @Headers('x-roles') roles: string | undefined,
    @Param('utilisateurId') cible: string,
    @Body() corps: unknown,
  ) {
    const qui = identite(id, roles);
    if (!UUID.test(cible)) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    const c = v.corpsObjet(corps);
    if (!Array.isArray(c.roles) || c.roles.length === 0 || c.roles.length > ROLES.length)
      throw new ErreurMetier('VALIDATION', { champ: 'roles' });
    const choisis = [...new Set(c.roles.map((r) => parmi('roles', r, ROLES)))];
    if (choisis.some((r) => !r)) throw new ErreurMetier('VALIDATION', { champ: 'roles' });
    // Ordre stable, celui de la liste des rôles.
    const ordonnes = ROLES.filter((r) => choisis.includes(r));
    return this.comptes.changerRolesAdmin(qui, cible.toLowerCase(), ordonnes);
  }
}
