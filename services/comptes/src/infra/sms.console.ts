import { Injectable, Logger } from '@nestjs/common';
import type { EnvoyeurSms } from '../domaine/modele.js';

/** Sprint 1 : le SMS est écrit dans les logs (aucun fournisseur payant). Jamais en production. */
@Injectable()
export class EnvoyeurSmsConsole implements EnvoyeurSms {
  private readonly logger = new Logger('SMS');
  async envoyer(telephone: string, texte: string) {
    this.logger.log(`→ ${telephone} : ${texte}`);
  }
}
