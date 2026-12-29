import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dschang_saveurs/api/api_http.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/reveil_serveur.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations.dart';
import 'package:dschang_saveurs/ui/bandeau_reveil.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Adaptateur implements HttpClientAdapter {
  _Adaptateur(this.repondre);
  final FutureOr<ResponseBody> Function(RequestOptions) repondre;
  final chemins = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? _, Future<void>? _) async {
    chemins.add(o.uri.toString());
    return repondre(o);
  }

  @override
  void close({bool force = false}) {}
}

class _SansJeton implements FournisseurJetons {
  @override
  String? get jetonAcces => null;
  @override
  Future<String?> rafraichir() async => null;
}

ResponseBody _ok() => ResponseBody.fromString(
  '{}',
  200,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);
DioException _delai(RequestOptions o) =>
    DioException.receiveTimeout(timeout: const Duration(seconds: 60), requestOptions: o);
DioException _coupure(RequestOptions o) => DioException.connectionError(requestOptions: o, reason: 'coupure');
final _erreurReseau = throwsA(isA<ErreurApi>().having((e) => e.code, 'code', ErreurApi.reseau));

void main() {
  ReveilServeur reveil(_Adaptateur a, {Duration patience = const Duration(minutes: 3), Duration? validite}) =>
      ReveilServeur(
        'https://api.test/api/v1',
        dio: Dio()..httpClientAdapter = a,
        patience: patience,
        pause: const Duration(milliseconds: 1),
        delaiAffichage: Duration.zero,
        validite: validite ?? const Duration(minutes: 10),
      );

  test('serveur endormi : /health est réessayé, puis la requête part une seule fois', () async {
    var essais = 0;
    final sante = _Adaptateur(
      (o) => switch (essais++) {
        0 => throw _delai(o),
        1 => throw _coupure(o),
        _ => _ok(),
      },
    );
    final requetes = _Adaptateur((_) => _ok());
    final api = ApiHttp(
      urlBase: 'https://api.test/api/v1',
      jetons: _SansJeton(),
      langue: () => 'fr',
      dio: Dio()..httpClientAdapter = requetes,
      reveil: reveil(sante),
    );
    await api.demanderCodeSms('+237690000001');
    expect(sante.chemins, List.filled(3, 'https://api.test/health'));
    expect(requetes.chemins, ['https://api.test/api/v1/auth/otp/demande']);

    await api.demanderCodeSms('+237690000001');
    expect(sante.chemins, hasLength(3), reason: 'le serveur vient de répondre');
  });

  test('téléphone sans réseau : erreur immédiate, la requête ne part pas', () async {
    final sante = _Adaptateur((o) => throw _coupure(o));
    final requetes = _Adaptateur((_) => _ok());
    final api = ApiHttp(
      urlBase: 'https://api.test/api/v1',
      jetons: _SansJeton(),
      langue: () => 'fr',
      dio: Dio()..httpClientAdapter = requetes,
      reveil: reveil(sante),
    );
    await expectLater(api.demanderCodeSms('+237690000001'), _erreurReseau);
    expect(sante.chemins, hasLength(1));
    expect(requetes.chemins, isEmpty);
  });

  test('abandon après la patience prévue ; attentes simultanées regroupées ; nouvel essai après un silence', () async {
    final muet = reveil(_Adaptateur((o) => throw _delai(o)), patience: Duration.zero);
    await expectLater(muet.attendre(), _erreurReseau);
    expect(muet.enCours.value, isFalse);

    final sante = _Adaptateur((_) => _ok());
    final r = reveil(sante, validite: Duration.zero);
    await Future.wait([r.attendre(), r.attendre()]);
    expect(sante.chemins, hasLength(1));
    await r.attendre();
    expect(sante.chemins, hasLength(2));
  });

  test('l’attente est signalée tant que le serveur ne répond pas', () async {
    final reponse = Completer<ResponseBody>();
    final r = reveil(_Adaptateur((_) => reponse.future));
    final attente = r.attendre();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(r.enCours.value, isTrue);
    reponse.complete(_ok());
    await attente;
    expect(r.enCours.value, isFalse);
  });

  testWidgets('le bandeau explique l’attente puis disparaît', (t) async {
    final r = reveil(_Adaptateur((_) => _ok()));
    await t.pumpWidget(
      ProviderScope(
        overrides: [reveilProvider.overrideWithValue(r)],
        child: const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BandeauReveil(child: Text('accueil')),
        ),
      ),
    );
    final bandeau = find.textContaining('1 à 2 minutes');
    expect(bandeau, findsNothing);
    r.enCours.value = true;
    await t.pump();
    expect(bandeau, findsOneWidget);
    expect(find.text('accueil'), findsOneWidget);
    r.enCours.value = false;
    await t.pump();
    expect(bandeau, findsNothing);
  });
}
