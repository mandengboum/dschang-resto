import { Body, Controller, Get, Param, Post, Query, Req, Res } from '@nestjs/common';
import type { Request, Response } from 'express';
import { estStatut } from '../domaine/statuts.js';
import { ErreurMetier } from '../http/erreurs.js';
import { exigerIdentite } from '../http/identite.js';
import { estUuid, Verificateur } from '../http/validation.js';
import { Idempotence, rejouer } from '../idempotence/idempotence.js';
import { ReservationsService } from './reservations.service.js';

function idOuIntrouvable(id: string, code: 'RESTAURANT_INTROUVABLE' | 'RESERVATION_INTROUVABLE') {
  if (!estUuid(id)) throw new ErreurMetier(code);
  return id.toLowerCase();
}

const correlation = (req: Request) => req.header('x-request-id') ?? undefined;

@Controller()
export class ReservationsController {
  constructor(
    private readonly service: ReservationsService,
    private readonly idempotence: Idempotence,
  ) {}

  /** Route publique : créneaux d'une date ayant au moins `personnes` places restantes. */
  @Get('restaurants/:restaurantId/creneaux')
  creneaux(
    @Param('restaurantId') restaurantId: string,
    @Query('date') date: unknown,
    @Query('personnes') personnes: unknown,
  ) {
    idOuIntrouvable(restaurantId, 'RESTAURANT_INTROUVABLE');
    const v = new Verificateur();
    const d = v.date('date', date);
    const p = personnes === undefined ? 2 : v.entier('personnes', personnes, 1, 50);
    v.verifier();
    return this.service.listerCreneaux(restaurantId, d, p);
  }

  @Post('reservations')
  async reserver(
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
    @Body() corps: Record<string, unknown> | undefined,
  ) {
    const identite = exigerIdentite(req);
    const reponse = await this.idempotence.executer(
      identite.utilisateurId,
      req.header('idempotency-key'),
      corps ?? {},
      async () => {
        const c = corps ?? {};
        const v = new Verificateur();
        const demande = {
          restaurantId: v.uuid('restaurantId', c.restaurantId),
          date: v.date('date', c.date),
          heure: v.heure('heure', c.heure),
          personnes: v.entier('personnes', c.personnes, 1, 50),
          clientNom: v.texte('clientNom', c.clientNom, 100),
          clientTelephone: v.telephone('clientTelephone', c.clientTelephone),
          typeTableId: v.uuidOptionnel('typeTableId', c.typeTableId),
          note: v.texteOptionnel('note', c.note, 300),
        };
        v.verifier();
        const reservation = await this.service.reserver(identite, demande);
        return { statut: 201, corps: reservation };
      },
    );
    const finale = rejouer(reponse);
    res.status(finale.statut);
    return finale.corps;
  }

  @Get('reservations')
  mesReservations(@Req() req: Request) {
    return this.service.listerMesReservations(exigerIdentite(req));
  }

  @Post('reservations/:reservationId/statut')
  async changerStatut(
    @Req() req: Request,
    @Res({ passthrough: true }) res: Response,
    @Param('reservationId') reservationId: string,
    @Body() corps: Record<string, unknown> | undefined,
  ) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(reservationId, 'RESERVATION_INTROUVABLE');
    const statut = corps?.statut;
    if (!estStatut(statut)) {
      throw new ErreurMetier('VALIDATION', { champs: { statut: 'statut de réservation attendu' } });
    }
    const v = new Verificateur();
    const table = v.texteOptionnel('table', corps?.table, 30)?.trim();
    const message = v.texteOptionnel('message', corps?.message, 300)?.trim();
    v.verifier();
    res.status(200);
    return this.service.changerStatut(
      identite,
      reservationId,
      statut,
      { ...(table ? { table } : {}), ...(message ? { message } : {}) },
      correlation(req),
    );
  }

  @Get('restaurants/:restaurantId/reservations')
  reservationsDuRestaurant(
    @Req() req: Request,
    @Param('restaurantId') restaurantId: string,
    @Query('date') date: unknown,
  ) {
    const identite = exigerIdentite(req);
    idOuIntrouvable(restaurantId, 'RESTAURANT_INTROUVABLE');
    const v = new Verificateur();
    const d = date === undefined ? undefined : v.date('date', date);
    v.verifier();
    return this.service.listerReservationsRestaurant(identite, restaurantId, d);
  }
}
