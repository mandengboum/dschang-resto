import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:latlong2/latlong.dart' show Distance, LatLng;

import '../api/erreur_api.dart';
import '../api/modeles.dart';
import '../api/modeles_sprint2.dart';
import 'fournisseurs.dart';

/// Centre de la carte par défaut (centre-ville de Dschang).
const centreDschang = Position(5.4449, 10.0545);

/// Au-delà, l'utilisateur est considéré hors de la ville : les distances n'auraient pas de sens.
const rayonVilleMetres = 30000.0;

double distanceMetres(Position a, Position b) => const Distance().distance(LatLng(a.lat, a.lng), LatLng(b.lat, b.lng));

bool dansLaVille(Position p) => distanceMetres(p, centreDschang) <= rayonVilleMetres;

enum ProblemeLocalisation { desactivee, refusee, bloquee, indisponible }

class ErreurLocalisation implements Exception {
  const ErreurLocalisation(this.probleme);
  final ProblemeLocalisation probleme;
}

/// GPS de l'appareil. Interface remplaçable dans les tests.
abstract interface class ServiceLocalisation {
  /// Vrai si l'autorisation est déjà donnée et le GPS allumé. Ne demande rien à l'utilisateur.
  Future<bool> prete();

  /// Demande l'autorisation si besoin ; lève [ErreurLocalisation] si la position est impossible.
  Future<Position> positionActuelle();

  /// Positions successives, app ouverte. L'autorisation doit déjà être donnée.
  Stream<Position> suivre();

  /// Ouvre les réglages utiles pour [probleme].
  Future<void> ouvrirReglages(ProblemeLocalisation probleme);
}

class ServiceLocalisationAppareil implements ServiceLocalisation {
  static Position _depuis(geo.Position p) => Position(p.latitude, p.longitude);

  static bool _accordee(geo.LocationPermission p) =>
      p == geo.LocationPermission.always || p == geo.LocationPermission.whileInUse;

  @override
  Future<bool> prete() async {
    try {
      return _accordee(await geo.Geolocator.checkPermission()) && await geo.Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Position> positionActuelle() async {
    try {
      if (!await geo.Geolocator.isLocationServiceEnabled()) {
        throw const ErreurLocalisation(ProblemeLocalisation.desactivee);
      }
      var p = await geo.Geolocator.checkPermission();
      if (p == geo.LocationPermission.denied) p = await geo.Geolocator.requestPermission();
      if (p == geo.LocationPermission.deniedForever) {
        throw const ErreurLocalisation(ProblemeLocalisation.bloquee);
      }
      if (p == geo.LocationPermission.denied) throw const ErreurLocalisation(ProblemeLocalisation.refusee);
      return _depuis(
        await geo.Geolocator.getCurrentPosition(
          locationSettings: const geo.LocationSettings(
            accuracy: geo.LocationAccuracy.high,
            timeLimit: Duration(seconds: 20),
          ),
        ),
      );
    } on ErreurLocalisation {
      rethrow;
    } on geo.PermissionDeniedException {
      throw const ErreurLocalisation(ProblemeLocalisation.refusee);
    } catch (_) {
      throw const ErreurLocalisation(ProblemeLocalisation.indisponible);
    }
  }

  @override
  Stream<Position> suivre() => geo.Geolocator.getPositionStream(
    locationSettings: const geo.LocationSettings(accuracy: geo.LocationAccuracy.high, distanceFilter: 10),
  ).map(_depuis);

  @override
  Future<void> ouvrirReglages(ProblemeLocalisation probleme) async {
    if (kIsWeb) return;
    probleme == ProblemeLocalisation.desactivee
        ? await geo.Geolocator.openLocationSettings()
        : await geo.Geolocator.openAppSettings();
  }
}

final serviceLocalisationProvider = Provider<ServiceLocalisation>((ref) => ServiceLocalisationAppareil());

/// Dernière position connue de l'utilisateur. Gardée en mémoire seulement, jamais envoyée au serveur.
class MaPosition extends Notifier<Position?> {
  @override
  Position? build() => null;

  Future<Position> situer() async {
    final p = await ref.read(serviceLocalisationProvider).positionActuelle();
    if (ref.mounted) state = p;
    return p;
  }
}

final maPositionProvider = NotifierProvider<MaPosition, Position?>(MaPosition.new);

/// Tous les restaurants validés qui ont indiqué leur position.
final restaurantsCarteProvider = FutureProvider.autoDispose<List<RestaurantResume>>((ref) async {
  final api = ref.watch(apiProvider);
  final tous = <RestaurantResume>[];
  for (var page = 1; ; page++) {
    final p = await api.listerRestaurants(page: page, taillePage: 50);
    tous.addAll(p.elements);
    if (p.elements.isEmpty || tous.length >= p.total) break;
  }
  return tous.where((r) => r.position != null).toList();
});

/// Restaurants du plus proche au plus loin de [depuis] (ordre inchangé si `null`).
List<(RestaurantResume, double?)> trierParDistance(List<RestaurantResume> liste, Position? depuis) {
  final r = [for (final x in liste) (x, depuis == null ? null : distanceMetres(depuis, x.position!))];
  if (depuis != null) r.sort((a, b) => a.$2!.compareTo(b.$2!));
  return r;
}

// ------------------------------------------------------- suivi par le client

/// Rythme de relecture de la position du livreur.
final intervalleSuiviProvider = Provider<Duration>((ref) => Duration(seconds: modeDemo ? 2 : 10));

/// Course d'une commande en livraison, relue régulièrement tant que l'écran de suivi est ouvert.
/// Une lecture qui échoue (réseau) est ignorée : la dernière position reste affichée.
final courseSuivieProvider = StreamProvider.autoDispose.family<Course, String>((ref, commandeId) {
  final api = ref.watch(apiProvider);
  final sortie = StreamController<Course>();
  var enCours = false;
  Future<void> lire() async {
    if (enCours) return;
    enCours = true;
    try {
      final c = await api.lireCourseCommande(commandeId);
      if (!sortie.isClosed) sortie.add(c);
    } catch (_) {
      // Course pas encore créée ou réseau coupé : nouvel essai au prochain passage.
    } finally {
      enCours = false;
    }
  }

  unawaited(lire());
  final minuteur = Timer.periodic(ref.watch(intervalleSuiviProvider), (_) => lire());
  ref.onDispose(() {
    minuteur.cancel();
    sortie.close();
  });
  return sortie.stream;
});

// ------------------------------------------------------- partage par le livreur

class EtatPartage {
  const EtatPartage({this.courseId, this.position});

  /// Course dont la position est partagée ; `null` : aucun partage.
  final String? courseId;
  final Position? position;
}

/// Envoie la position du livreur pendant sa course, au plus une fois par [rythme]. Le partage continue
/// si le livreur change d'écran ; il s'arrête à la fin de la course ou à la déconnexion.
class PartagePosition extends Notifier<EtatPartage> {
  static const rythme = Duration(seconds: 10);

  StreamSubscription<Position>? _gps;
  Timer? _minuteur;
  Position? _aEnvoyer;

  @override
  EtatPartage build() {
    ref.listen(sessionProvider.select((s) => s.connecte), (_, connecte) {
      if (!connecte) arreter();
    });
    ref.onDispose(_liberer);
    return const EtatPartage();
  }

  /// Reprend le partage sans rien demander si l'autorisation est déjà donnée.
  Future<void> reprendre(String courseId) async {
    if (state.courseId == courseId) return;
    if (await ref.read(serviceLocalisationProvider).prete() && ref.mounted) _lancer(courseId);
  }

  /// Demande l'autorisation puis partage. Lève [ErreurLocalisation] si c'est impossible.
  Future<void> demarrer(String courseId) async {
    final p = await ref.read(serviceLocalisationProvider).positionActuelle();
    if (!ref.mounted) return;
    _lancer(courseId);
    _recevoir(p);
  }

  void arreter() {
    _liberer();
    state = const EtatPartage();
  }

  void _liberer() {
    _gps?.cancel();
    _minuteur?.cancel();
    _gps = null;
    _minuteur = null;
    _aEnvoyer = null;
  }

  void _lancer(String courseId) {
    _liberer();
    state = EtatPartage(courseId: courseId);
    _gps = ref
        .read(serviceLocalisationProvider)
        .suivre()
        .listen(
          _recevoir,
          // GPS coupé ou autorisation retirée pendant la course.
          onError: (Object _) => arreter(),
        );
    _minuteur = Timer.periodic(rythme, (_) => _envoyer());
  }

  void _recevoir(Position p) {
    final premiere = state.position == null;
    state = EtatPartage(courseId: state.courseId, position: p);
    _aEnvoyer = p;
    if (premiere) _envoyer();
  }

  Future<void> _envoyer() async {
    final p = _aEnvoyer;
    final courseId = state.courseId;
    if (p == null || courseId == null) return;
    _aEnvoyer = null;
    try {
      await ref.read(apiProvider).envoyerPositionCourse(courseId, p);
    } catch (e) {
      if (!ref.mounted || state.courseId != courseId) return;
      if (e is ErreurApi && (e.statutHttp == 404 || e.statutHttp == 409)) {
        arreter(); // Course terminée ou retirée au livreur.
      } else {
        _aEnvoyer ??= p; // Réseau : renvoyée au prochain passage.
      }
    }
  }
}

final partagePositionProvider = NotifierProvider<PartagePosition, EtatPartage>(PartagePosition.new);
