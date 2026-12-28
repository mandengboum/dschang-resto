import {
  Inject,
  Injectable,
  Logger,
  OnApplicationBootstrap,
  OnModuleDestroy,
} from '@nestjs/common';
import { ReveilOutbox } from '@resto/base-mongo';
import { Base } from '../db/base.js';
import { PUBLICATEUR, type Publicateur } from './publicateur.js';

/** Relaie l'outbox vers JetStream, dans l'ordre d'écriture, jusqu'à réussite. */
@Injectable()
export class RelaisOutbox implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('Outbox');
  private readonly reveil: ReveilOutbox;

  constructor(base: Base, @Inject(PUBLICATEUR) publicateur: Publicateur) {
    this.reveil = new ReveilOutbox(
      base,
      (e) => publicateur.publier(e),
      (e, erreur) => this.logger.warn(`Publication reportée (${e.sujet}) : ${erreur.message}`),
      (erreur) => this.logger.warn(`Outbox illisible : ${erreur.message}`),
    );
  }

  onApplicationBootstrap() {
    this.reveil.demarrer();
  }

  onModuleDestroy() {
    return this.reveil.arreter();
  }

  /** Publie les événements en attente ; renvoie le nombre publiés. S'arrête au premier échec. */
  vider(lot = 100): Promise<number> {
    return this.reveil.vider(lot);
  }
}
