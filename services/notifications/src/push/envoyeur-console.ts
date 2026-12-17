import { Logger } from '@nestjs/common';
import type { EnvoyeurPush, MessagePush, ResultatPush } from './envoyeur.js';

/** Développement et CI : écrit le push dans le journal au lieu de l'envoyer. */
export class EnvoyeurConsole implements EnvoyeurPush {
  private readonly logger = new Logger('Push');

  async envoyer(jeton: string, message: MessagePush): Promise<ResultatPush> {
    this.logger.log(`[console] ${jeton.slice(0, 12)}… « ${message.titre} » ${message.texte}`);
    return 'ok';
  }
}
