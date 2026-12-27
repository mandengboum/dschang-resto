import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../api/erreur_api.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'composants.dart';
import 'photos.dart' show adresseImage;

/// Taille maximale acceptée par le serveur.
const tailleMaxVideo = 20 * 1024 * 1024;

/// Vidéo choisie dans la galerie ou filmée, pas encore envoyée.
class VideoChoisie {
  const VideoChoisie(this.octets, this.type);
  final Uint8List octets;

  /// `video/mp4` (y compris les `.mov` d'iPhone) ou `video/webm`.
  final String type;
}

/// Choix d'une vidéo ; remplacé dans les tests.
abstract interface class SelecteurVideo {
  /// `null` si la personne annule. Lance `FICHIER_TROP_LOURD` ou `VIDEO_INVALIDE` ([ErreurApi]).
  Future<VideoChoisie?> choisir({bool camera = false});
}

class SelecteurVideoAppareil implements SelecteurVideo {
  final _picker = ImagePicker();

  @override
  Future<VideoChoisie?> choisir({bool camera = false}) async {
    final f = await _picker.pickVideo(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxDuration: const Duration(seconds: 30),
    );
    if (f == null) return null;
    // Taille vérifiée avant de lire le fichier : une longue vidéo saturerait la mémoire du téléphone.
    if (await f.length() > tailleMaxVideo) throw const ErreurApi('FICHIER_TROP_LOURD');
    final octets = await f.readAsBytes();
    final type = typeVideo(octets);
    if (type == null) throw const ErreurApi('VIDEO_INVALIDE');
    return VideoChoisie(octets, type);
  }
}

final selecteurVideoProvider = Provider<SelecteurVideo>((ref) => SelecteurVideoAppareil());

/// Type d'une vidéo d'après ses premiers octets, comme le serveur.
String? typeVideo(Uint8List o) {
  if (o.length > 12 && latin1.decode(o.sublist(4, 8)) == 'ftyp') return 'video/mp4';
  if (o.length > 4 && o[0] == 0x1a && o[1] == 0x45 && o[2] == 0xdf && o[3] == 0xa3) return 'video/webm';
  return null;
}

/// Ouvre le choix galerie / caméra, puis renvoie la vidéo choisie.
Future<VideoChoisie?> demanderVideo(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final selecteur = ref.read(selecteurVideoProvider);
  final camera = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.video_library_outlined),
            title: Text(l.photoGalerie),
            onTap: () => Navigator.of(c).pop(false),
          ),
          ListTile(
            leading: const Icon(Icons.videocam_outlined),
            title: Text(l.videoFilmer),
            onTap: () => Navigator.of(c).pop(true),
          ),
        ],
      ),
    ),
  );
  if (camera == null) return null;
  return selecteur.choisir(camera: camera);
}

/// Case de la vidéo de présentation dans la fiche : ajouter, regarder, changer ou retirer.
class CaseVideo extends StatelessWidget {
  const CaseVideo({
    super.key,
    required this.url,
    this.progres,
    required this.onChoisir,
    required this.onRegarder,
    required this.onRetirer,
  });

  final String? url;

  /// Avancement de l'envoi (0 à 1), `null` hors envoi.
  final double? progres;
  final VoidCallback onChoisir;
  final VoidCallback onRegarder;
  final VoidCallback onRetirer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final envoi = progres != null;
    return Material(
      color: Couleurs.brume,
      borderRadius: BorderRadius.circular(Rayons.champ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: envoi ? null : (url == null ? onChoisir : onRegarder),
        child: Padding(
          padding: const EdgeInsets.all(Espace.e12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: url == null ? Couleurs.indigoClair : Couleurs.indigo,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      url == null ? Icons.video_call_outlined : Icons.play_arrow_rounded,
                      color: url == null ? Couleurs.indigo : Couleurs.blanc,
                    ),
                  ),
                  const SizedBox(width: Espace.e12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          envoi
                              ? l.videoEnvoi((progres! * 100).round())
                              : url == null
                              ? l.videoAjouter
                              : l.videoRegarder,
                          style: texte(15, graisse: 600),
                        ),
                        Text(l.videoLimite, style: texte(12, couleur: Couleurs.gris)),
                      ],
                    ),
                  ),
                  if (url != null && !envoi) ...[
                    IconButton(tooltip: l.videoChanger, onPressed: onChoisir, icon: const Icon(Icons.sync_rounded)),
                    IconButton(
                      tooltip: l.videoRetirer,
                      onPressed: onRetirer,
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ],
              ),
              if (envoi) ...[
                const SizedBox(height: Espace.e12),
                LinearProgressIndicator(value: progres! >= 1 ? null : progres),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lecteur simple : lecture, pause et avance. La vidéo n'est chargée qu'à l'affichage du lecteur,
/// jamais dans les listes, pour ne pas consommer le forfait des clients.
class LecteurVideo extends StatefulWidget {
  const LecteurVideo({super.key, required this.url});
  final String url;

  @override
  State<LecteurVideo> createState() => _EtatLecteurVideo();
}

class _EtatLecteurVideo extends State<LecteurVideo> {
  late VideoPlayerController _c;
  bool _echec = false;

  @override
  void initState() {
    super.initState();
    _ouvrir();
  }

  Future<void> _ouvrir() async {
    final c = _c = VideoPlayerController.networkUrl(Uri.parse(adresseImage(widget.url)));
    try {
      await c.initialize();
      if (!mounted) return;
      setState(() {});
      // Le navigateur peut refuser la lecture automatique : le bouton reste affiché.
      await c.play();
    } catch (_) {
      if (mounted && !c.value.isInitialized) setState(() => _echec = true);
    }
  }

  void _reessayer() {
    _c.dispose();
    setState(() => _echec = false);
    _ouvrir();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_echec) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off_outlined, color: Couleurs.blanc, size: 36),
            const SizedBox(height: Espace.e12),
            Text(
              l.videoIllisible,
              textAlign: TextAlign.center,
              style: texte(15, couleur: Couleurs.blanc),
            ),
            const SizedBox(height: Espace.e12),
            TextButton(
              onPressed: _reessayer,
              child: Text(l.actionReessayer, style: texte(15, graisse: 700, couleur: Couleurs.safran)),
            ),
          ],
        ),
      );
    }
    return ValueListenableBuilder(
      valueListenable: _c,
      builder: (context, v, _) {
        if (!v.isInitialized) return const Center(child: CircularProgressIndicator(color: Couleurs.blanc));
        return Center(
          child: AspectRatio(
            aspectRatio: v.aspectRatio,
            child: Stack(
              alignment: Alignment.center,
              children: [
                VideoPlayer(_c),
                Positioned.fill(
                  child: Semantics(
                    button: true,
                    label: v.isPlaying ? l.videoPause : l.videoLecture,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => v.isPlaying ? _c.pause() : _c.play(),
                    ),
                  ),
                ),
                if (v.isBuffering && v.isPlaying)
                  const IgnorePointer(child: CircularProgressIndicator(color: Couleurs.blanc))
                else if (!v.isPlaying)
                  const IgnorePointer(child: PastilleLecture(taille: 64)),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: VideoProgressIndicator(
                    _c,
                    allowScrubbing: true,
                    padding: const EdgeInsets.symmetric(vertical: Espace.e12),
                    colors: const VideoProgressColors(playedColor: Couleurs.safran),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Rond « lecture » posé sur une vidéo.
class PastilleLecture extends StatelessWidget {
  const PastilleLecture({super.key, this.taille = 40});
  final double taille;

  @override
  Widget build(BuildContext context) => Container(
    width: taille,
    height: taille,
    decoration: const BoxDecoration(color: Couleurs.safran, shape: BoxShape.circle),
    child: Icon(Icons.play_arrow_rounded, color: Couleurs.encre, size: taille * 0.65),
  );
}
