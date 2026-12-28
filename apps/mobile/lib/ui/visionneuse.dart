import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'composants.dart';
import 'photos.dart' show imageDepuis;
import 'videos.dart';

/// Photo ou vidéo d'un restaurant.
class Media {
  const Media.photo(this.url) : video = false;
  const Media.video(this.url) : video = true;
  final String url;
  final bool video;
}

/// Ouvre les photos et la vidéo en plein écran, à partir de [debut].
Future<void> ouvrirVisionneuse(BuildContext context, List<Media> medias, {int debut = 0}) => showDialog<void>(
  context: context,
  builder: (_) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: _Visionneuse(medias: medias, debut: debut),
  ),
);

class _Visionneuse extends StatefulWidget {
  const _Visionneuse({required this.medias, required this.debut});
  final List<Media> medias;
  final int debut;

  @override
  State<_Visionneuse> createState() => _EtatVisionneuse();
}

class _EtatVisionneuse extends State<_Visionneuse> {
  late final _pages = PageController(initialPage: widget.debut);
  late int _i = widget.debut;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _aller(int i) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(i);
    } else {
      _pages.animateToPage(i, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  }

  Widget _bouton(IconData icone, String libelle, VoidCallback onPressed) => IconButton(
    tooltip: libelle,
    style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Couleurs.blanc),
    onPressed: onPressed,
    icon: Icon(icone),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final n = widget.medias.length;
    return SafeArea(
      child: Stack(
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: n,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (_, i) {
              final m = widget.medias[i];
              if (m.video) return LecteurVideo(url: m.url);
              return InteractiveViewer(
                child: Center(
                  child: imageDepuis(
                    m.url,
                    fit: BoxFit.contain,
                    repli: const Icon(Icons.broken_image_outlined, color: Couleurs.blanc, size: 36),
                  ),
                ),
              );
            },
          ),
          Positioned(
            top: Espace.e8,
            right: Espace.e8,
            child: _bouton(Icons.close_rounded, l.galerieFermer, () => Navigator.of(context).pop()),
          ),
          if (n > 1) ...[
            Positioned(
              top: Espace.e20,
              left: Espace.e16,
              child: Text('${_i + 1} / $n', style: texte(14, graisse: 600, couleur: Couleurs.blanc)),
            ),
            if (_i > 0)
              Positioned(
                left: Espace.e8,
                top: 0,
                bottom: 0,
                child: Center(child: _bouton(Icons.chevron_left_rounded, l.galeriePrecedent, () => _aller(_i - 1))),
              ),
            if (_i < n - 1)
              Positioned(
                right: Espace.e8,
                top: 0,
                bottom: 0,
                child: Center(child: _bouton(Icons.chevron_right_rounded, l.galerieSuivant, () => _aller(_i + 1))),
              ),
          ],
        ],
      ),
    );
  }
}
