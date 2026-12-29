import { Inject, Injectable, Logger, NestMiddleware } from '@nestjs/common';
import type { NextFunction, Request, Response } from 'express';
import { randomUUID } from 'node:crypto';
import { Readable } from 'node:stream';
import { identifier } from '../auth/identifier.js';
import { LIMITES_AUTH, LIMITEUR, type Limiteur } from '../limite/limiteur.js';
import { VERIFICATEUR_JETON, type VerificateurJeton } from '../auth/verificateur-jeton.js';
import {
  estEnvoiFichier,
  estPublique,
  FLUX_SSE,
  PAS_ENCORE_SERVIES,
  refuseJetonPerime,
  trouverService,
  urlService,
} from './routes.js';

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
const delaiMs = () => Number(process.env.RELAIS_DELAI_MS ?? 10_000);
// 5 min : 20 Mo (vidéo) à 0,6 Mbit/s.
const delaiEnvoiMs = () => Number(process.env.RELAIS_DELAI_ENVOI_MS ?? 300_000);

function erreur(res: Response, statut: number, code: string, message: string) {
  res.status(statut).json({ code, message });
}

@Injectable()
export class RelaisMiddleware implements NestMiddleware {
  private readonly logger = new Logger('Relais');

  constructor(
    @Inject(VERIFICATEUR_JETON) private readonly verificateur: VerificateurJeton,
    @Inject(LIMITEUR) private readonly limiteur: Limiteur,
  ) {}

  /** Renvoie le délai d'attente en secondes si l'IP a dépassé une limite, sinon `undefined`. */
  private async depasse(req: Request, chemin: string): Promise<number | undefined> {
    for (const [i, l] of LIMITES_AUTH.entries()) {
      if (!l.motif.test(chemin)) continue;
      try {
        if ((await this.limiteur.compter(`${req.ip}:${i}`, l.fenetreSecondes)) > l.max)
          return l.fenetreSecondes;
      } catch (e) {
        this.logger.warn(`Limite de débit indisponible : ${(e as Error).message}`);
      }
    }
    return undefined;
  }

  async use(req: Request, res: Response, next: NextFunction) {
    const url = new URL(req.originalUrl, 'http://passerelle');
    if (!url.pathname.startsWith(PREFIXE + '/')) return next();
    const chemin = url.pathname.slice(PREFIXE.length);

    const requestId = (req.headers['x-request-id'] as string) || randomUUID();
    res.setHeader('X-Request-Id', requestId);

    if (FLUX_SSE.some((m) => m.test(chemin))) return next(); // géré par la passerelle (SSE)

    const attente = await this.depasse(req, chemin);
    if (attente) {
      res.setHeader('Retry-After', String(attente));
      return erreur(res, 429, 'TROP_DE_DEMANDES', 'Trop de demandes, réessayez plus tard.');
    }

    const service = PAS_ENCORE_SERVIES.some((m) => m.test(chemin))
      ? undefined
      : trouverService(chemin);
    if (!service) return erreur(res, 404, 'ROUTE_INCONNUE', 'Route inconnue.');

    const enTetes = new Headers();
    for (const [nom, valeur] of Object.entries(req.headers)) {
      if (valeur === undefined || SAUT_PAR_SAUT.includes(nom) || EN_TETES_INTERNES.includes(nom))
        continue;
      enTetes.set(nom, Array.isArray(valeur) ? valeur.join(', ') : valeur);
    }
    enTetes.set('x-request-id', requestId);

    const identite = await identifier(req, this.verificateur);
    if (identite) {
      enTetes.set('x-utilisateur-id', identite.utilisateurId);
      enTetes.set('x-roles', identite.roles.join(','));
    } else if (
      !estPublique(req.method, chemin) ||
      (identite === null && refuseJetonPerime(req.method, chemin))
    ) {
      return identite === null
        ? erreur(res, 401, 'JETON_INVALIDE', 'Jeton invalide ou expiré.')
        : erreur(res, 401, 'AUTHENTIFICATION_REQUISE', 'Authentification requise.');
    }

    const cible = urlService(service) + chemin + url.search;
    const avecCorps = !['GET', 'HEAD'].includes(req.method);
    // Le délai ne porte que sur l'arrivée des en-têtes : un flux SSE relayé peut durer longtemps.
    const annulation = new AbortController();
    const minuterie = setTimeout(
      () => annulation.abort(new Error('délai dépassé')),
      estEnvoiFichier(req.method, chemin) ? delaiEnvoiMs() : delaiMs(),
    );
    res.on('close', () => annulation.abort());
    try {
      const reponse = await fetch(cible, {
        method: req.method,
        headers: enTetes,
        body: avecCorps ? (Readable.toWeb(req) as ReadableStream) : undefined,
        // @ts-expect-error option Node (undici) requise pour un corps en flux
        duplex: 'half',
        redirect: 'manual',
        signal: annulation.signal,
      });
      clearTimeout(minuterie);
      res.status(reponse.status);
      reponse.headers.forEach((valeur, nom) => {
        if (!SAUT_PAR_SAUT.includes(nom) && nom !== 'content-encoding') res.setHeader(nom, valeur);
      });
      // Taille connue pour les vidéos lues par plages (exacte seulement sans compression).
      const taille = reponse.headers.get('content-length');
      if (taille && !reponse.headers.has('content-encoding'))
        res.setHeader('Content-Length', taille);
      if (!reponse.body) return res.end();
      if (reponse.headers.get('content-type')?.startsWith('text/event-stream')) res.flushHeaders();
      Readable.fromWeb(reponse.body as never)
        .on('error', () => res.end())
        .pipe(res);
    } catch (e) {
      clearTimeout(minuterie);
      this.logger.warn(
        `${service} injoignable (${req.method} ${chemin}) : ${(e as Error).message}`,
      );
      if (!res.headersSent)
        erreur(res, 502, 'SERVICE_INDISPONIBLE', 'Service momentanément indisponible.');
    }
  }
}
