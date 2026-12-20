import { Logger } from '@nestjs/common';
import type { EnvoyeurSms } from '../domaine/modele.js';

export interface OptionsTwilio {
  /** « Account SID » (AC…) et « Auth Token » de la console Twilio. */
  compte: string;
  jeton: string;
  /** Expéditeur : numéro Twilio (+1…), identifiant alphanumérique (« DschangResto ») ou service de messagerie (MG…). */
  expediteur: string;
  envoyer?: typeof fetch;
}

/** SMS par l'API REST Twilio (`POST /2010-04-01/Accounts/{sid}/Messages.json`). */
export class EnvoyeurSmsTwilio implements EnvoyeurSms {
  private readonly logger = new Logger('SMS');
  private readonly envoyerHttp: typeof fetch;

  constructor(private readonly o: OptionsTwilio) {
    if (!o.compte || !o.jeton || !o.expediteur)
      throw new Error('TWILIO_COMPTE_SID, TWILIO_JETON et TWILIO_EXPEDITEUR sont requis');
    this.envoyerHttp = o.envoyer ?? fetch;
  }

  async envoyer(telephone: string, texte: string) {
    const corps = new URLSearchParams({ To: telephone, Body: texte });
    corps.set(
      this.o.expediteur.startsWith('MG') ? 'MessagingServiceSid' : 'From',
      this.o.expediteur,
    );
    const r = await this.envoyerHttp(
      `https://api.twilio.com/2010-04-01/Accounts/${encodeURIComponent(this.o.compte)}/Messages.json`,
      {
        method: 'POST',
        headers: {
          authorization: `Basic ${Buffer.from(`${this.o.compte}:${this.o.jeton}`).toString('base64')}`,
          'content-type': 'application/x-www-form-urlencoded',
        },
        body: corps.toString(),
        signal: AbortSignal.timeout(10_000),
      },
    );
    if (!r.ok) {
      const detail = (await r.text()).slice(0, 300);
      this.logger.error(`Twilio a refusé le SMS (${r.status}) : ${detail}`);
      throw new Error(`Twilio ${r.status}`);
    }
  }
}
