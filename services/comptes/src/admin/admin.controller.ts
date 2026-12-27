import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  HttpCode,
  Inject,
  Param,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { LIMITES } from '../config.js';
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

/** Rôles demandés, sans doublon, dans l'ordre stable de `ROLES`. */
function lireRoles(c: v.Corps): Role[] {
  if (!Array.isArray(c.roles) || c.roles.length === 0 || c.roles.length > ROLES.length)
    throw new ErreurMetier('VALIDATION', { champ: 'roles' });
  const choisis = [...new Set(c.roles.map((r) => parmi('roles', r, ROLES)))];
  if (choisis.some((r) => !r)) throw new ErreurMetier('VALIDATION', { champ: 'roles' });
  return ROLES.filter((r) => choisis.includes(r));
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

  @Post()
  creer(
    @Headers('x-utilisateur-id') id: string | undefined,
    @Headers('x-roles') roles: string | undefined,
    @Headers('x-request-id') rid: string | undefined,
    @Body() corps: unknown,
  ) {
    const qui = identite(id, roles);
    const c = v.corpsObjet(corps);
    const telephone = v.telephoneEffacable(c);
    const email = v.emailEffacable(c);
    return this.comptes.creerAdmin(
      qui,
      {
        nom: v.texte(c, 'nom', 100),
        roles: lireRoles(c),
        ...(telephone && { telephone }),
        ...(email && { email }),
        ...(c.motDePasse !== undefined && {
          motDePasse: v.motDePasse(c, LIMITES.LONGUEUR_MOT_DE_PASSE),
        }),
      },
      { langue: v.langueFacultative(c) ?? 'fr', ...(rid && { correlationId: rid }) },
    );
  }

  @Patch(':utilisateurId')
  modifier(
    @Headers('x-utilisateur-id') id: string | undefined,
    @Headers('x-roles') roles: string | undefined,
    @Param('utilisateurId') cible: string,
    @Body() corps: unknown,
  ) {
    const qui = identite(id, roles);
    if (!UUID.test(cible)) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    const c = v.corpsObjet(corps);
    return this.comptes.modifierAdmin(qui, cible.toLowerCase(), {
      nom: v.texteFacultatif(c, 'nom', 100),
      langue: v.langueFacultative(c),
      telephone: v.telephoneEffacable(c),
      email: v.emailEffacable(c),
    });
  }

  /** Suppression définitive : les données personnelles sont effacées dans chaque service. */
  @Delete(':utilisateurId')
  @HttpCode(204)
  async supprimer(
    @Headers('x-utilisateur-id') id: string | undefined,
    @Headers('x-roles') roles: string | undefined,
    @Headers('x-request-id') rid: string | undefined,
    @Param('utilisateurId') cible: string,
  ) {
    const qui = identite(id, roles);
    if (!UUID.test(cible)) throw new ErreurMetier('UTILISATEUR_INTROUVABLE');
    await this.comptes.supprimerAdmin(qui, cible.toLowerCase(), rid);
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
    return this.comptes.changerRolesAdmin(qui, cible.toLowerCase(), lireRoles(v.corpsObjet(corps)));
  }
}
