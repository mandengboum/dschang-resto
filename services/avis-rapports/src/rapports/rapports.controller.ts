import { Controller, Get, Inject, Param, Query, Req, Res } from '@nestjs/common';
import type { Request, Response } from 'express';
import { lirePeriode, type Periode } from '../domaine/periode.js';
import { ErreurMetier, langueDe } from '../http/erreurs.js';
import { estAdmin, exigerIdentite, exigerRole, type Identite } from '../http/identite.js';
import { estUuid } from '../http/validation.js';
import { SOURCES, type SourcesExternes } from '../sources/sources.js';
import { genererRapportPdf } from './pdf.js';
import { CalculStatistiques } from './statistiques.js';

function restaurantId(id: string): string {
  if (!estUuid(id)) throw new ErreurMetier('RESTAURANT_INTROUVABLE');
  return id;
}

const envoyerPdf = (res: Response, pdf: Buffer, nom: string) => {
  res
    .status(200)
    .set({
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="${nom}"`,
      'Content-Length': String(pdf.length),
    })
    .end(pdf);
};

@Controller()
export class RapportsController {
  constructor(
    private readonly calcul: CalculStatistiques,
    @Inject(SOURCES) private readonly sources: SourcesExternes,
  ) {}

  /** Restaurateur propriétaire ou admin (403 `ROLE_REQUIS`, 403 `NON_PROPRIETAIRE`). */
  private async exigerAcces(identite: Identite, id: string): Promise<void> {
    exigerRole(identite, 'restaurateur', 'admin');
    if (estAdmin(identite)) return;
    if (!(await this.sources.estProprietaire(id, identite.utilisateurId))) {
      throw new ErreurMetier('NON_PROPRIETAIRE');
    }
  }

  @Get('restaurants/:restaurantId/statistiques')
  async statistiquesRestaurant(
    @Param('restaurantId') brut: string,
    @Query() q: Record<string, unknown>,
    @Req() req: Request,
  ) {
    const identite = exigerIdentite(req);
    const id = restaurantId(brut);
    const periode = lirePeriode(q.du, q.au);
    await this.exigerAcces(identite, id);
    return this.calcul.calculer(periode, id);
  }

  @Get('restaurants/:restaurantId/rapport.pdf')
  async rapportRestaurant(
    @Param('restaurantId') brut: string,
    @Query() q: Record<string, unknown>,
    @Req() req: Request,
    @Res() res: Response,
  ) {
    const identite = exigerIdentite(req);
    const id = restaurantId(brut);
    const periode = lirePeriode(q.du, q.au);
    exigerRole(identite, 'restaurateur', 'admin');
    // Le résumé donne l'en-tête et le propriétaire : une seule requête à Restaurants.
    const resume = await this.sources.resumeRestaurant(id);
    if (!resume) throw new ErreurMetier('RESTAURANT_INTROUVABLE');
    if (!estAdmin(identite) && resume.proprietaireId !== identite.utilisateurId) {
      throw new ErreurMetier('NON_PROPRIETAIRE');
    }
    const pdf = await this.genererPdf(periode, id, req, {
      nom: resume.nom,
      quartier: resume.quartier,
    });
    envoyerPdf(res, pdf, `rapport-${periode.du}-${periode.au}.pdf`);
  }

  @Get('admin/statistiques')
  statistiquesGlobales(@Query() q: Record<string, unknown>, @Req() req: Request) {
    const identite = exigerIdentite(req);
    const periode = lirePeriode(q.du, q.au);
    exigerRole(identite, 'admin');
    return this.calcul.calculer(periode, null);
  }

  @Get('admin/rapport.pdf')
  async rapportGlobal(
    @Query() q: Record<string, unknown>,
    @Req() req: Request,
    @Res() res: Response,
  ) {
    const identite = exigerIdentite(req);
    const periode = lirePeriode(q.du, q.au);
    exigerRole(identite, 'admin');
    const pdf = await this.genererPdf(periode, null, req);
    envoyerPdf(res, pdf, `rapport-global-${periode.du}-${periode.au}.pdf`);
  }

  private async genererPdf(
    periode: Periode,
    id: string | null,
    req: Request,
    restaurant?: { nom: string; quartier: string },
  ): Promise<Buffer> {
    const stats = await this.calcul.calculer(periode, id);
    return genererRapportPdf(
      stats,
      { ...(restaurant ? { restaurant } : {}), genereLe: new Date() },
      langueDe(req.header('accept-language')),
    );
  }
}
