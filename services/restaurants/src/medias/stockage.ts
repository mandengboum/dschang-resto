import {
  Inject,
  Injectable,
  Logger,
  type OnApplicationBootstrap,
  type OnModuleDestroy,
} from '@nestjs/common';
import { BASE, type Base, type Executant } from '../base/base.js';
import { ErreurMetier } from '../commun/erreurs.js';
import { Cloudinary, type Fichier } from './cloudinary.js';

export const CLOUDINARY = Symbol('CLOUDINARY');

/** Où est rangé un fichier : ses octets dans PostgreSQL, ou le nom du compte Cloudinary. */
export type Rangement =
  { octets: Buffer; cloudinary_cloud: null } | { octets: null; cloudinary_cloud: string };

const PURGE_MS = 60_000;

/** Range les photos et vidéos sur Cloudinary s'il est configuré, sinon dans PostgreSQL. */
@Injectable()
export class StockageMedias implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('Medias');
  private minuterie?: NodeJS.Timeout;
  private enCours = false;

  constructor(
    @Inject(BASE) private readonly base: Base,
    @Inject(CLOUDINARY) private readonly cloudinary: Cloudinary | null,
  ) {}

  onApplicationBootstrap() {
    if (!this.cloudinary) return;
    this.minuterie = setInterval(() => void this.purger(), PURGE_MS);
    this.minuterie.unref();
  }

  onModuleDestroy() {
    clearInterval(this.minuterie);
  }

  /**
   * Envoie le fichier, puis `enregistrer` écrit sa ligne. Si Cloudinary ne répond pas ou refuse, le
   * fichier est gardé dans PostgreSQL : l'envoi de la personne n'échoue pas.
   */
  async ranger(
    f: Fichier,
    octets: Buffer,
    type: string,
    enregistrer: (c: Executant, r: Rangement) => Promise<void>,
  ): Promise<void> {
    const cloud = await this.envoyer(f, octets, type);
    await this.base.transaction(async (c) => {
      if (cloud) await c.query('DELETE FROM cloudinary_a_effacer WHERE id = $1', [f.id]);
      await enregistrer(
        c,
        cloud ? { octets: null, cloudinary_cloud: cloud } : { octets, cloudinary_cloud: null },
      );
    });
  }

  private async envoyer(f: Fichier, octets: Buffer, type: string): Promise<string | undefined> {
    if (!this.cloudinary) return undefined;
    // Inscrit d'abord : si l'envoi ou l'enregistrement s'interrompt, rien ne reste sur Cloudinary.
    await this.base.query(
      `INSERT INTO cloudinary_a_effacer (id, genre, cloud, privee, a_partir_de)
       VALUES ($1, $2, $3, $4, now() + interval '10 minutes')`,
      [f.id, f.genre, this.cloudinary.cloud, f.privee],
    );
    try {
      await this.cloudinary.envoyer(f, octets, type);
      return this.cloudinary.cloud;
    } catch (e) {
      this.logger.warn(`${(e as Error).message} ; fichier gardé dans PostgreSQL`);
      return undefined;
    }
  }

  /** Octets d'une image, où qu'elle soit ; 503 si Cloudinary ne répond pas. */
  async lire(f: Fichier, type: string, r: Rangement): Promise<Buffer> {
    if (r.octets) return r.octets;
    try {
      if (this.cloudinary?.cloud !== r.cloudinary_cloud)
        throw new Error(`Compte Cloudinary « ${r.cloudinary_cloud} » non configuré`);
      return await this.cloudinary.lire(f, type);
    } catch (e) {
      this.logger.warn((e as Error).message);
      throw new ErreurMetier('SERVICE_INDISPONIBLE', 503);
    }
  }

  /** Efface de Cloudinary les fichiers supprimés ; un échec est retenté une heure plus tard. */
  async purger(): Promise<void> {
    if (!this.cloudinary || this.enCours) return;
    this.enCours = true;
    try {
      const { rows } = await this.base.query<Fichier>(
        `SELECT id, genre, privee FROM cloudinary_a_effacer
         WHERE cloud = $1 AND a_partir_de <= now() ORDER BY a_partir_de LIMIT 50`,
        [this.cloudinary.cloud],
      );
      for (const f of rows) {
        try {
          await this.cloudinary.effacer(f);
          await this.base.query('DELETE FROM cloudinary_a_effacer WHERE id = $1', [f.id]);
        } catch (e) {
          this.logger.warn(`${(e as Error).message} ; nouvel essai dans 1 h`);
          await this.base.query(
            `UPDATE cloudinary_a_effacer SET a_partir_de = now() + interval '1 hour' WHERE id = $1`,
            [f.id],
          );
        }
      }
    } catch (e) {
      this.logger.warn(`Effacement sur Cloudinary : ${(e as Error).message}`);
    } finally {
      this.enCours = false;
    }
  }
}
