import { Controller, Get, Inject, Logger, Param, Req, Res } from '@nestjs/common';
import type { Request, Response } from 'express';
import type { Evenement } from '@resto/contracts';
import { identifier } from '../auth/identifier.js';
import {
  VERIFICATEUR_JETON,
  type Identite,
  type VerificateurJeton,
} from '../auth/verificateur-jeton.js';
import { SOURCE_COMMANDES, type FluxSuivi, type SourceCommandes } from './source-commandes.js';

const BATTEMENT_MS = Number(process.env.SSE_BATTEMENT_MS ?? 20_000);

function erreur(res: Response, statut: number, code: string, message: string) {
  res.status(statut).json({ code, message });
}

// Flux temps réel (Server-Sent Events) servis par la passerelle depuis NATS JetStream.
// Commandes : à chaque événement commandes.commande.*, la commande est relue par
// `commandes.commande.lire` puis envoyée en `event: commande`.
// Courses : à chaque `livraisons.course.statut_change` ou `plat_remis`, la course est relue par
// `livraisons.course.lire` puis envoyée en `event: course`.
// L'`id` SSE est la séquence JetStream : avec `Last-Event-ID`, le client reprend où il en était.
@Controller()
export class FluxController {
  private readonly logger = new Logger('Flux');

  constructor(
    @Inject(VERIFICATEUR_JETON) private readonly verificateur: VerificateurJeton,
    @Inject(SOURCE_COMMANDES) private readonly source: SourceCommandes,
  ) {}

  @Get('restaurants/:restaurantId/commandes/flux')
  async fluxRestaurant(
    @Param('restaurantId') restaurantId: string,
    @Req() req: Request,
    @Res() res: Response,
  ) {
    const id = await this.authentifier(req, res);
    if (!id) return;
    try {
      if (
        !id.roles.includes('admin') &&
        !(await this.source.estProprietaire(restaurantId, id.utilisateurId))
      ) {
        return erreur(res, 403, 'NON_PROPRIETAIRE', "Ce restaurant n'est pas le vôtre.");
      }
    } catch {
      return erreur(res, 503, 'SERVICE_INDISPONIBLE', 'Service momentanément indisponible.');
    }
    await this.diffuser(req, res, 'COMMANDES', 'commande', (e) => {
      const d = e.donnees as { restaurantId?: string; commandeId?: string };
      return d.restaurantId === restaurantId && d.commandeId
        ? () => this.source.lire(d.commandeId!)
        : undefined;
    });
  }

  @Get('commandes/:commandeId/flux')
  async fluxCommande(
    @Param('commandeId') commandeId: string,
    @Req() req: Request,
    @Res() res: Response,
  ) {
    const id = await this.authentifier(req, res);
    if (!id) return;
    try {
      const commande = await this.source.lire(commandeId);
      if (!commande) return erreur(res, 404, 'COMMANDE_INTROUVABLE', 'Commande introuvable.');
      const autorise =
        id.roles.includes('admin') ||
        commande.clientId === id.utilisateurId ||
        (await this.source.estProprietaire(String(commande.restaurantId), id.utilisateurId));
      if (!autorise)
        return erreur(res, 403, 'NON_PROPRIETAIRE', "Cette commande n'est pas la vôtre.");
    } catch {
      return erreur(res, 503, 'SERVICE_INDISPONIBLE', 'Service momentanément indisponible.');
    }
    await this.diffuser(req, res, 'COMMANDES', 'commande', (e) =>
      (e.donnees as { commandeId?: string }).commandeId === commandeId
        ? () => this.source.lire(commandeId)
        : undefined,
    );
  }

  @Get('courses/:courseId/flux')
  async fluxCourse(@Param('courseId') courseId: string, @Req() req: Request, @Res() res: Response) {
    const id = await this.authentifier(req, res);
    if (!id) return;
    try {
      const course = await this.source.lireCourse(courseId);
      if (!course) return erreur(res, 404, 'COURSE_INTROUVABLE', 'Course introuvable.');
      // Livreur de la course, client de la commande, restaurateur propriétaire ou admin.
      const autorise =
        id.roles.includes('admin') ||
        course.livreurId === id.utilisateurId ||
        (await this.source.lire(String(course.commandeId)))?.clientId === id.utilisateurId ||
        (await this.source.estProprietaire(String(course.restaurantId), id.utilisateurId));
      if (!autorise)
        return erreur(res, 403, 'NON_PROPRIETAIRE', "Cette course n'est pas la vôtre.");
    } catch {
      return erreur(res, 503, 'SERVICE_INDISPONIBLE', 'Service momentanément indisponible.');
    }
    await this.diffuser(req, res, 'LIVRAISONS', 'course', (e) =>
      (e.sujet === 'livraisons.course.statut_change' ||
        e.sujet === 'livraisons.course.plat_remis') &&
      (e.donnees as { courseId?: string }).courseId === courseId
        ? () => this.source.lireCourse(courseId)
        : undefined,
    );
  }

  private async authentifier(req: Request, res: Response): Promise<Identite | undefined> {
    const id = await identifier(req, this.verificateur);
    if (id === undefined) erreur(res, 401, 'AUTHENTIFICATION_REQUISE', 'Authentification requise.');
    else if (id === null) erreur(res, 401, 'JETON_INVALIDE', 'Jeton invalide ou expiré.');
    return id ?? undefined;
  }

  /**
   * `relire` renvoie, pour un événement à garder, la fonction qui relit l'objet complet ;
   * `undefined` pour un événement qui ne concerne pas ce flux.
   */
  private async diffuser(
    req: Request,
    res: Response,
    flux: FluxSuivi,
    nomEvenement: string,
    relire: (e: Evenement) => (() => Promise<Record<string, unknown> | null>) | undefined,
  ) {
    const dernier = Number(req.headers['last-event-id']);
    const depuis = Number.isInteger(dernier) && dernier > 0 ? dernier + 1 : undefined;

    let arreter: () => Promise<void>;
    // Les événements sont traités l'un après l'autre pour garder l'ordre des statuts.
    let file = Promise.resolve();
    try {
      arreter = await this.source.suivre(flux, depuis, (sequence, evenement) => {
        const lire = relire(evenement);
        if (!lire) return;
        file = file.then(async () => {
          try {
            const objet = await lire();
            if (objet && !res.writableEnded) {
              res.write(
                `id: ${sequence}\nevent: ${nomEvenement}\ndata: ${JSON.stringify(objet)}\n\n`,
              );
            }
          } catch (e) {
            this.logger.warn(
              `Relecture après ${evenement.sujet} impossible : ${(e as Error).message}`,
            );
          }
        });
      });
    } catch {
      return erreur(res, 503, 'SERVICE_INDISPONIBLE', 'Service momentanément indisponible.');
    }

    res.status(200);
    res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
    res.setHeader('Cache-Control', 'no-cache, no-transform');
    res.setHeader('Connection', 'keep-alive');
    res.setHeader('X-Accel-Buffering', 'no');
    res.flushHeaders();
    res.write(': connecte\n\n');

    const battement = setInterval(() => res.write(': ping\n\n'), BATTEMENT_MS);
    req.on('close', () => {
      clearInterval(battement);
      void arreter();
    });
  }
}
