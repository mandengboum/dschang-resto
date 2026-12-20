import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../api/api_dschang.dart';
import '../api/modeles_sprint2.dart';

/// Configuration Firebase, fournie au build (valeurs non secrètes, voir docs/configuration.md) :
/// `--dart-define=FIREBASE_API_KEY=… FIREBASE_APP_ID=… FIREBASE_SENDER_ID=… FIREBASE_PROJECT_ID=…`
/// et, pour le web, `FIREBASE_VAPID_KEY`. Absente : aucune notification push, la boîte reste disponible.
class ConfigFirebase {
  const ConfigFirebase({
    this.apiKey = const String.fromEnvironment('FIREBASE_API_KEY'),
    this.appId = const String.fromEnvironment('FIREBASE_APP_ID'),
    this.senderId = const String.fromEnvironment('FIREBASE_SENDER_ID'),
    this.projectId = const String.fromEnvironment('FIREBASE_PROJECT_ID'),
    this.vapidKey = const String.fromEnvironment('FIREBASE_VAPID_KEY'),
  });

  final String apiKey;
  final String appId;
  final String senderId;
  final String projectId;
  final String vapidKey;

  bool get complete => apiKey.isNotEmpty && appId.isNotEmpty && senderId.isNotEmpty && projectId.isNotEmpty;
}

/// Source des jetons d'appareil : Firebase Cloud Messaging en vrai, un double dans les tests.
abstract interface class SourcePush {
  /// Demande l'autorisation et renvoie le jeton de l'appareil, ou `null` si refusé ou indisponible.
  Future<String?> jeton();

  /// Nouveaux jetons émis par Firebase (rotation).
  Stream<String> get renouvellements;
}

class SourcePushFirebase implements SourcePush {
  SourcePushFirebase(this.config);
  final ConfigFirebase config;
  Future<FirebaseMessaging?>? _pret;

  Future<FirebaseMessaging?> _initialiser() => _pret ??= () async {
        try {
          if (Firebase.apps.isEmpty) {
            await Firebase.initializeApp(
              options: FirebaseOptions(
                apiKey: config.apiKey,
                appId: config.appId,
                messagingSenderId: config.senderId,
                projectId: config.projectId,
              ),
            );
          }
          return FirebaseMessaging.instance;
        } catch (e) {
          debugPrint('Push : Firebase indisponible ($e)');
          return null;
        }
      }();

  @override
  Future<String?> jeton() async {
    final m = await _initialiser();
    if (m == null) return null;
    try {
      final r = await m.requestPermission();
      if (r.authorizationStatus == AuthorizationStatus.denied) return null;
      if (kIsWeb && config.vapidKey.isEmpty) return null;
      // Jeton d'enregistrement classique : c'est ce que le service Notifications envoie à l'API FCM v1.
      // L'API par identifiant d'installation (register/onRegistered) exige un réglage natif en plus.
      // ignore: deprecated_member_use
      return await m.getToken(vapidKey: kIsWeb ? config.vapidKey : null);
    } catch (e) {
      // Navigateur sans service worker, Play Services absents… : pas de push, l'app continue.
      debugPrint('Push : jeton indisponible ($e)');
      return null;
    }
  }

  @override
  Stream<String> get renouvellements async* {
    final m = await _initialiser();
    // ignore: deprecated_member_use
    if (m != null) yield* m.onTokenRefresh;
  }
}

/// Plateforme envoyée avec le jeton (`POST /appareils`).
Plateforme plateformeCourante() {
  if (kIsWeb) return Plateforme.web;
  return defaultTargetPlatform == TargetPlatform.iOS ? Plateforme.ios : Plateforme.android;
}

/// Enregistre l'appareil auprès du service Notifications après la connexion, suit la rotation
/// du jeton, et l'oublie à la déconnexion. Toute erreur est silencieuse : le push est un plus.
class EnregistreurAppareil {
  EnregistreurAppareil(this._source, {Plateforme Function()? plateforme})
      : _plateforme = plateforme ?? plateformeCourante;

  final SourcePush? _source;
  final Plateforme Function() _plateforme;
  String? _jeton;
  StreamSubscription<String>? _rotation;

  String? get jetonEnregistre => _jeton;

  Future<void> enregistrer(ApiDschang api) async {
    final source = _source;
    if (source == null) return;
    try {
      final jeton = await source.jeton();
      if (jeton == null || jeton.isEmpty) return;
      await api.enregistrerAppareil(jeton, _plateforme());
      _jeton = jeton;
      await _rotation?.cancel();
      _rotation = source.renouvellements.listen((nouveau) async {
        try {
          await api.enregistrerAppareil(nouveau, _plateforme());
          _jeton = nouveau;
        } catch (_) {}
      });
    } catch (e) {
      debugPrint('Push : enregistrement de l\'appareil impossible ($e)');
    }
  }

  /// À appeler avant de fermer la session (la requête a encore besoin du jeton d'accès).
  Future<void> oublier(ApiDschang api) async {
    await _rotation?.cancel();
    _rotation = null;
    final jeton = _jeton;
    _jeton = null;
    if (jeton == null) return;
    try {
      await api.oublierAppareil(jeton);
    } catch (_) {}
  }
}
