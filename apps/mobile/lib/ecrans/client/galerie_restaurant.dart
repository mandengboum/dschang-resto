import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/videos.dart';
import '../../ui/visionneuse.dart';

/// Ce que le restaurateur a mis sur sa fiche : description, vidéo et photos.
/// N'affiche rien pour une fiche sans ces éléments.
class PresentationRestaurant extends StatelessWidget {
  const PresentationRestaurant({super.key, required this.restaurant});
  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = restaurant;
    final medias = [if (r.videoUrl != null) Media.video(r.videoUrl!), for (final p in r.photos) Media.photo(p)];
    // Une seule photo est déjà en couverture : la galerie n'apporte rien.
    final galerie = r.videoUrl != null || r.photos.length > 1;
    final description = r.description?.trim() ?? '';
    if (!galerie && description.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: Espace.e14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (description.isNotEmpty) Text(description, style: texte(14, couleur: Couleurs.gris)),
          if (galerie) ...[
            if (description.isNotEmpty) const SizedBox(height: Espace.e12),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: medias.length,
                separatorBuilder: (_, _) => const SizedBox(width: Espace.e8),
                itemBuilder: (_, i) => _Vignette(
                  media: medias[i],
                  // La vidéo n'est pas chargée ici : la couverture sert d'aperçu.
                  apercu: medias[i].video ? r.photos.firstOrNull : medias[i].url,
                  graine: r.nom,
                  libelle: medias[i].video ? l.videoRegarder : l.galerieOuvrir(i + 1, medias.length),
                  onTap: () => ouvrirVisionneuse(context, medias, debut: i),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Vignette extends StatelessWidget {
  const _Vignette({
    required this.media,
    required this.apercu,
    required this.graine,
    required this.libelle,
    required this.onTap,
  });
  final Media media;
  final String? apercu;
  final String graine;
  final String libelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final largeur = media.video ? 160.0 : 128.0;
    return Semantics(
      button: true,
      label: libelle,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Visuel(url: apercu, largeur: largeur, hauteur: 96, rayon: Rayons.champ, graine: graine),
          if (media.video) ...[
            Container(
              width: largeur,
              height: 96,
              decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(Rayons.champ)),
            ),
            const PastilleLecture(),
          ],
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(borderRadius: BorderRadius.circular(Rayons.champ), onTap: onTap),
            ),
          ),
        ],
      ),
    );
  }
}
