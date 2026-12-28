import { ArgumentsHost, Catch, ExceptionFilter, HttpException, Logger } from '@nestjs/common';
import { CODES_ERREUR_COMMUNS, CODES_ERREUR_METIER, type TexteBilingue } from '@resto/contracts';
import type { Request, Response } from 'express';

const CODES = { ...CODES_ERREUR_COMMUNS, ...CODES_ERREUR_METIER.paiements };
export type CodeErreur = keyof typeof CODES;

const MESSAGES: Partial<Record<CodeErreur, TexteBilingue>> = {
  VALIDATION: { fr: 'Requête invalide.', en: 'Invalid request.' },
  IDEMPOTENCY_KEY_REQUISE: {
    fr: "L'en-tête Idempotency-Key est requis.",
    en: 'The Idempotency-Key header is required.',
  },
  IDEMPOTENCE_CONFLIT: {
    fr: 'Cette clé a déjà servi pour une autre demande.',
    en: 'This key was already used for another request.',
  },
  NON_AUTHENTIFIE: { fr: 'Authentification requise.', en: 'Authentication required.' },
  ROLE_REQUIS: { fr: 'Action réservée aux clients.', en: 'Customers only.' },
  SERVICE_INDISPONIBLE: {
    fr: 'Service momentanément indisponible, réessayez.',
    en: 'Service temporarily unavailable, please retry.',
  },
  PAIEMENT_INTROUVABLE: { fr: 'Paiement introuvable.', en: 'Payment not found.' },
  COMMANDE_INTROUVABLE: { fr: 'Commande introuvable.', en: 'Order not found.' },
  MODE_PAIEMENT_ESPECES: {
    fr: 'Cette commande se paie en espèces.',
    en: 'This order is paid in cash.',
  },
  PAIEMENT_DEJA_REUSSI: { fr: 'Cette commande est déjà payée.', en: 'This order is already paid.' },
  PAIEMENT_EN_COURS: {
    fr: 'Un paiement est déjà en cours : validez-le sur votre téléphone.',
    en: 'A payment is already pending: confirm it on your phone.',
  },
  COMMANDE_NON_PAYABLE: {
    fr: 'Cette commande ne peut plus être payée.',
    en: 'This order can no longer be paid.',
  },
  RESERVATION_INTROUVABLE: { fr: 'Réservation introuvable.', en: 'Booking not found.' },
  RESERVATION_NON_PAYABLE: {
    fr: 'Cette réservation ne peut plus être payée.',
    en: 'This booking can no longer be paid.',
  },
  SIGNATURE_INVALIDE: { fr: 'Signature invalide.', en: 'Invalid signature.' },
};

export class ErreurMetier extends Error {
  constructor(
    readonly code: CodeErreur,
    readonly details?: Record<string, unknown>,
  ) {
    super(code);
  }
  get statut(): number {
    return CODES[this.code];
  }
}

function langue(req: Request): 'fr' | 'en' {
  const al = String(req.headers['accept-language'] ?? '').toLowerCase();
  return al.startsWith('en') ? 'en' : 'fr';
}

export function message(code: CodeErreur, l: 'fr' | 'en'): string {
  return MESSAGES[code]?.[l] ?? code;
}

/** Corps d'erreur commun `{ code, message, details? }`, message selon `Accept-Language`. */
@Catch()
export class FiltreErreurs implements ExceptionFilter {
  private readonly logger = new Logger('Erreurs');

  static corps(e: ErreurMetier, l: 'fr' | 'en') {
    return {
      code: e.code,
      message: message(e.code, l),
      ...(e.details ? { details: e.details } : {}),
    };
  }

  catch(e: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const req = ctx.getRequest<Request>();
    const res = ctx.getResponse<Response>();
    const l = langue(req);
    if (e instanceof ErreurMetier) {
      res.status(e.statut).json(FiltreErreurs.corps(e, l));
      return;
    }
    if (e instanceof HttpException) {
      const statut = e.getStatus();
      const code =
        statut === 404 ? 'ROUTE_INCONNUE' : statut < 500 ? 'VALIDATION' : 'ERREUR_INTERNE';
      res
        .status(statut)
        .json({ code, message: code === 'VALIDATION' ? message('VALIDATION', l) : e.message });
      return;
    }
    this.logger.error(e instanceof Error ? (e.stack ?? e.message) : String(e));
    res.status(500).json({
      code: 'ERREUR_INTERNE',
      message: l === 'en' ? 'Internal error.' : 'Erreur interne.',
    });
  }
}
