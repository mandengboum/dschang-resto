import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart' show Widget;

import 'fournisseurs.dart' show modeDemo;
import 'plateforme/bouton_google.dart';

/// Identifiant client OAuth « Application Web » de Google Cloud, fourni au build :
/// `--dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com` (voir docs/configuration.md).
/// Il sert sur le web, et comme « serverClientId » sur Android et iOS pour obtenir le jeton.
const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

/// Identifiant client « iOS » (facultatif, seulement pour l'app iPhone).
const googleClientIdIos = String.fromEnvironment('GOOGLE_CLIENT_ID_IOS');

/// « Continuer avec Google » : obtient le jeton d'identité que le serveur vérifie.
abstract interface class ServiceGoogle {
  /// Faux si l'identifiant client n'est pas fourni : le bouton explique alors que c'est à configurer.
  bool get configure;

  /// Web : Google impose son bouton ([boutonSdk]) ; ailleurs l'app dessine le sien et appelle [connecter].
  bool get boutonSdkRequis;

  /// Ouvre la fenêtre Google ; renvoie le jeton d'identité, ou `null` si la personne annule.
  Future<String?> connecter();

  /// Jetons obtenus par le bouton du SDK (web).
  Stream<String> get jetons;

  Widget boutonSdk();
}

/// Mode démo : aucun appel à Google, un faux jeton ouvre un compte de démonstration.
class ServiceGoogleDemo implements ServiceGoogle {
  @override
  bool get configure => true;
  @override
  bool get boutonSdkRequis => false;
  @override
  Future<String?> connecter() async => 'jeton-google-demo';
  @override
  Stream<String> get jetons => const Stream.empty();
  @override
  Widget boutonSdk() => boutonGoogleSdk();
}

/// Connexion Google réelle (paquet google_sign_in 7).
class ServiceGoogleReel implements ServiceGoogle {
  ServiceGoogleReel({this.clientId = googleClientId, this.clientIdIos = googleClientIdIos});
  final String clientId;
  final String clientIdIos;
  Future<void>? _init;
  final _jetons = StreamController<String>.broadcast();

  @override
  bool get configure => clientId.isNotEmpty;

  @override
  bool get boutonSdkRequis => kIsWeb;

  Future<void> _initialiser() => _init ??= () async {
    final g = GoogleSignIn.instance;
    await g.initialize(
      clientId: kIsWeb ? clientId : (clientIdIos.isEmpty ? null : clientIdIos),
      serverClientId: kIsWeb ? null : clientId,
    );
    g.authenticationEvents.listen((e) {
      if (e is GoogleSignInAuthenticationEventSignIn) {
        final jeton = e.user.authentication.idToken;
        if (jeton != null) _jetons.add(jeton);
      }
    }, onError: (_) {});
  }();

  @override
  Stream<String> get jetons {
    if (configure) unawaited(_initialiser());
    return _jetons.stream;
  }

  @override
  Future<String?> connecter() async {
    await _initialiser();
    try {
      final compte = await GoogleSignIn.instance.authenticate();
      return compte.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  @override
  Widget boutonSdk() {
    unawaited(_initialiser());
    return boutonGoogleSdk();
  }
}

final serviceGoogleProvider = Provider<ServiceGoogle>((ref) => modeDemo ? ServiceGoogleDemo() : ServiceGoogleReel());
