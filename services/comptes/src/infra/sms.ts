import { Logger } from '@nestjs/common';
import type { EnvoyeurSms } from '../domaine/modele.js';
import { EnvoyeurSmsConsole } from './sms.console.js';
import { EnvoyeurSmsTwilio } from './sms.twilio.js';

/**
 * Choix de l'envoyeur de SMS par `SMS_FOURNISSEUR` : `console` (défaut, le code est écrit
 * dans le journal du service) ou `twilio` (clés TWILIO_*). Voir docs/configuration.md.
 */
export function creerEnvoyeurSms(env = process.env): EnvoyeurSms {
  const fournisseur = (env.SMS_FOURNISSEUR || 'console').trim().toLowerCase();
  if (fournisseur === 'twilio') {
    return new EnvoyeurSmsTwilio({
      compte: env.TWILIO_COMPTE_SID ?? '',
      jeton: env.TWILIO_JETON ?? '',
      expediteur: env.TWILIO_EXPEDITEUR ?? '',
    });
  }
  if (fournisseur !== 'console')
    throw new Error(`SMS_FOURNISSEUR inconnu : ${fournisseur} (console, twilio)`);
  if (env.NODE_ENV === 'production')
    new Logger('SMS').warn(
      'SMS_FOURNISSEUR=console : les codes de connexion sont écrits dans le journal.',
    );
  return new EnvoyeurSmsConsole();
}
