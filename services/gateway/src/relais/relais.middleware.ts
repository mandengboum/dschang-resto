import { Inject, Injectable, Logger, NestMiddleware } from '@nestjs/common';
import type { NextFunction, Request, Response } from 'express';
import { randomUUID } from 'node:crypto';
import { Readable } from 'node:stream';
import { VERIFICATEUR_JETON, type VerificateurJeton } from '../auth/verificateur-jeton.js';
import { estPublique, FLUX_SSE, trouverService, urlService } from './routes.js';

const PREFIXE = '/api/v1';
// En-têtes que seul la passerelle a le droit de poser : ceux du client sont toujours retirés.
const EN_TETES_INTERNES = ['x-utilisateur-id', 'x-roles'];
const SAUT_PAR_SAUT = [
  'connection',
  'keep-alive',
  'transfer-encoding',
  'upgrade',
  'host',
  'content-length',
];
const DELAI_MS = Number(process.env.RELAIS_DELAI_MS ?? 10_000);

function erreur(res: Response, statut: number, code: string, message: string) {
  res.status(statut).json({ code, message });
}

@Injectable()
export class RelaisMiddleware implements NestMiddleware {
  private readonly logger = new Logger('Relais');

  constructor(@Inject(VERIFICATEUR_JETON) private readonly verificateur: VerificateurJeton) {}

  async use(req: Request, res: Response, next: NextFunction) {
    const url = new URL(req.originalUrl, 'http://passerelle');
    if (!url.pathname.startsWith(PREFIXE + '/')) return next();
    const chemin = url.pathname.slice(PREFIXE.length);

    const requestId = (req.headers['x-request-id'] as string) || randomUUID();
    res.setHeader('X-Request-Id', requestId);

    if (FLUX_SSE.some((m) => m.test(chemin))) return next(); // géré par la passerelle (SSE)

    const service = trouverService(chemin);
    if (!service) return erreur(res, 404, 'ROUTE_INCONNUE', 'Route inconnue.');

    const enTetes = new Headers();
    for (const [nom, valeur] of Object.entries(req.headers)) {
      if (valeur === undefined || SAUT_PAR_SAUT.includes(nom) || EN_TETES_INTERNES.includes(nom))
        continue;
      enTetes.set(nom, Array.isArray(valeur) ? valeur.join(', ') : valeur);
    }
    enTetes.set('x-request-id', requestId);

    const jeton = req.headers.authorization?.match(/^Bearer (.+)$/i)?.[1];
    if (jeton) {
      const identite = await this.verificateur.verifier(jeton);
      if (identite) {
        enTetes.set('x-utilisateur-id', identite.utilisateurId);
        enTetes.set('x-roles', identite.roles.join(','));
      } else if (!estPublique(req.method, chemin)) {
        return erreur(res, 401, 'JETON_INVALIDE', 'Jeton invalide ou expiré.');
      }
    } else if (!estPublique(req.method, chemin)) {
      return erreur(res, 401, 'AUTHENTIFICATION_REQUISE', 'Authentification requise.');
    }

    const cible = urlService(service) + chemin + url.search;
    const avecCorps = !['GET', 'HEAD'].includes(req.method);
    try {
      const reponse = await fetch(cible, {
        method: req.method,
        headers: enTetes,
        body: avecCorps ? (Readable.toWeb(req) as ReadableStream) : undefined,
        // @ts-expect-error option Node (undici) requise pour un corps en flux
        duplex: 'half',
        redirect: 'manual',
        signal: AbortSignal.timeout(DELAI_MS),
      });
      res.status(reponse.status);
      reponse.headers.forEach((valeur, nom) => {
        if (!SAUT_PAR_SAUT.includes(nom) && nom !== 'content-encoding') res.setHeader(nom, valeur);
      });
      if (!reponse.body) return res.end();
      Readable.fromWeb(reponse.body as never).pipe(res);
    } catch (e) {
      this.logger.warn(
        `${service} injoignable (${req.method} ${chemin}) : ${(e as Error).message}`,
      );
      if (!res.headersSent)
        erreur(res, 502, 'SERVICE_INDISPONIBLE', 'Service momentanément indisponible.');
    }
  }
}
