import { ArgumentsHost, Catch, HttpException, Logger, type ExceptionFilter } from '@nestjs/common';
import type { Request, Response } from 'express';
import type { ErreurApi, Langue } from '@resto/contracts';

/** Erreur métier : code stable du contrat, statut HTTP, détails facultatifs. */
export class ErreurMetier extends Error {
  constructor(
    readonly code: string,
    readonly statut: number,
    readonly details?: Record<string, unknown>,
  ) {
    super(code);
  }
}

export const introuvable = () => new ErreurMetier('RESTAURANT_INTROUVABLE', 404);
export const platIntrouvable = () => new ErreurMetier('PLAT_INTROUVABLE', 404);
export const nonProprietaire = () => new ErreurMetier('NON_PROPRIETAIRE', 403);
export const roleRequis = (role: string) => new ErreurMetier('ROLE_REQUIS', 403, { role });
export const nonAuthentifie = () => new ErreurMetier('NON_AUTHENTIFIE', 401);
export const validation = (details: Record<string, string>) =>
  new ErreurMetier('VALIDATION', 400, { champs: details });

const MESSAGES: Record<string, Record<Langue, string>> = {
  RESTAURANT_INTROUVABLE: { fr: 'Restaurant introuvable.', en: 'Restaurant not found.' },
  PLAT_INTROUVABLE: { fr: 'Plat introuvable.', en: 'Dish not found.' },
  NON_PROPRIETAIRE: {
    fr: 'Vous ne gérez pas ce restaurant.',
    en: 'You do not manage this restaurant.',
  },
  ROLE_REQUIS: {
    fr: 'Votre rôle ne permet pas cette action.',
    en: 'Your role does not allow this action.',
  },
  NON_AUTHENTIFIE: { fr: 'Authentification requise.', en: 'Authentication required.' },
  VALIDATION: { fr: 'Certaines données sont invalides.', en: 'Some data is invalid.' },
  MOTIF_REQUIS: {
    fr: 'Un motif est requis pour cette décision.',
    en: 'A reason is required for this decision.',
  },
  TRANSITION_INTERDITE: {
    fr: "Ce changement de statut n'est pas autorisé.",
    en: 'This status change is not allowed.',
  },
  ROUTE_INCONNUE: { fr: 'Route inconnue.', en: 'Unknown route.' },
  IMAGE_INTROUVABLE: { fr: 'Image introuvable.', en: 'Image not found.' },
  VIDEO_INTROUVABLE: { fr: 'Vidéo introuvable.', en: 'Video not found.' },
  FICHIER_TROP_LOURD: { fr: 'Ce fichier est trop lourd.', en: 'This file is too large.' },
  TROP_DE_CUISINES: {
    fr: 'Vous avez déjà ajouté beaucoup de types de cuisine.',
    en: 'You have already added many cuisine types.',
  },
  SERVICE_INDISPONIBLE: {
    fr: 'Service momentanément indisponible, réessayez plus tard.',
    en: 'Service temporarily unavailable, please try again later.',
  },
  ERREUR_INTERNE: {
    fr: 'Une erreur est survenue, réessayez plus tard.',
    en: 'Something went wrong, please try again later.',
  },
};

export function langueDe(acceptLanguage: string | undefined): Langue {
  const premiere = (acceptLanguage ?? '').split(',')[0]?.trim().toLowerCase() ?? '';
  return premiere.startsWith('en') ? 'en' : 'fr';
}

export function message(code: string, langue: Langue): string {
  return MESSAGES[code]?.[langue] ?? MESSAGES.ERREUR_INTERNE![langue];
}

/** Toutes les erreurs sortent au format `{ code, message, details? }` (règle 9). */
@Catch()
export class FiltreErreurs implements ExceptionFilter {
  private readonly logger = new Logger('Erreurs');

  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const req = ctx.getRequest<Request>();
    const res = ctx.getResponse<Response>();
    const langue = langueDe(req.headers['accept-language']);

    let statut = 500;
    let code = 'ERREUR_INTERNE';
    let details: Record<string, unknown> | undefined;
    if (exception instanceof ErreurMetier) {
      ({ statut, code, details } = exception);
    } else if (exception instanceof HttpException) {
      statut = exception.getStatus();
      if (statut === 404) code = 'ROUTE_INCONNUE';
      else if (statut === 413) code = 'FICHIER_TROP_LOURD';
      else if (statut < 500) code = 'VALIDATION';
    } else {
      this.logger.error(exception instanceof Error ? exception.stack : String(exception));
    }
    const corps: ErreurApi = { code, message: message(code, langue) };
    if (details) corps.details = details;
    res.status(statut).json(corps);
  }
}
