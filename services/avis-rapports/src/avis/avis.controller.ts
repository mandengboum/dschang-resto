import { Body, Controller, Get, HttpCode, Param, Post, Put, Query, Req } from '@nestjs/common';
import type { StatutAvis } from '@resto/contracts';
import type { Request } from 'express';
import { ErreurMetier } from '../http/erreurs.js';
import { exigerIdentite } from '../http/identite.js';
import { estUuid, Verificateur } from '../http/validation.js';
import { AvisService } from './avis.service.js';

const STATUTS: readonly StatutAvis[] = ['publie', 'masque'];
const correlation = (req: Request) => req.header('x-request-id') ?? undefined;
const corpsObjet = (b: unknown) => (b && typeof b === 'object' ? b : {}) as Record<string, unknown>;

function avisId(id: string): string {
  if (!estUuid(id)) throw new ErreurMetier('AVIS_INTROUVABLE');
  return id.toLowerCase();
}
function restaurantId(id: string): string {
  if (!estUuid(id)) throw new ErreurMetier('RESTAURANT_INTROUVABLE');
  return id.toLowerCase();
}

@Controller()
export class AvisController {
  constructor(private readonly avis: AvisService) {}

  /** Route publique : avis publiés, plus récents d'abord, avec moyenne et répartition. */
  @Get('restaurants/:restaurantId/avis')
  lister(@Param('restaurantId') id: string, @Query() q: Record<string, unknown>) {
    const v = new Verificateur();
    const page = q.page === undefined ? 1 : v.entier('page', q.page, 1, 1_000_000);
    const taillePage =
      q.taillePage === undefined ? 20 : v.entier('taillePage', q.taillePage, 1, 50);
    v.verifier();
    return this.avis.lister(restaurantId(id), page, taillePage);
  }

  @Post('restaurants/:restaurantId/avis')
  @HttpCode(201)
  publier(@Param('restaurantId') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const corps = corpsObjet(b);
    const v = new Verificateur();
    const note = v.entier('note', corps.note, 1, 5);
    const commentaire = v.texteOptionnel('commentaire', corps.commentaire, 1000);
    v.verifier();
    return this.avis.publier(
      identite,
      restaurantId(id),
      { note, ...(commentaire ? { commentaire } : {}) },
      correlation(req),
    );
  }

  @Put('avis/:avisId/reponse')
  repondre(@Param('avisId') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const texte = v.texte('texte', corpsObjet(b).texte, 1000);
    v.verifier();
    return this.avis.repondre(identite, avisId(id), texte, correlation(req));
  }

  @Get('admin/avis')
  listerAdmin(@Query() q: Record<string, unknown>, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const statut = q.statut === undefined ? undefined : v.parmi('statut', q.statut, STATUTS);
    const resto = q.restaurantId === undefined ? undefined : v.uuid('restaurantId', q.restaurantId);
    v.verifier();
    return this.avis.listerAdmin(identite, {
      ...(statut ? { statut } : {}),
      ...(resto ? { restaurantId: resto } : {}),
    });
  }

  @Post('admin/avis/:avisId/moderation')
  @HttpCode(200)
  moderer(@Param('avisId') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const corps = corpsObjet(b);
    const v = new Verificateur();
    const statut = v.parmi('statut', corps.statut, STATUTS);
    const motif = v.texteOptionnel('motif', corps.motif, 500);
    v.verifier();
    return this.avis.moderer(identite, avisId(id), statut, motif, correlation(req));
  }
}
