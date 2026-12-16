import { Controller, Get, HttpCode, Inject, Param, Post, Req, Res } from '@nestjs/common';
import type { Request, Response } from 'express';
import { createHash } from 'node:crypto';
import { versApi } from '../domaine/modele.js';
import { ErreurMetier, FiltreErreurs } from '../erreurs.js';
import type { PaiementsService } from '../paiements.service.js';
import type { MagasinIdempotence } from '../ports.js';
import { identite } from './identite.js';
import { MAGASIN_IDEMPOTENCE, SERVICE_PAIEMENTS } from './jetons.js';
import { FORMAT_UUID, lireSaisie } from './validation.js';

@Controller('paiements')
export class PaiementsController {
  constructor(
    @Inject(SERVICE_PAIEMENTS) private readonly service: PaiementsService,
    @Inject(MAGASIN_IDEMPOTENCE) private readonly idempotence: MagasinIdempotence,
  ) {}

  /**
   * POST /paiements : 202 + Paiement `en_attente`. Exige `Idempotency-Key` ;
   * la réponse (succès ou erreur métier) est rejouée pendant 24 h pour la même clé.
   */
  @Post()
  async initier(@Req() req: Request, @Res() res: Response) {
    const { utilisateurId, roles } = identite(req);
    if (!roles.includes('client')) throw new ErreurMetier('ROLE_REQUIS');
    const cleBrute = req.headers['idempotency-key'];
    if (typeof cleBrute !== 'string' || !FORMAT_UUID.test(cleBrute))
      throw new ErreurMetier('IDEMPOTENCY_KEY_REQUISE');
    const saisie = lireSaisie(req.body);

    const cle = `paiements:${utilisateurId}:${cleBrute.toLowerCase()}`;
    const empreinte = createHash('sha256').update(JSON.stringify(saisie)).digest('hex');
    const reservation = await this.idempotence.reserver(cle, empreinte);
    if (reservation.etat === 'conflit') throw new ErreurMetier('IDEMPOTENCE_CONFLIT');
    if (reservation.etat === 'rejeu') {
      res.status(reservation.reponse.statut).json(reservation.reponse.corps);
      return;
    }

    try {
      const p = await this.service.initier(utilisateurId, saisie, requestId(req));
      const corps = versApi(p);
      await this.idempotence.enregistrer(cle, empreinte, { statut: 202, corps });
      res.status(202).json(corps);
    } catch (e) {
      // Une erreur métier (4xx) est définitive et rejouée ; une panne (5xx) libère la clé pour réessayer.
      if (e instanceof ErreurMetier && e.statut < 500) {
        const corps = corpsErreur(e, req);
        await this.idempotence.enregistrer(cle, empreinte, { statut: e.statut, corps });
      } else {
        await this.idempotence.liberer(cle);
      }
      throw e;
    }
  }

  @Get(':paiementId')
  async lire(@Param('paiementId') id: string, @Req() req: Request) {
    const { utilisateurId, roles } = identite(req);
    if (!FORMAT_UUID.test(id)) throw new ErreurMetier('PAIEMENT_INTROUVABLE');
    return versApi(await this.service.lire(id.toLowerCase(), utilisateurId, roles));
  }

  /** Rappel d'un agrégateur, sans jeton : la signature fait foi. Toujours 200 si elle est valide. */
  @Post('notifications/:agregateur')
  @HttpCode(200)
  async notification(@Param('agregateur') agregateur: string, @Req() req: Request) {
    const brut = (req as Request & { rawBody?: Buffer }).rawBody ?? Buffer.alloc(0);
    await this.service.notifier(agregateur, brut, req.headers);
    return { recu: true };
  }
}

function requestId(req: Request): string | undefined {
  const v = req.headers['x-request-id'];
  return typeof v === 'string' ? v : undefined;
}

function corpsErreur(e: ErreurMetier, req: Request) {
  const l = String(req.headers['accept-language'] ?? '')
    .toLowerCase()
    .startsWith('en')
    ? 'en'
    : 'fr';
  return FiltreErreurs.corps(e, l);
}
