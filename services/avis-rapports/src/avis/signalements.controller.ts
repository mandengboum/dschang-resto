import { Body, Controller, HttpCode, Post, Req } from '@nestjs/common';
import { MOTIFS_SIGNALEMENT, TYPES_CONTENU_AVIS } from '@resto/contracts';
import type { Request } from 'express';
import { exigerIdentite } from '../http/identite.js';
import { corpsObjet, correlation, Verificateur } from '../http/validation.js';
import { Signalements } from './signalements.js';

@Controller('signalements')
export class SignalementsController {
  constructor(private readonly signalements: Signalements) {}

  @Post()
  @HttpCode(204)
  signaler(@Body() b: unknown, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const corps = corpsObjet(b);
    const v = new Verificateur();
    const type = v.parmi('type', corps.type, TYPES_CONTENU_AVIS);
    const contenuId = v.uuid('contenuId', corps.contenuId);
    const motif = v.parmi('motif', corps.motif, MOTIFS_SIGNALEMENT);
    v.verifier();
    return this.signalements.signaler(identite, type, contenuId, motif, correlation(req));
  }
}
