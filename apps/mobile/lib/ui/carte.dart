import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/modeles.dart';
import '../etat/localisation.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'composants.dart';

/// Fond de carte. Par défaut les tuiles publiques d'OpenStreetMap : gratuites et sans clé, mais sans
/// garantie de service. Changer de fournisseur ne demande que `--dart-define=CARTE_TUILES_URL=...`.
/// Règles d'usage : https://operations.osmfoundation.org/policies/tiles/
const urlTuiles = String.fromEnvironment(
  'CARTE_TUILES_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);

/// L'app s'identifie auprès du serveur de tuiles (exigé par OpenStreetMap). Sur le web, le navigateur
/// envoie sa propre identité et n'accepte pas cet en-tête.
TileProvider _tuilesReseau() =>
    NetworkTileProvider(headers: kIsWeb ? null : {'User-Agent': 'DschangSaveurs (cm.dschangsaveurs.dschang_saveurs)'});

/// Remplacé dans les tests, qui n'ont pas de réseau.
final fournisseurTuilesProvider = Provider<TileProvider Function()>((ref) => _tuilesReseau);

LatLng versLatLng(Position p) => LatLng(p.lat, p.lng);

/// Point affiché sur la carte.
class Repere {
  const Repere({
    required this.position,
    required this.icone,
    required this.libelle,
    this.couleur = Couleurs.indigo,
    this.couleurIcone = Couleurs.blanc,
    this.taille = 36,
    this.onTap,
  });
  final Position position;
  final IconData icone;

  /// Lu par les lecteurs d'écran.
  final String libelle;
  final Color couleur;
  final Color couleurIcone;
  final double taille;
  final VoidCallback? onTap;
}

/// Carte OpenStreetMap avec des repères. Se recadre sur les repères tant que l'utilisateur ne l'a pas déplacée.
class CarteOsm extends ConsumerStatefulWidget {
  const CarteOsm({
    super.key,
    this.reperes = const [],
    this.trajet = const [],
    this.marges = EdgeInsets.zero,
    this.centre = centreDschang,
    this.zoom = 14.5,
    this.controleur,
    this.cadrer = true,
  });

  final List<Repere> reperes;

  /// Ligne pointillée à vol d'oiseau (ce n'est pas un itinéraire).
  final List<Position> trajet;

  /// Parties de la carte cachées par d'autres éléments de l'écran.
  final EdgeInsets marges;
  final Position centre;
  final double zoom;
  final MapController? controleur;
  final bool cadrer;

  @override
  ConsumerState<CarteOsm> createState() => _EtatCarteOsm();
}

class _EtatCarteOsm extends ConsumerState<CarteOsm> {
  MapController? _interne;
  MapController get _carte => widget.controleur ?? (_interne ??= MapController());
  late final TileProvider _tuiles = ref.read(fournisseurTuilesProvider)();
  bool _prete = false;
  bool _deplacee = false;

  Set<Position> _points(CarteOsm w) => {for (final r in w.reperes) r.position};

  @override
  void didUpdateWidget(CarteOsm old) {
    super.didUpdateWidget(old);
    final avant = _points(old), apres = _points(widget);
    if (avant.length != apres.length || !avant.containsAll(apres)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _cadrer());
    }
  }

  @override
  void dispose() {
    _interne?.dispose();
    super.dispose();
  }

  void _cadrer() {
    if (!mounted || !_prete || _deplacee || !widget.cadrer) return;
    final points = _points(widget).map(versLatLng).toList();
    if (points.isEmpty) return;
    _carte.fitCamera(
      CameraFit.coordinates(coordinates: points, padding: widget.marges + const EdgeInsets.all(40), maxZoom: 16),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FlutterMap(
      mapController: _carte,
      options: MapOptions(
        initialCenter: versLatLng(widget.centre),
        initialZoom: widget.zoom,
        minZoom: 5,
        maxZoom: 19,
        backgroundColor: const Color(0xFFE9EDE6),
        // Pas de rotation : le nord reste en haut, les repères restent lisibles.
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
        onMapReady: () {
          _prete = true;
          WidgetsBinding.instance.addPostFrameCallback((_) => _cadrer());
        },
        onPositionChanged: (_, geste) => _deplacee = _deplacee || geste,
      ),
      children: [
        TileLayer(urlTemplate: urlTuiles, maxNativeZoom: 19, tileProvider: _tuiles),
        if (widget.trajet.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [for (final p in widget.trajet) versLatLng(p)],
                color: Couleurs.indigo,
                strokeWidth: 5,
                pattern: const StrokePattern.dotted(),
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            for (final r in widget.reperes)
              Marker(
                point: versLatLng(r.position),
                width: Tailles.zoneTactileMin,
                height: Tailles.zoneTactileMin,
                child: _Pastille(r),
              ),
          ],
        ),
        Padding(
          padding: widget.marges,
          child: SimpleAttributionLayer.singleLink(
            text: l.carteAttribution,
            textStyle: texte(11),
            backgroundColor: const Color(0xCCFFFFFF),
            onTap: () => unawaited(
              launchUrl(
                Uri.parse('https://www.openstreetmap.org/copyright'),
                mode: LaunchMode.externalApplication,
              ).catchError((Object _) => false),
            ),
          ),
        ),
      ],
    );
  }
}

class _Pastille extends StatelessWidget {
  const _Pastille(this.repere);
  final Repere repere;

  @override
  Widget build(BuildContext context) => Semantics(
    label: repere.libelle,
    button: repere.onTap != null,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: repere.onTap,
      child: Center(
        child: Container(
          width: repere.taille,
          height: repere.taille,
          decoration: BoxDecoration(
            color: repere.couleur,
            shape: BoxShape.circle,
            border: Border.all(color: Couleurs.blanc, width: 3),
            boxShadow: ombreCarteFlottante,
          ),
          child: Icon(repere.icone, size: repere.taille * 0.5, color: repere.couleurIcone),
        ),
      ),
    ),
  );
}

/// Repères communs aux écrans.
Repere repereRestaurant(Position p, String nom, {bool choisi = false, VoidCallback? onTap}) => Repere(
  position: p,
  icone: Icons.restaurant_rounded,
  libelle: nom,
  couleur: choisi ? Couleurs.piment : Couleurs.indigo,
  taille: choisi ? 44 : 36,
  onTap: onTap,
);

Repere repereLivreur(AppLocalizations l, Position p) => Repere(
  position: p,
  icone: Icons.delivery_dining_rounded,
  libelle: l.repereLivreur,
  couleur: Couleurs.safran,
  couleurIcone: Couleurs.encre,
  taille: 42,
);

Repere repereAdresse(Position p, String libelle) =>
    Repere(position: p, icone: Icons.home_rounded, libelle: libelle, couleur: Couleurs.piment);

Repere repereMoi(AppLocalizations l, Position p) =>
    Repere(position: p, icone: Icons.person_rounded, libelle: l.repereVous, couleur: Couleurs.feuille, taille: 32);

/// « 350 m », « 1,2 km ».
String formaterDistance(AppLocalizations l, double metres) {
  if (metres < 1000) return l.distanceMetres('${(metres / 10).round() * 10}');
  final km = (metres / 1000).toStringAsFixed(1);
  return l.distanceKm(l.localeName == 'fr' ? km.replaceAll('.', ',') : km);
}

/// Affiche pourquoi la position est impossible, avec un accès aux réglages si cela peut aider.
String messageLocalisation(AppLocalizations l, ProblemeLocalisation p) => switch (p) {
  ProblemeLocalisation.desactivee => l.localisationDesactivee,
  ProblemeLocalisation.refusee => l.localisationRefusee,
  ProblemeLocalisation.bloquee => l.localisationBloquee,
  ProblemeLocalisation.indisponible => l.localisationIndisponible,
};

void signalerLocalisation(BuildContext context, WidgetRef ref, ProblemeLocalisation p) {
  final l = AppLocalizations.of(context);
  final service = ref.read(serviceLocalisationProvider);
  final reglages = !kIsWeb && (p == ProblemeLocalisation.desactivee || p == ProblemeLocalisation.bloquee);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(messageLocalisation(l, p)),
        action: reglages
            ? SnackBarAction(label: l.actionOuvrirReglages, onPressed: () => service.ouvrirReglages(p))
            : null,
      ),
    );
}

/// Situe l'utilisateur dans Dschang. Renvoie `null`, après un message, si c'est impossible ou s'il est loin.
Future<Position?> situerDansLaVille(BuildContext context, WidgetRef ref) async {
  try {
    final p = await ref.read(maPositionProvider.notifier).situer();
    if (dansLaVille(p)) return p;
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).carteHorsZone)));
    }
  } on ErreurLocalisation catch (e) {
    if (context.mounted) signalerLocalisation(context, ref, e.probleme);
  }
  return null;
}
