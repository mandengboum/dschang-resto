import { Body, Controller, Get, HttpCode, Param, Post, Put, Query, Req } from '@nestjs/common';
import type { Request } from 'express';
import { exigerIdentite, lireIdentite } from '../http/identite.js';
import {
  corpsObjet,
  correlation,
  idOu404,
  saisieModeration,
  STATUTS_MODERATION,
  Verificateur,
} from '../http/validation.js';
import { AvisService } from './avis.service.js';

const avisId = (id: string) => idOu404(id, 'AVIS_INTROUVABLE');
const restaurantId = (id: string) => idOu404(id, 'RESTAURANT_INTROUVABLE');

@Controller()
export class AvisController {
  constructor(private readonly avis: AvisService) {}

  /** Route publique : avis publiés, plus récents d'abord, avec moyenne et répartition. */
  @Get('restaurants/:restaurantId/avis')
  lister(
    @Param('restaurantId') id: string,
    @Query() q: Record<string, unknown>,
    @Req() req: Request,
  ) {
    const v = new Verificateur();
    const { page, taillePage } = v.pagination(q);
    v.verifier();
    return this.avis.lister(restaurantId(id), page, taillePage, lireIdentite(req));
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
    const statut =
      q.statut === undefined ? undefined : v.parmi('statut', q.statut, STATUTS_MODERATION);
    const resto = q.restaurantId === undefined ? undefined : v.uuid('restaurantId', q.restaurantId);
    v.verifier();
    return this.avis.listerAdmin(identite, {
      ...(statut ? { statut } : {}),
      ...(resto ? { restaurantId: resto } : {}),
      signales: q.signales === 'true',
    });
  }

  @Post('admin/avis/:avisId/moderation')
  @HttpCode(200)
  moderer(@Param('avisId') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const { statut, motif } = saisieModeration(b);
    return this.avis.moderer(identite, avisId(id), statut, motif, correlation(req));
  }
}
