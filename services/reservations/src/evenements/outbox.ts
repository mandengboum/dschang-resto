import {
  Inject,
  Injectable,
  Logger,
  OnApplicationBootstrap,
  OnApplicationShutdown,
} from '@nestjs/common';
import type { ChargesUtiles, Evenement, SujetEvenement } from '@resto/contracts';
import { randomUUID } from 'node:crypto';
import type pg from 'pg';
import { Base } from '../db/base.js';
import { PUBLICATEUR, type Publicateur } from './publicateur.js';

/** Écrit un événement dans l'outbox, dans la transaction de la donnée qu'il décrit. */
export async function ajouterEvenement<S extends SujetEvenement>(
  client: pg.PoolClient,
  sujet: S,
  donnees: ChargesUtiles[S],
  correlationId?: string,
): Promise<void> {
  const enveloppe: Evenement<S> = {
    id: randomUUID(),
    sujet,
    version: 1,
    produitLe: new Date().toISOString(),
    ...(correlationId ? { correlationId } : {}),
    donnees,
  };
  await client.query('INSERT INTO outbox (id, sujet, enveloppe) VALUES ($1, $2, $3)', [
    enveloppe.id,
    sujet,
    JSON.stringify(enveloppe),
  ]);
}

/** Relaie l'outbox vers JetStream, dans l'ordre d'écriture, jusqu'à réussite. */
@Injectable()
export class RelaisOutbox implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('Outbox');
  private minuterie?: NodeJS.Timeout;
  private enCours = false;
  private reessai?: NodeJS.Timeout;
  private arrete = false;
  /** Vrai une fois le flux créé ou vérifié. */
  fluxPret = false;

  constructor(
    private readonly base: Base,
    @Inject(PUBLICATEUR) private readonly publicateur: Publicateur,
  ) {}

  onApplicationBootstrap() {
    // Le flux existe dès le démarrage, pour que les consommateurs puissent s'y abonner
    // avant la première réservation. NATS absent : on réessaie sans bloquer le démarrage.
    void this.preparerFlux();
    const intervalle = Number(process.env.OUTBOX_INTERVALLE_MS ?? 500);
    if (intervalle > 0) {
      this.minuterie = setInterval(() => void this.vider().catch(() => undefined), intervalle);
      this.minuterie.unref();
    }
  }

  onApplicationShutdown() {
    this.arrete = true;
    clearInterval(this.minuterie);
    clearTimeout(this.reessai);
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
  async vider(lot = 100): Promise<number> {
    if (this.enCours) return 0;
    this.enCours = true;
    try {
      return await this.base.transaction(async (c) => {
        const { rows } = await c.query<{ id: string; enveloppe: Evenement }>(
          `SELECT id, enveloppe FROM outbox WHERE publie_le IS NULL
           ORDER BY cree_le, id LIMIT $1 FOR UPDATE SKIP LOCKED`,
          [lot],
        );
        let publies = 0;
        for (const ligne of rows) {
          try {
            await this.publicateur.publier(ligne.enveloppe);
          } catch (e) {
            this.logger.warn(
              `Publication reportée (${ligne.enveloppe.sujet}) : ${(e as Error).message}`,
            );
            break;
          }
          await c.query('UPDATE outbox SET publie_le = now() WHERE id = $1', [ligne.id]);
          publies++;
        }
        return publies;
      });
    } finally {
      this.enCours = false;
    }
  }
}
