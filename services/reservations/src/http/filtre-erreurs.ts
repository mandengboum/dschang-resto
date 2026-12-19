import { ArgumentsHost, Catch, ExceptionFilter, HttpException, Logger } from '@nestjs/common';
import type { Request, Response } from 'express';
import { corpsErreur, ErreurMetier, statutDe, type CodeErreur } from './erreurs.js';

/** Toute erreur sort au format commun `{ code, message, details? }`, message selon Accept-Language. */
@Catch()
export class FiltreErreurs implements ExceptionFilter {
  private readonly logger = new Logger('Erreurs');

  catch(exception: unknown, hote: ArgumentsHost) {
    const ctx = hote.switchToHttp();
    const req = ctx.getRequest<Request>();
    const res = ctx.getResponse<Response>();
    const langue = req.headers['accept-language'];

    let code: CodeErreur;
    let details: Record<string, unknown> | undefined;
    if (exception instanceof ErreurMetier) {
      code = exception.code;
      details = exception.details;
    } else if (exception instanceof HttpException) {
      const statut = exception.getStatus();
      code = statut === 404 ? 'ROUTE_INCONNUE' : statut < 500 ? 'VALIDATION' : 'ERREUR_INTERNE';
    } else {
      this.logger.error(exception instanceof Error ? exception.stack : String(exception));
      code = 'ERREUR_INTERNE';
    }
    res.status(statutDe(code)).json(corpsErreur(code, langue, details));
  }
}
