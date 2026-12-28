import 'dart:async';

import 'package:dschang_saveurs/api/api_dschang.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/etat/push.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Api extends Mock implements ApiDschang {}

class _Source implements SourcePush {
  _Source(this.valeur);
  final String? valeur;
  final rotation = StreamController<String>.broadcast();
  @override
  Future<String?> jeton({bool demander = true}) async => valeur;
  @override
  Stream<void> get receptions => const Stream.empty();
  @override
  Stream<Map<String, String>> get ouvertures => const Stream.empty();
  @override
  Stream<String> get renouvellements => rotation.stream;
}

void main() {
  setUpAll(() => registerFallbackValue(Plateforme.android));

  late _Api api;
  setUp(() {
    api = _Api();
    when(() => api.enregistrerAppareil(any(), any())).thenAnswer((_) async {});
    when(() => api.oublierAppareil(any())).thenAnswer((_) async {});
  });

  test('configuration Firebase incomplète : push désactivé', () {
    expect(const ConfigFirebase().complete, isFalse);
    expect(const ConfigFirebase(apiKey: 'a', appId: 'b', senderId: 'c', projectId: 'd').complete, isTrue);
  });

  test('sans source (mode démo ou sans Firebase) : aucun appel', () async {
    final e = EnregistreurAppareil(null);
    await e.enregistrer(api);
    await e.oublier(api);
    verifyNever(() => api.enregistrerAppareil(any(), any()));
    verifyNever(() => api.oublierAppareil(any()));
  });

  test('enregistre le jeton, suit la rotation, l\'oublie à la déconnexion', () async {
    final source = _Source('jeton-1');
    final e = EnregistreurAppareil(source, plateforme: () => Plateforme.android);
    await e.enregistrer(api);
    verify(() => api.enregistrerAppareil('jeton-1', Plateforme.android)).called(1);

    source.rotation.add('jeton-2');
    await Future<void>.delayed(Duration.zero);
    verify(() => api.enregistrerAppareil('jeton-2', Plateforme.android)).called(1);
    expect(e.jetonEnregistre, 'jeton-2');

    await e.oublier(api);
    verify(() => api.oublierAppareil('jeton-2')).called(1);
    source.rotation.add('jeton-3');
    await Future<void>.delayed(Duration.zero);
    verifyNever(() => api.enregistrerAppareil('jeton-3', any()));
  });

  test('autorisation refusée ou serveur en panne : silencieux', () async {
    await EnregistreurAppareil(_Source(null)).enregistrer(api);
    verifyNever(() => api.enregistrerAppareil(any(), any()));

    when(() => api.enregistrerAppareil(any(), any())).thenThrow(Exception('503'));
    final e = EnregistreurAppareil(_Source('x'), plateforme: () => Plateforme.web);
    await e.enregistrer(api);
    expect(e.jetonEnregistre, isNull);
  });
}
