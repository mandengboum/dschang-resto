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
  private reessai?: NodeJS.Timeout;
  private arrete = false;
  /** Vrai une fois le flux créé ou vérifié. */
  fluxPret = false;

  constructor(
    base: Base,
    @Inject(PUBLICATEUR) private readonly publicateur: Publicateur,
  ) {
    this.reveil = new ReveilOutbox(
      base,
      (e) => publicateur.publier(e),
      (e, erreur) => this.logger.warn(`Publication reportée (${e.sujet}) : ${erreur.message}`),
      (erreur) => this.logger.warn(`Outbox illisible : ${erreur.message}`),
    );
  }

  onApplicationBootstrap() {
    // Le flux existe dès le démarrage, pour que les consommateurs puissent s'y abonner
    // avant la première réservation. NATS absent : on réessaie sans bloquer le démarrage.
    void this.preparerFlux();
    this.reveil.demarrer();
  }

  onModuleDestroy() {
    this.arrete = true;
    clearTimeout(this.reessai);
    return this.reveil.arreter();
  }

  /** Prépare le flux, en réessayant toutes les `delaiMs` tant que NATS ne répond pas. */
  async preparerFlux(delaiMs = Number(process.env.FLUX_REESSAI_MS ?? 2000)): Promise<void> {
    try {
      await this.publicateur.preparer();
      this.fluxPret = true;
    } catch (e) {
      this.logger.warn(`Flux pas encore prêt : ${(e as Error).message}`);
      if (!this.arrete) {
        this.reessai = setTimeout(() => void this.preparerFlux(delaiMs), delaiMs);
        this.reessai.unref();
      }
    }
  }

  /** Publie les événements en attente ; renvoie le nombre publiés. S'arrête au premier échec. */
  vider(lot = 100): Promise<number> {
    return this.reveil.vider(lot);
  }
}
