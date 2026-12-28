import type { Acces, Filter } from '@resto/base-mongo';
import type {
  DocAEffacer,
  DocImage,
  DocMorceau,
  DocRestaurant,
  DocVideo,
} from '../db/collections.js';

// Seuls endroits qui suppriment une image ou une vidéo : aucune suppression (compte supprimé, vidéo
// remplacée…) ne peut oublier la copie envoyée sur Cloudinary.

async function inscrireAEffacer(
  tx: Acces,
  genre: DocAEffacer['genre'],
  fichiers: { _id: string; cloudinary_cloud: string | null; privee?: boolean }[],
) {
  for (const f of fichiers)
    if (f.cloudinary_cloud !== null)
      await tx.col<DocAEffacer>('cloudinary_a_effacer').modifier(
        { _id: f._id },
        {
          $set: {
            genre,
            cloud: f.cloudinary_cloud,
            privee: f.privee ?? false,
            a_partir_de: new Date(),
          },
        },
        { upsert: true },
      );
}

export async function effacerImages(tx: Acces, filtre: Filter<DocImage>): Promise<void> {
  const images = tx.col<DocImage>('images');
  const l = await images.trouver(filtre, { projection: { octets: 0 } });
  if (!l.length) return;
  await images.effacerTous({ _id: { $in: l.map((i) => i._id) } });
  await inscrireAEffacer(tx, 'image', l);
}

/** Les fiches qui montraient ces vidéos n'en ont plus. */
export async function effacerVideos(tx: Acces, filtre: Filter<DocVideo>): Promise<void> {
  const videos = tx.col<DocVideo>('videos');
  const l = await videos.trouver(filtre);
  if (!l.length) return;
  const ids = l.map((v) => v._id);
  await videos.effacerTous({ _id: { $in: ids } });
  await tx.col<DocMorceau>('videos_morceaux').effacerTous({ video_id: { $in: ids } });
  await tx
    .col<DocRestaurant>('restaurants')
    .modifierTous({ video_id: { $in: ids } }, { $set: { video_id: null } });
  await inscrireAEffacer(tx, 'video', l);
}
