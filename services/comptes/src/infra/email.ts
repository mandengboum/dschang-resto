import { Logger } from '@nestjs/common';
import nodemailer from 'nodemailer';
import type { EnvoyeurEmail } from '../domaine/modele.js';

type Message = Parameters<EnvoyeurEmail['envoyer']>[0];

/** Développement : l'e-mail (et donc le code) est écrit dans le journal du service. */
export class EnvoyeurEmailConsole implements EnvoyeurEmail {
  private readonly logger = new Logger('E-mail');
  async envoyer(m: Message) {
    this.logger.log(`→ ${m.a} : ${m.sujet} — ${m.texte}`);
  }
}

/** Expéditeur « Nom <adresse> » ou « adresse » seule. */
export function lireExpediteur(valeur: string): { nom?: string; email: string } {
  const m = valeur.trim().match(/^(.*)<([^>]+)>$/);
  if (!m) return { email: valeur.trim() };
  const nom = m[1]!.trim().replace(/^"|"$/g, '');
  return { ...(nom && { nom }), email: m[2]!.trim() };
}

async function verifierReponse(r: Response, fournisseur: string, logger: Logger) {
  if (r.ok) return;
  const detail = (await r.text()).slice(0, 300);
  logger.error(`${fournisseur} a refusé l'e-mail (${r.status}) : ${detail}`);
  throw new Error(`${fournisseur} ${r.status}`);
}

/** Brevo (ex-Sendinblue), API transactionnelle `POST /v3/smtp/email`. 300 e-mails par jour gratuits. */
export class EnvoyeurEmailBrevo implements EnvoyeurEmail {
  private readonly logger = new Logger('E-mail');
  constructor(private readonly o: { cle: string; expediteur: string; envoyer?: typeof fetch }) {
    if (!o.cle || !o.expediteur) throw new Error('BREVO_CLE_API et EMAIL_EXPEDITEUR sont requis');
  }
  async envoyer(m: Message) {
    const de = lireExpediteur(this.o.expediteur);
    const r = await (this.o.envoyer ?? fetch)('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        'api-key': this.o.cle,
        'content-type': 'application/json',
        accept: 'application/json',
      },
      body: JSON.stringify({
        sender: { email: de.email, ...(de.nom && { name: de.nom }) },
        to: [{ email: m.a }],
        subject: m.sujet,
        textContent: m.texte,
        ...(m.html && { htmlContent: m.html }),
      }),
      signal: AbortSignal.timeout(10_000),
    });
    await verifierReponse(r, 'Brevo', this.logger);
  }
}

/** Resend, `POST /emails`. 3 000 e-mails par mois gratuits (domaine d'envoi à vérifier). */
export class EnvoyeurEmailResend implements EnvoyeurEmail {
  private readonly logger = new Logger('E-mail');
  constructor(private readonly o: { cle: string; expediteur: string; envoyer?: typeof fetch }) {
    if (!o.cle || !o.expediteur) throw new Error('RESEND_CLE_API et EMAIL_EXPEDITEUR sont requis');
  }
  async envoyer(m: Message) {
    const r = await (this.o.envoyer ?? fetch)('https://api.resend.com/emails', {
      method: 'POST',
      headers: { authorization: `Bearer ${this.o.cle}`, 'content-type': 'application/json' },
      body: JSON.stringify({
        from: this.o.expediteur,
        to: [m.a],
        subject: m.sujet,
        text: m.texte,
        ...(m.html && { html: m.html }),
      }),
      signal: AbortSignal.timeout(10_000),
    });
    await verifierReponse(r, 'Resend', this.logger);
  }
}

/** Serveur SMTP quelconque, par exemple Gmail avec un « mot de passe d'application ». */
export class EnvoyeurEmailSmtp implements EnvoyeurEmail {
  private readonly transport: ReturnType<typeof nodemailer.createTransport>;
  constructor(
    private readonly o: {
      hote: string;
      port: number;
      utilisateur: string;
      motDePasse: string;
      expediteur: string;
    },
  ) {
    if (!o.hote || !o.utilisateur || !o.motDePasse)
      throw new Error('SMTP_HOTE, SMTP_UTILISATEUR et SMTP_MOT_DE_PASSE sont requis');
    this.transport = nodemailer.createTransport({
      host: o.hote,
      port: o.port,
      secure: o.port === 465,
      auth: { user: o.utilisateur, pass: o.motDePasse },
      connectionTimeout: 10_000,
    });
  }
  async envoyer(m: Message) {
    await this.transport.sendMail({
      from: this.o.expediteur || this.o.utilisateur,
      to: m.a,
      subject: m.sujet,
      text: m.texte,
      ...(m.html && { html: m.html }),
    });
  }
}

/**
 * Choix de l'envoyeur par `EMAIL_FOURNISSEUR` : `console` (défaut), `brevo`, `resend` ou `smtp`.
 * Voir docs/configuration.md pour obtenir les clés.
 */
export function creerEnvoyeurEmail(env = process.env): EnvoyeurEmail {
  const fournisseur = (env.EMAIL_FOURNISSEUR || 'console').trim().toLowerCase();
  const expediteur = env.EMAIL_EXPEDITEUR ?? '';
  switch (fournisseur) {
    case 'brevo':
      return new EnvoyeurEmailBrevo({ cle: env.BREVO_CLE_API ?? '', expediteur });
    case 'resend':
      return new EnvoyeurEmailResend({ cle: env.RESEND_CLE_API ?? '', expediteur });
    case 'smtp':
      return new EnvoyeurEmailSmtp({
        hote: env.SMTP_HOTE ?? '',
        port: Number(env.SMTP_PORT || 587),
        utilisateur: env.SMTP_UTILISATEUR ?? '',
        motDePasse: env.SMTP_MOT_DE_PASSE ?? '',
        expediteur,
      });
    case 'console':
      if (env.NODE_ENV === 'production')
        new Logger('E-mail').warn(
          'EMAIL_FOURNISSEUR=console : les codes de connexion sont écrits dans le journal.',
        );
      return new EnvoyeurEmailConsole();
    default:
      throw new Error(`EMAIL_FOURNISSEUR inconnu : ${fournisseur} (console, brevo, resend, smtp)`);
  }
}
