import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../etat/fournisseurs.dart' show apiProvider, urlApi;
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'composants.dart';
import 'mouvement.dart';

/// Photo choisie dans la galerie ou prise avec l'appareil, pas encore envoyée.
class PhotoChoisie {
  const PhotoChoisie(this.octets, this.type);
  final Uint8List octets;

  /// `image/jpeg`, `image/png` ou `image/webp`.
  final String type;
}

/// Choix d'une photo ; remplacé dans les tests.
abstract interface class SelecteurPhoto {
  /// `null` si la personne annule.
  Future<PhotoChoisie?> choisir({bool camera = false});

  /// Plusieurs photos de la galerie, [max] au plus ; vide si la personne annule.
  Future<List<PhotoChoisie>> choisirPlusieurs({required int max});
}

/// Galerie ou appareil photo du téléphone (ou sélecteur de fichier sur le web). La photo est
/// réduite à 1600 px et recompressée avant l'envoi : elle reste bien en dessous de 2 Mo.
class SelecteurPhotoAppareil implements SelecteurPhoto {
  final _picker = ImagePicker();

  @override
  Future<PhotoChoisie?> choisir({bool camera = false}) async {
    final f = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
    );
    if (f == null) return null;
    return _lire(f);
  }

  @override
  Future<List<PhotoChoisie>> choisirPlusieurs({required int max}) async {
    // Le sélecteur multiple exige une limite d'au moins 2.
    if (max < 2) {
      final p = await choisir();
      return [?p];
    }
    final fichiers = await _picker.pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 80, limit: max);
    // La limite n'est pas respectée par tous les appareils.
    return [for (final f in fichiers.take(max)) await _lire(f)];
  }

  Future<PhotoChoisie> _lire(XFile f) async {
    final octets = await f.readAsBytes();
    return PhotoChoisie(octets, typeImage(octets) ?? 'image/jpeg');
  }
}

final selecteurPhotoProvider = Provider<SelecteurPhoto>((ref) => SelecteurPhotoAppareil());

/// Type d'une image d'après ses premiers octets.
String? typeImage(Uint8List o) {
  if (o.length > 3 && o[0] == 0xff && o[1] == 0xd8 && o[2] == 0xff) return 'image/jpeg';
  if (o.length > 8 && o[0] == 0x89 && o[1] == 0x50 && o[2] == 0x4e && o[3] == 0x47) return 'image/png';
  if (o.length > 12 && ascii.decode(o.sublist(0, 4), allowInvalid: true) == 'RIFF') return 'image/webp';
  return null;
}

/// Adresse affichable d'une image : les images envoyées sur la plateforme ont une adresse relative
/// (`/api/v1/images/<id>`), complétée ici avec l'adresse du serveur.
String adresseImage(String url, {String base = urlApi}) {
  if (!url.startsWith('/')) return url;
  final u = Uri.tryParse(base);
  if (u == null || !u.hasScheme) return url;
  return '${u.scheme}://${u.authority}$url';
}

/// Fond gris pendant le téléchargement, puis la photo apparaît en fondu (sans délai si elle est déjà en mémoire).
Widget _enFondu(BuildContext context, Widget image, int? trame, bool immediate) => immediate
    ? image
    : Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Couleurs.ligne),
          AnimatedOpacity(
            opacity: trame == null ? 0 : 1,
            duration: duree(context, Mouvement.moyen),
            curve: Mouvement.courbe,
            child: image,
          ),
        ],
      );

/// Image depuis une adresse https, une image de la plateforme, ou en mode démo une adresse `data:` ou un fichier de l'app.
Widget imageDepuis(String url, {BoxFit fit = BoxFit.cover, required Widget repli}) {
  if (url.startsWith('data:')) {
    final virgule = url.indexOf(',');
    try {
      return Image.memory(base64Decode(url.substring(virgule + 1)), fit: fit, errorBuilder: (_, _, _) => repli);
    } catch (_) {
      return repli;
    }
  }
  if (url.startsWith('assets/')) {
    return Image.asset(url, fit: fit, frameBuilder: _enFondu, errorBuilder: (_, _, _) => repli);
  }
  return Image.network(adresseImage(url), fit: fit, frameBuilder: _enFondu, errorBuilder: (_, _, _) => repli);
}

final _photoPriveeProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, url) => ref.watch(apiProvider).lireImage(url),
);

/// Photo réservée à certaines personnes (preuve d'un livreur ou d'un client), lue avec la session.
/// Un appui l'agrandit.
class PhotoPrivee extends ConsumerWidget {
  const PhotoPrivee({super.key, required this.url, required this.libelle});
  final String url;
  final String libelle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final photo = ref.watch(_photoPriveeProvider(url));
    final octets = photo.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: octets != null,
          label: libelle,
          child: InkWell(
            onTap: octets == null
                ? null
                : () => showDialog<void>(
                    context: context,
                    builder: (c) => Dialog(
                      child: InkWell(
                        onTap: () => Navigator.of(c).pop(),
                        child: InteractiveViewer(child: Image.memory(octets)),
                      ),
                    ),
                  ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Rayons.champ),
              child: Container(
                width: 96,
                height: 96,
                color: Couleurs.brume,
                alignment: Alignment.center,
                child: octets != null
                    ? Image.memory(octets, width: 96, height: 96, fit: BoxFit.cover)
                    : photo.hasError
                    ? Text(
                        l.photoIndisponible,
                        textAlign: TextAlign.center,
                        style: texte(11, couleur: Couleurs.gris),
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          ),
        ),
        const SizedBox(height: Espace.e4),
        Text(libelle, style: texte(12, couleur: Couleurs.gris)),
      ],
    );
  }
}

/// Ouvre le choix galerie / appareil photo, puis renvoie la photo choisie.
Future<PhotoChoisie?> demanderPhoto(BuildContext context, WidgetRef ref) async {
  final selecteur = ref.read(selecteurPhotoProvider);
  final camera = await _demanderSource(context);
  if (camera == null) return null;
  return selecteur.choisir(camera: camera);
}

/// Comme [demanderPhoto], avec un choix multiple dans la galerie ([max] photos au plus).
Future<List<PhotoChoisie>> demanderPhotos(BuildContext context, WidgetRef ref, {required int max}) async {
  final selecteur = ref.read(selecteurPhotoProvider);
  final camera = await _demanderSource(context);
  if (camera == null) return const [];
  if (!camera) return selecteur.choisirPlusieurs(max: max);
  final p = await selecteur.choisir(camera: true);
  return [?p];
}

/// `true` : appareil photo ; `false` : galerie ; `null` : annulé.
Future<bool?> _demanderSource(BuildContext context) {
  final l = AppLocalizations.of(context);
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l.photoGalerie),
            onTap: () => Navigator.of(c).pop(false),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(l.photoAppareil),
            onTap: () => Navigator.of(c).pop(true),
          ),
        ],
      ),
    ),
  );
}

/// Case d'une photo : aperçu (adresse ou photo locale) et bouton pour l'ajouter ou la changer.
class CasePhoto extends StatelessWidget {
  const CasePhoto({
    super.key,
    required this.libelle,
    this.url,
    this.locale,
    required this.onChoisir,
    this.onRetirer,
    this.onCouverture,
    this.taille = 96,
    this.rond = false,
    this.enCours = false,
  });

  final String libelle;
  final String? url;
  final PhotoChoisie? locale;
  final VoidCallback? onChoisir;
  final VoidCallback? onRetirer;

  /// Met cette photo en couverture ; `null` si elle y est déjà ou si ça n'a pas de sens.
  final VoidCallback? onCouverture;
  final double taille;
  final bool rond;
  final bool enCours;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final vide = Container(
      color: Couleurs.brume,
      child: const Center(child: Icon(Icons.add_a_photo_outlined, color: Couleurs.gris)),
    );
    final Widget apercu = locale != null
        ? Image.memory(locale!.octets, fit: BoxFit.cover)
        : url != null
        ? imageDepuis(url!, repli: vide)
        : vide;
    final aUnePhoto = locale != null || url != null;
    return SizedBox(
      width: taille + 8,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: aUnePhoto ? l.photoChanger(libelle) : l.photoAjouter(libelle),
            child: InkWell(
              onTap: enCours ? null : onChoisir,
              borderRadius: BorderRadius.circular(rond ? taille : 12),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(rond ? taille : 12),
                    child: SizedBox(width: taille, height: taille, child: apercu),
                  ),
                  if (enCours) const Positioned.fill(child: Center(child: CircularProgressIndicator(strokeWidth: 2.4))),
                  if (aUnePhoto && onCouverture != null && !enCours)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      child: IconButton(
                        tooltip: l.photoMettreEnCouverture,
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(backgroundColor: Couleurs.blanc.withValues(alpha: 0.9)),
                        onPressed: onCouverture,
                        icon: const Icon(Icons.star_outline_rounded, size: 16),
                      ),
                    ),
                  if (aUnePhoto && onRetirer != null && !enCours)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: IconButton(
                        tooltip: l.photoRetirer,
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(backgroundColor: Couleurs.blanc.withValues(alpha: 0.9)),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: onRetirer,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Espace.e4),
          Text(
            libelle,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: texte(12, couleur: Couleurs.gris),
          ),
        ],
      ),
    );
  }
}
