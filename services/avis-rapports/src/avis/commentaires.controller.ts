import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  Post,
  Put,
  Query,
  Req,
} from '@nestjs/common';
import { CIBLES_COMMENTAIRE } from '@resto/contracts';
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
import { CommentairesService } from './commentaires.service.js';

const TEXTE_MAX = 1000;
const idCommentaire = (id: string) => idOu404(id, 'COMMENTAIRE_INTROUVABLE');
const idRestaurant = (id: string) => idOu404(id, 'RESTAURANT_INTROUVABLE');

@Controller()
export class CommentairesController {
  constructor(private readonly commentaires: CommentairesService) {}

  /** Route publique ; avec un jeton, la réponse dit aussi ce que le lecteur aime et s'il peut commenter. */
  @Get('restaurants/:restaurantId/commentaires')
  lister(
    @Param('restaurantId') id: string,
    @Query() q: Record<string, unknown>,
    @Req() req: Request,
  ) {
    const v = new Verificateur();
    const { page, taillePage } = v.pagination(q);
    const cible = q.cible === undefined ? undefined : v.parmi('cible', q.cible, CIBLES_COMMENTAIRE);
    const platId = q.platId === undefined ? undefined : v.uuid('platId', q.platId);
    v.verifier();
    return this.commentaires.lister(
      idRestaurant(id),
      { ...(cible ? { cible } : {}), ...(platId ? { platId } : {}) },
      page,
      taillePage,
      lireIdentite(req),
    );
  }

  @Post('restaurants/:restaurantId/commentaires')
  @HttpCode(201)
  publier(@Param('restaurantId') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const corps = corpsObjet(b);
    const v = new Verificateur();
    const texte = v.texte('texte', corps.texte, TEXTE_MAX);
    if (corps.parentId !== undefined) {
      const parentId = v.uuid('parentId', corps.parentId);
      v.verifier();
      return this.commentaires.publier(
        identite,
        idRestaurant(id),
        { texte, parentId },
        correlation(req),
      );
    }
    const cible = v.parmi('cible', corps.cible, CIBLES_COMMENTAIRE);
    const platId = cible === 'plat' ? v.uuid('platId', corps.platId) : undefined;
    v.verifier();
    return this.commentaires.publier(
      identite,
      idRestaurant(id),
      { texte, cible, ...(platId ? { platId } : {}) },
      correlation(req),
    );
  }

  @Put('commentaires/:id')
  corriger(@Param('id') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const texte = v.texte('texte', corpsObjet(b).texte, TEXTE_MAX);
    v.verifier();
    return this.commentaires.corriger(identite, idCommentaire(id), texte);
  }

  @Delete('commentaires/:id')
  @HttpCode(204)
  supprimer(@Param('id') id: string, @Req() req: Request) {
    return this.commentaires.supprimer(exigerIdentite(req), idCommentaire(id));
  }

  @Put('commentaires/:id/jaime')
  @HttpCode(204)
  aimer(@Param('id') id: string, @Req() req: Request) {
    return this.commentaires.aimer(exigerIdentite(req), idCommentaire(id), true);
  }

  @Delete('commentaires/:id/jaime')
  @HttpCode(204)
  nePlusAimer(@Param('id') id: string, @Req() req: Request) {
    return this.commentaires.aimer(exigerIdentite(req), idCommentaire(id), false);
  }

  @Get('admin/commentaires')
  listerAdmin(@Query() q: Record<string, unknown>, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const statut =
      q.statut === undefined ? undefined : v.parmi('statut', q.statut, STATUTS_MODERATION);
    v.verifier();
    return this.commentaires.listerAdmin(identite, {
      ...(statut ? { statut } : {}),
      signales: q.signales === 'true',
    });
  }

  @Post('admin/commentaires/:id/moderation')
  @HttpCode(200)
  moderer(@Param('id') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const { statut, motif } = saisieModeration(b);
    return this.commentaires.moderer(identite, idCommentaire(id), statut, motif, correlation(req));
  }
}
