import { randomUUID } from 'node:crypto';
import { Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';
import {
  Controller,
  Get,
  Headers,
  Inject,
  Injectable,
  Param,
  Post,
  Req,
  Res,
} from '@nestjs/common';
import type { Request, Response } from 'express';
import { Binary } from '@resto/base-mongo';
import { Base } from '../db/base.js';
import type { DocMorceau, DocRestaurant, DocVideo } from '../db/collections.js';
import { CACHE_REDIRECTION } from '../images/images.js';
import { adressePublique } from '../medias/cloudinary.js';
import { effacerVideos } from '../medias/effacer.js';
import { StockageMedias } from '../medias/stockage.js';
import { ErreurMetier, roleRequis, validation } from '../commun/erreurs.js';
import { estAdmin, exiger, Moi, type Identite } from '../commun/identite.js';
import { estUuid } from '../restaurants/restaurants.service.js';

/** 20 Mo par vidéo : une courte présentation. */
export const TAILLE_MAX_VIDEO = 20 * 1024 * 1024;
/** Types acceptés à l'envoi ; un `.mov` d'iPhone est un conteneur MP4, servi comme tel. */
export const TYPES_VIDEO = ['video/mp4', 'video/webm', 'video/quicktime'];
/** Vidéo rangée et lue par morceaux : jamais entière en mémoire à la lecture. */
const MORCEAU = 512 * 1024;

type TypeVideo = 'video/mp4' | 'video/webm';

/** Format réel d'après les premiers octets (`ftyp` pour MP4 et MOV, EBML pour WebM). */
function typeReel(o: Buffer): TypeVideo | undefined {
  if (o.length > 12 && o.toString('latin1', 4, 8) === 'ftyp') {
    // HEIC et AVIF ont la même structure, mais ce sont des photos.
    const marque = o.toString('latin1', 8, 12);
    return /^(hei|hev|mif|msf|avi)/.test(marque) ? undefined : 'video/mp4';
  }
  if (o.length > 4 && o.readUInt32BE(0) === 0x1a45dfa3) return 'video/webm';
  return undefined;
}

export const videoIntrouvable = () => new ErreurMetier('VIDEO_INTROUVABLE', 404);

export interface Plage {
  debut: number;
  fin: number;
}

/**
 * En-tête `Range` : `undefined` = tout envoyer, `null` = plage impossible (416).
 * Une seule plage est gérée ; les lecteurs vidéo n'en demandent jamais plusieurs.
 */
export function lirePlage(entete: string | undefined, taille: number): Plage | null | undefined {
  const m = /^bytes=(\d*)-(\d*)$/.exec(entete?.trim() ?? '');
  if (!m || (!m[1] && !m[2])) return undefined;
  if (!m[1]) {
    const n = Number(m[2]);
    return n === 0 ? null : { debut: Math.max(0, taille - n), fin: taille - 1 };
  }
  const debut = Number(m[1]);
  const fin = m[2] ? Math.min(Number(m[2]), taille - 1) : taille - 1;
  if (m[2] && Number(m[2]) < debut) return undefined;
  return debut >= taille ? null : { debut, fin };
}

@Injectable()
export class VideosService {
  constructor(
    @Inject(Base) private readonly base: Base,
    @Inject(StockageMedias) private readonly stockage: StockageMedias,
  ) {}

  /** Enregistre la vidéo reçue telle quelle et renvoie l'adresse à mettre dans `videoUrl`. */
  async enregistrer(moi: Identite, corps: unknown) {
    const proprietaire = exiger(moi);
    if (!moi.roles.includes('restaurateur') && !estAdmin(moi)) throw roleRequis('restaurateur');
    // Sans type vidéo reconnu, l'analyseur de corps ne donne pas de Buffer.
    if (!Buffer.isBuffer(corps)) throw validation({ type: 'VALEUR_NON_PERMISE' });
    const type = typeReel(corps);
    if (!type) throw validation({ contenu: 'VIDEO_INVALIDE' });
    const id = randomUUID();
    await this.stockage.ranger({ id, genre: 'video', privee: false }, corps, type, async (c, r) => {
      // Un envoi jamais enregistré dans une fiche est remplacé : au plus un par compte.
      const videos = c.col<DocVideo>('videos');
      const siennes = (await videos.trouver({ proprietaire_id: proprietaire })).map((v) => v._id);
      const montrees = (
        await c.col<DocRestaurant>('restaurants').trouver({ video_id: { $in: siennes } })
      ).map((x) => x.video_id);
      await effacerVideos(c, { _id: { $in: siennes.filter((v) => !montrees.includes(v)) } });
      await videos.inserer({
        _id: id,
        proprietaire_id: proprietaire,
        type_mime: type,
        cloudinary_cloud: r.cloudinary_cloud,
        taille: corps.length,
        cree_le: new Date(),
      });
      const { octets } = r;
      if (octets)
        await c.col<DocMorceau>('videos_morceaux').insererTous(
          Array.from({ length: Math.ceil(octets.length / MORCEAU) }, (_, n) => ({
            _id: `${id}/${n}`,
            video_id: id,
            numero: n,
            octets: new Binary(octets.subarray(n * MORCEAU, (n + 1) * MORCEAU)),
          })),
        );
    });
    return { id, url: `/api/v1/videos/${id}`, type, taille: corps.length };
  }

  async infos(id: string) {
    if (!estUuid(id)) throw videoIntrouvable();
    const v = await this.base.acces.col<DocVideo>('videos').un({ _id: id.toLowerCase() });
    if (!v) throw videoIntrouvable();
    const adresse =
      v.cloudinary_cloud &&
      adressePublique(
        v.cloudinary_cloud,
        { id: v._id, genre: 'video', privee: false },
        v.type_mime,
      );
    return { type_mime: v.type_mime, taille: v.taille, adresse };
  }

  async *morceaux(id: string, { debut, fin }: Plage) {
    const morceaux = this.base.acces.col<DocMorceau>('videos_morceaux');
    for (let n = Math.floor(debut / MORCEAU); n * MORCEAU <= fin; n++) {
      const m = await morceaux.un({ _id: `${id.toLowerCase()}/${n}` });
      // Vidéo remplacée pendant la lecture : la connexion est coupée.
      if (!m) throw videoIntrouvable();
      const depart = n * MORCEAU;
      yield Buffer.from(m.octets.value()).subarray(Math.max(0, debut - depart), fin - depart + 1);
    }
  }
}

@Controller('videos')
export class VideosController {
  constructor(@Inject(VideosService) private readonly videos: VideosService) {}

  @Post()
  envoyer(@Moi() moi: Identite, @Req() req: Request) {
    return this.videos.enregistrer(moi, req.body);
  }

  /** Lecture par plages (`Range`), exigée par Safari et utile pour avancer dans la vidéo. */
  @Get(':id')
  async lire(
    @Param('id') id: string,
    @Headers('range') entete: string | undefined,
    @Res() res: Response,
  ) {
    const { type_mime, taille, adresse } = await this.videos.infos(id);
    if (adresse) {
      // Le CDN de Cloudinary gère lui-même les plages.
      res.setHeader('Cache-Control', CACHE_REDIRECTION);
      res.redirect(302, adresse);
      return;
    }
    const plage = lirePlage(entete, taille);
    res.setHeader('Accept-Ranges', 'bytes');
    if (plage === null) {
      res.setHeader('Content-Range', `bytes */${taille}`);
      res.status(416).end();
      return;
    }
    const { debut, fin } = plage ?? { debut: 0, fin: taille - 1 };
    if (plage) {
      res.status(206);
      res.setHeader('Content-Range', `bytes ${debut}-${fin}/${taille}`);
    }
    res.setHeader('Content-Type', type_mime);
    res.setHeader('Content-Length', fin - debut + 1);
    // Une vidéo ne change jamais (nouvelle vidéo = nouvel id).
    res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    if (res.req.method === 'HEAD') {
      res.end();
      return;
    }
    // Le lecteur coupe souvent la connexion (pause, avance) : ce n'est pas une erreur.
    await pipeline(Readable.from(this.videos.morceaux(id, { debut, fin })), res).catch(() =>
      res.destroy(),
    );
  }
}
