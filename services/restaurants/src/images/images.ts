import { randomUUID } from 'node:crypto';
import { Body, Controller, Get, Inject, Injectable, Param, Post, Res } from '@nestjs/common';
import type { Response } from 'express';
import { BASE, type Base } from '../base/base.js';
import { adressePublique, type Fichier } from '../medias/cloudinary.js';
import { StockageMedias, type Rangement } from '../medias/stockage.js';
import { ErreurMetier, validation } from '../commun/erreurs.js';
import { estAdmin, exiger, Moi, type Identite } from '../commun/identite.js';
import { estUuid } from '../restaurants/restaurants.service.js';

/** 2 Mo par image : l'app réduit les photos (1600 px max) avant l'envoi. */
export const TAILLE_MAX_IMAGE = 2 * 1024 * 1024;

/** Une journée : l'image ne change pas, mais elle peut être supprimée. */
export const CACHE_REDIRECTION = 'public, max-age=86400';

const TYPES = ['image/jpeg', 'image/png', 'image/webp'] as const;
type TypeImage = (typeof TYPES)[number];

/** Premiers octets attendus de chaque format : le type annoncé doit correspondre au contenu. */
function typeReel(o: Buffer): TypeImage | undefined {
  if (o.length > 3 && o[0] === 0xff && o[1] === 0xd8 && o[2] === 0xff) return 'image/jpeg';
  if (
    o.length > 8 &&
    o.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))
  )
    return 'image/png';
  if (
    o.length > 12 &&
    o.toString('latin1', 0, 4) === 'RIFF' &&
    o.toString('latin1', 8, 12) === 'WEBP'
  )
    return 'image/webp';
  return undefined;
}

const imageIntrouvable = () => new ErreurMetier('IMAGE_INTROUVABLE', 404);

@Injectable()
export class ImagesService {
  constructor(
    @Inject(BASE) private readonly base: Base,
    @Inject(StockageMedias) private readonly stockage: StockageMedias,
  ) {}

  /**
   * Enregistre une image envoyée en base64 et renvoie son adresse publique relative
   * (`/api/v1/images/<id>`), à mettre dans `photos`, `logoUrl`, `photoUrl`…
   * `privee` (pièce d'identité d'un livreur) : servie seulement à son propriétaire et aux admins.
   */
  async enregistrer(moi: Identite, corps: unknown) {
    const proprietaire = exiger(moi);
    const c = (typeof corps === 'object' && corps !== null ? corps : {}) as Record<string, unknown>;
    if (!TYPES.includes(c.type as TypeImage)) throw validation({ type: 'VALEUR_NON_PERMISE' });
    if (typeof c.contenu !== 'string' || !c.contenu) throw validation({ contenu: 'REQUIS' });
    const brut = c.contenu.replace(/^data:[^,]*,/, '');
    const octets = Buffer.from(brut, 'base64');
    if (octets.length === 0) throw validation({ contenu: 'BASE64_ATTENDU' });
    if (octets.length > TAILLE_MAX_IMAGE) throw validation({ contenu: 'TROP_LOURD' });
    const reel = typeReel(octets);
    if (!reel || reel !== c.type) throw validation({ contenu: 'IMAGE_INVALIDE' });
    const id = randomUUID();
    const f: Fichier = { id, genre: 'image', privee: c.privee === true };
    await this.stockage.ranger(f, octets, reel, async (bd, r) => {
      await bd.query(
        `INSERT INTO images (id, proprietaire_id, type_mime, octets, cloudinary_cloud, taille, privee)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        [id, proprietaire, reel, r.octets, r.cloudinary_cloud, octets.length, f.privee],
      );
    });
    return { id, url: `/api/v1/images/${id}`, type: reel, taille: octets.length };
  }

  /** Renvoie les octets, ou `adresse` pour une image publique que le CDN de Cloudinary sert mieux. */
  async lire(id: string, moi: Identite) {
    if (!estUuid(id)) throw imageIntrouvable();
    const { rows } = await this.base.query<
      Rangement & { id: string; type_mime: string; privee: boolean; proprietaire_id: string }
    >(
      `SELECT id, type_mime, octets, cloudinary_cloud, privee, proprietaire_id
       FROM images WHERE id = $1`,
      [id],
    );
    const img = rows[0];
    if (!img) throw imageIntrouvable();
    if (img.privee && !estAdmin(moi) && moi.utilisateurId !== img.proprietaire_id)
      throw imageIntrouvable();
    const f: Fichier = { id: img.id, genre: 'image', privee: img.privee };
    // Lecture avec un jeton : pas de redirection, il ne doit pas partir vers un autre serveur.
    if (img.cloudinary_cloud !== null && !img.privee && !moi.utilisateurId)
      return { adresse: adressePublique(img.cloudinary_cloud, f, img.type_mime) };
    return {
      type: img.type_mime,
      privee: img.privee,
      octets: await this.stockage.lire(f, img.type_mime, img),
    };
  }
}

@Controller('images')
export class ImagesController {
  constructor(@Inject(ImagesService) private readonly images: ImagesService) {}

  @Post()
  envoyer(@Moi() moi: Identite, @Body() corps: unknown) {
    return this.images.enregistrer(moi, corps);
  }

  @Get(':id')
  async lire(@Param('id') id: string, @Moi() moi: Identite, @Res() res: Response) {
    const img = await this.images.lire(id, moi);
    // `Origin` : la passerelle remplace son propre `Vary` par celui-ci.
    res.setHeader('Vary', 'Origin, Authorization');
    if ('adresse' in img) {
      res.setHeader('Cache-Control', CACHE_REDIRECTION);
      res.redirect(302, img.adresse!);
      return;
    }
    res.setHeader('Content-Type', img.type);
    // Une image ne change jamais (nouvelle photo = nouvel id) : cache long sauf pour les privées.
    res.setHeader(
      'Cache-Control',
      img.privee ? 'private, no-store' : 'public, max-age=31536000, immutable',
    );
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.end(img.octets);
  }
}
