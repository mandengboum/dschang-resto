import { Body, Controller, Delete, Get, HttpCode, Param, Post, Query, Req } from '@nestjs/common';
import type { Request } from 'express';
import { exigerIdentite } from '../http/identite.js';
import { Verificateur } from '../http/validation.js';
import { DepotNotifications } from './depot.js';

const PLATEFORMES = ['android', 'ios', 'web'] as const;

@Controller()
export class NotificationsController {
  constructor(private readonly depot: DepotNotifications) {}

  /** Retient aussi les rôles reçus de la passerelle, pour le ciblage des annonces. */
  private async identifier(req: Request) {
    const identite = exigerIdentite(req);
    if (identite.roles.length > 0) {
      await this.depot.noterUtilisateur(
        this.depot.base.acces,
        identite.utilisateurId,
        identite.roles,
      );
    }
    return identite;
  }

  @Post('appareils')
  @HttpCode(204)
  async enregistrerAppareil(@Req() req: Request, @Body() corps: Record<string, unknown> = {}) {
    const identite = await this.identifier(req);
    const v = new Verificateur();
    const jeton = v.texte('jetonFcm', corps.jetonFcm, 4096);
    const plateforme = v.parmi('plateforme', corps.plateforme, PLATEFORMES);
    v.verifier();
    await this.depot.enregistrerAppareil(identite.utilisateurId, jeton, plateforme);
  }

  @Delete('appareils/:jetonFcm')
  @HttpCode(204)
  async oublierAppareil(@Req() req: Request, @Param('jetonFcm') jeton: string) {
    const identite = exigerIdentite(req);
    await this.depot.oublierAppareil(identite.utilisateurId, jeton);
  }

  @Get('notifications')
  async lister(
    @Req() req: Request,
    @Query('page') page?: string,
    @Query('taillePage') taillePage?: string,
  ) {
    const identite = await this.identifier(req);
    const v = new Verificateur();
    const p = page === undefined ? 1 : v.entier('page', page, 1, 1_000_000);
    const t = taillePage === undefined ? 20 : v.entier('taillePage', taillePage, 1, 50);
    v.verifier();
    const r = await this.depot.lister(identite.utilisateurId, p, t);
    return { elements: r.elements, page: p, taillePage: t, total: r.total, nonLues: r.nonLues };
  }

  @Post('notifications/lues')
  @HttpCode(204)
  async marquerLues(@Req() req: Request, @Body() corps: Record<string, unknown> = {}) {
    const identite = exigerIdentite(req);
    const v = new Verificateur();
    let ids: string[] | undefined;
    if (corps?.ids !== undefined) {
      if (!Array.isArray(corps.ids) || corps.ids.length > 500) {
        v.invalide('ids', 'tableau de 500 uuid au plus attendu');
      } else {
        ids = corps.ids.map((id, i) => v.uuid(`ids[${i}]`, id));
      }
    }
    v.verifier();
    await this.depot.marquerLues(identite.utilisateurId, ids);
  }
}
