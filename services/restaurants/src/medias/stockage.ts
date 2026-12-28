import {
  Inject,
  Injectable,
  Logger,
  type OnApplicationBootstrap,
  type OnModuleDestroy,
} from '@nestjs/common';
import type { Acces } from '@resto/base-mongo';
import { ErreurMetier } from '../commun/erreurs.js';
import { Base } from '../db/base.js';
import type { DocAEffacer, DocImage } from '../db/collections.js';
import { Cloudinary, type Fichier } from './cloudinary.js';

export const CLOUDINARY = Symbol('CLOUDINARY');

/** Où est rangé un fichier : ses octets dans MongoDB, ou le nom du compte Cloudinary. */
export type Rangement =
  { octets: Buffer; cloudinary_cloud: null } | { octets: null; cloudinary_cloud: string };

export const rangement = (img: DocImage): Rangement =>
  img.octets
    ? { octets: Buffer.from(img.octets.value()), cloudinary_cloud: null }
    : { octets: null, cloudinary_cloud: img.cloudinary_cloud! };

const PURGE_MS = 60_000;
const HEURE_MS = 3600_000;
const dans = (ms: number) => new Date(Date.now() + ms);
const aEffacer = (a: Acces) => a.col<DocAEffacer>('cloudinary_a_effacer');

/** Range les photos et vidéos sur Cloudinary s'il est configuré, sinon dans MongoDB. */
@Injectable()
export class StockageMedias implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('Medias');
  private minuterie?: NodeJS.Timeout;
  private enCours = false;

  constructor(
    @Inject(Base) private readonly base: Base,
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
   * Envoie le fichier, puis `enregistrer` écrit son document. Si Cloudinary ne répond pas ou refuse, le
   * fichier est gardé dans MongoDB : l'envoi de la personne n'échoue pas.
   */
  async ranger(
    f: Fichier,
    octets: Buffer,
    type: string,
    enregistrer: (c: Acces, r: Rangement) => Promise<void>,
  ): Promise<void> {
    const cloud = await this.envoyer(f, octets, type);
    await this.base.transaction(async (c) => {
      if (cloud) await aEffacer(c).effacer({ _id: f.id });
      await enregistrer(
        c,
        cloud ? { octets: null, cloudinary_cloud: cloud } : { octets, cloudinary_cloud: null },
      );
    });
  }

  private async envoyer(f: Fichier, octets: Buffer, type: string): Promise<string | undefined> {
    if (!this.cloudinary) return undefined;
    // Inscrit d'abord : si l'envoi ou l'enregistrement s'interrompt, rien ne reste sur Cloudinary.
    await aEffacer(this.base.acces).inserer({
      _id: f.id,
      genre: f.genre,
      cloud: this.cloudinary.cloud,
      privee: f.privee,
      a_partir_de: dans(10 * 60_000),
    });
    try {
      await this.cloudinary.envoyer(f, octets, type);
      return this.cloudinary.cloud;
    } catch (e) {
      this.logger.warn(`${(e as Error).message} ; fichier gardé dans MongoDB`);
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
      const l = await aEffacer(this.base.acces).trouver(
        { cloud: this.cloudinary.cloud, a_partir_de: { $lte: new Date() } },
        { sort: { a_partir_de: 1 }, limit: 50 },
      );
      for (const { _id: id, genre, privee } of l) {
        try {
          await this.cloudinary.effacer({ id, genre, privee });
          await aEffacer(this.base.acces).effacer({ _id: id });
        } catch (e) {
          this.logger.warn(`${(e as Error).message} ; nouvel essai dans 1 h`);
          await aEffacer(this.base.acces).modifier(
            { _id: id },
            { $set: { a_partir_de: dans(HEURE_MS) } },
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
