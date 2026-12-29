import { ArgumentsHost, Catch, ExceptionFilter, HttpException, Logger } from '@nestjs/common';
import {
  CODES_ERREUR_COMMUNS,
  CODES_ERREUR_METIER,
  type ErreurApi,
  type Langue,
  type TexteBilingue,
} from '@resto/contracts';
import type { Request, Response } from 'express';

const CODES = { ...CODES_ERREUR_COMMUNS, ...CODES_ERREUR_METIER.comptes };
export type CodeErreur = keyof typeof CODES;

const MESSAGES: Partial<Record<CodeErreur, TexteBilingue>> = {
  VALIDATION: { fr: 'Données invalides.', en: 'Invalid data.' },
  NON_AUTHENTIFIE: { fr: 'Authentification requise.', en: 'Authentication required.' },
  JETON_INVALIDE: { fr: 'Session invalide ou expirée.', en: 'Invalid or expired session.' },
  SERVICE_INDISPONIBLE: {
    fr: 'Service momentanément indisponible. Réessayez dans un instant.',
    en: 'Service temporarily unavailable. Try again shortly.',
  },
  TROP_DE_DEMANDES: {
    fr: 'Trop de codes demandés. Réessayez dans quelques minutes.',
    en: 'Too many codes requested. Try again in a few minutes.',
  },
  CODE_INVALIDE: { fr: 'Code incorrect.', en: 'Incorrect code.' },
  CODE_EXPIRE: {
    fr: 'Code expiré. Demandez un nouveau code.',
    en: 'Code expired. Request a new code.',
  },
  TROP_D_ESSAIS: {
    fr: 'Trop d’essais. Demandez un nouveau code.',
    en: 'Too many attempts. Request a new code.',
  },
  NOM_REQUIS: {
    fr: 'Indiquez votre nom pour créer le compte.',
    en: 'Enter your name to create the account.',
  },
  IDENTIFIANTS_INVALIDES: {
    fr: 'E-mail ou mot de passe incorrect.',
    en: 'Incorrect email or password.',
  },
  EMAIL_DEJA_UTILISE: {
    fr: 'Cet e-mail est déjà utilisé.',
    en: 'This email is already in use.',
  },
  COMPTE_SUSPENDU: {
    fr: 'Ce compte est suspendu. Contactez l’administrateur.',
    en: 'This account is suspended. Contact the administrator.',
  },
  UTILISATEUR_INTROUVABLE: { fr: 'Compte introuvable.', en: 'Account not found.' },
  ROLE_REQUIS: { fr: 'Action réservée à un autre rôle.', en: 'Action reserved for another role.' },
  MOTIF_REQUIS: { fr: 'Indiquez un motif.', en: 'Enter a reason.' },
  GOOGLE_JETON_INVALIDE: {
    fr: 'Connexion Google refusée. Réessayez.',
    en: 'Google sign-in was rejected. Try again.',
  },
  MOT_DE_PASSE_REQUIS: {
    fr: 'Ce compte se connecte avec son mot de passe.',
    en: 'This account signs in with its password.',
  },
  MOT_DE_PASSE_INCORRECT: {
    fr: 'Mot de passe actuel incorrect.',
    en: 'Current password is incorrect.',
  },
  CONDITIONS_REQUISES: {
    fr: 'Acceptez les conditions d’utilisation et la politique de confidentialité pour créer le compte.',
    en: 'Accept the terms of use and the privacy policy to create the account.',
  },
  SUPPRESSION_IMPOSSIBLE: {
    fr: 'Ce compte ne peut pas être supprimé pour le moment.',
    en: 'This account cannot be deleted right now.',
  },
  TELEPHONE_DEJA_UTILISE: {
    fr: 'Ce numéro est déjà utilisé.',
    en: 'This phone number is already in use.',
  },
};

/** Erreur métier : `code` stable du contrat, message choisi selon `Accept-Language`. */
export class ErreurMetier extends Error {
  readonly statut: number;
  constructor(
    readonly code: CodeErreur,
    readonly details?: Record<string, unknown>,
  ) {
    super(code);
    this.statut = CODES[code];
  }
}

export function langueDe(acceptLanguage: string | undefined): Langue {
  return acceptLanguage?.trim().toLowerCase().startsWith('en') ? 'en' : 'fr';
}

function message(code: string, langue: Langue): string {
  return MESSAGES[code as CodeErreur]?.[langue] ?? (langue === 'en' ? 'Error.' : 'Erreur.');
}

@Catch()
export class FiltreErreurs implements ExceptionFilter {
  private readonly logger = new Logger('Erreurs');

  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const req = ctx.getRequest<Request>();
    const res = ctx.getResponse<Response>();
    const langue = langueDe(req.headers['accept-language']);

    let statut = 500;
    let corps: ErreurApi;
    if (exception instanceof ErreurMetier) {
      statut = exception.statut;
      corps = { code: exception.code, message: message(exception.code, langue) };
      if (exception.details) corps.details = exception.details;
    } else if (exception instanceof HttpException) {
      statut = exception.getStatus();
      // Corps JSON illisible (400 d'Express) ou route inconnue (404).
      const code = statut === 404 ? 'ROUTE_INCONNUE' : statut === 400 ? 'VALIDATION' : 'ERREUR';
      corps = { code, message: message(code, langue) };
    } else {
      this.logger.error(exception instanceof Error ? exception.stack : String(exception));
      corps = { code: 'ERREUR_INTERNE', message: message('ERREUR_INTERNE', langue) };
    }
    res.status(statut).json(corps);
  }
}
