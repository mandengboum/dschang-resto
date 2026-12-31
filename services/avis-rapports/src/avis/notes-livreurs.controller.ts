import { Body, Controller, Get, HttpCode, Param, Post, Put, Query, Req } from '@nestjs/common';
import type { Request } from 'express';
import { exigerIdentite } from '../http/identite.js';
import {
  corpsObjet,
  correlation,
  idOu404,
  saisieModeration,
  STATUTS_MODERATION,
  Verificateur,
} from '../http/validation.js';
import { NOTE_SANS_EXPLICATION, NotesLivreursService } from './notes-livreurs.service.js';

const IDS_MAX = 100;

@Controller()
export class NotesLivreursController {
  constructor(private readonly notes: NotesLivreursService) {}

  @Put('courses/:courseId/note')
  noter(@Param('courseId') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const corps = corpsObjet(b);
    const v = new Verificateur();
    const note = v.entier('note', corps.note, 1, 5);
    const commentaire = v.texteOptionnel('commentaire', corps.commentaire, 500);
    if (note < NOTE_SANS_EXPLICATION && !commentaire)
      v.invalide('commentaire', 'explication requise pour une note basse');
    v.verifier();
    return this.notes.noter(
      identite,
      idOu404(id, 'COURSE_INTROUVABLE'),
      { note, ...(commentaire ? { commentaire } : {}) },
      correlation(req),
    );
  }

  @Get('livreurs/moi/notes')
  lesMiennes(@Req() req: Request) {
    return this.notes.lesMiennes(exigerIdentite(req));
  }

  @Get('notes-livreurs')
  moyennes(@Query('ids') ids: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const liste = String(ids ?? '')
      .split(',')
      .filter(Boolean);
    if (liste.length > IDS_MAX) v.invalide('ids', `${IDS_MAX} livreurs au plus`);
    const uuids = liste.map((id) => v.uuid('ids', id));
    v.verifier();
    return this.notes.moyennes(identite, uuids);
  }

  @Get('restaurants/:restaurantId/notes-livreurs')
  duRestaurant(@Param('restaurantId') id: string, @Req() req: Request) {
    return this.notes.duRestaurant(exigerIdentite(req), idOu404(id, 'RESTAURANT_INTROUVABLE'));
  }

  @Get('admin/notes-livreurs')
  listerAdmin(@Query() q: Record<string, unknown>, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    const statut =
      q.statut === undefined ? undefined : v.parmi('statut', q.statut, STATUTS_MODERATION);
    v.verifier();
    return this.notes.listerAdmin(identite, {
      ...(statut ? { statut } : {}),
      signales: q.signales === 'true',
    });
  }

  @Post('admin/notes-livreurs/:id/moderation')
  @HttpCode(200)
  moderer(@Param('id') id: string, @Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const { statut, motif } = saisieModeration(b);
    return this.notes.moderer(
      identite,
      idOu404(id, 'NOTE_INTROUVABLE'),
      statut,
      motif,
      correlation(req),
    );
  }
}
