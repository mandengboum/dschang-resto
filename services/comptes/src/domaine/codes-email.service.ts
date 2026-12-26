import { Inject, Injectable } from '@nestjs/common';
import { createHmac, randomInt } from 'node:crypto';
import type { Langue } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import { DUREES, LIMITES } from '../config.js';
import { SECRET_CODES } from './codes-sms.service.js';
import {
  ENVOYEUR_EMAIL,
  STOCKAGE_CODES,
  type EnvoyeurEmail,
  type StockageCodes,
} from './modele.js';

/** Les codes e-mail partagent le stockage des codes SMS, sous une clé à part. */
const cle = (email: string) => `email:${email}`;

/**
 * Codes de connexion à 6 chiffres envoyés par e-mail : mêmes règles que les SMS
 * (valables 10 min, 3 envois max par adresse et par 15 min, 5 essais max). Seul un HMAC est stocké.
 */
@Injectable()
export class CodesEmailService {
  constructor(
    @Inject(STOCKAGE_CODES) private readonly stockage: StockageCodes,
    @Inject(ENVOYEUR_EMAIL) private readonly envoyeur: EnvoyeurEmail,
    @Inject(SECRET_CODES) private readonly secret: string,
  ) {}

  private hash(email: string, code: string): string {
    return createHmac('sha256', this.secret).update(`email:${email}:${code}`).digest('hex');
  }

  async demander(email: string, langue: Langue = 'fr'): Promise<void> {
    const envois = await this.stockage.compterEnvoi(cle(email), DUREES.FENETRE_ENVOIS_S);
    if (envois > LIMITES.ENVOIS_PAR_FENETRE) throw new ErreurMetier('TROP_DE_DEMANDES');

    const code = randomInt(0, 1_000_000).toString().padStart(6, '0');
    await this.stockage.enregistrer(cle(email), this.hash(email, code), DUREES.CODE_EMAIL_S);
    const minutes = DUREES.CODE_EMAIL_S / 60;
    const en = langue === 'en';
    const sujet = en
      ? `${code} is your Dschang Saveurs code`
      : `${code} est votre code Dschang Saveurs`;
    const texte = en
      ? `Your sign-in code is ${code}. It is valid for ${minutes} minutes.\nIf you did not ask for it, ignore this email.`
      : `Votre code de connexion est ${code}. Il est valable ${minutes} minutes.\nSi vous ne l'avez pas demandé, ignorez cet e-mail.`;
    const html = `<div style="font-family:Arial,sans-serif;font-size:15px;color:#1d1b2f">
<p>${en ? 'Your sign-in code:' : 'Votre code de connexion :'}</p>
<p style="font-size:32px;font-weight:bold;letter-spacing:6px;margin:16px 0">${code}</p>
<p>${en ? `Valid for ${minutes} minutes.` : `Valable ${minutes} minutes.`}</p>
<p style="color:#6b6880;font-size:13px">${en ? 'If you did not ask for it, ignore this email.' : "Si vous ne l'avez pas demandé, ignorez cet e-mail."}</p>
</div>`;
    try {
      await this.envoyeur.envoyer({ a: email, sujet, texte, html });
    } catch {
      throw new ErreurMetier('SERVICE_INDISPONIBLE');
    }
  }

  /** Vérifie le code sans le consommer : l'appelant appelle `consommer` une fois le compte ouvert. */
  async verifier(email: string, code: string): Promise<void> {
    const r = await this.stockage.essayer(
      cle(email),
      this.hash(email, code),
      LIMITES.ESSAIS_PAR_CODE,
    );
    if (r === 'absent') throw new ErreurMetier('CODE_EXPIRE');
    if (r === 'bloque') throw new ErreurMetier('TROP_D_ESSAIS');
    if (r === 'invalide') throw new ErreurMetier('CODE_INVALIDE');
  }

  consommer(email: string): Promise<void> {
    return this.stockage.supprimer(cle(email));
  }
}
