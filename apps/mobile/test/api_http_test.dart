import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dschang_saveurs/api/api_http.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Adaptateur Dio qui répond avec [repondre] et garde les requêtes reçues.
class FauxAdaptateur implements HttpClientAdapter {
  FauxAdaptateur(this.repondre);
  final ResponseBody Function(RequestOptions) repondre;
  final requetes = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? corps, Future<void>? annulation) async {
    requetes.add(o);
    return repondre(o);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(Object corps, int statut) => ResponseBody.fromString(
  jsonEncode(corps),
  statut,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

class FauxJetons implements FournisseurJetons {
  FauxJetons(this.jetonAcces, [this.nouveau]);
  @override
  String? jetonAcces;
  final String? nouveau;
  int renouvellements = 0;

  @override
  Future<String?> rafraichir() async {
    renouvellements++;
    jetonAcces = nouveau;
    return nouveau;
  }
}

const commandeJson = {
  'id': '11111111-1111-4111-8111-111111111111',
  'numero': 'DR-0042',
  'restaurantId': '22222222-2222-4222-8222-222222222222',
  'clientId': '33333333-3333-4333-8333-333333333333',
  'mode': 'livraison',
  'modePaiement': 'mobile_money',
  'statutPaiement': 'en_attente',
  'statut': 'recue',
  'lignes': [
    {'platId': '44444444-4444-4444-8444-444444444444', 'nom': 'Ndolé', 'prixUnitaire': 2500, 'quantite': 2},
  ],
  'sousTotal': 5000,
  'fraisLivraison': 500,
  'total': 5500,
  'creeLe': '2026-12-15T18:00:00Z',
};

void main() {
  late FauxAdaptateur adaptateur;
  late FauxJetons jetons;

  ApiHttp api(ResponseBody Function(RequestOptions) r, {http.Client? flux, String? nouveauJeton}) {
    adaptateur = FauxAdaptateur(r);
    jetons = FauxJetons('jeton-1', nouveauJeton);
    return ApiHttp(
      urlBase: 'https://api.test/api/v1',
      jetons: jetons,
      langue: () => 'en',
      dio: Dio()..httpClientAdapter = adaptateur,
      clientFlux: flux,
      delaiReconnexion: const Duration(milliseconds: 10),
    );
  }

  const saisie = CommandeSaisie(
    restaurantId: '22222222-2222-4222-8222-222222222222',
    mode: ModeCommande.livraison,
    modePaiement: ModePaiement.mobileMoney,
    lignes: [LigneSaisie(platId: '44444444-4444-4444-8444-444444444444', quantite: 2)],
    livraison: AdresseLivraison(quartier: 'foreke', adresse: 'Près de la pharmacie', telephone: '+237690123441'),
  );

  test('passerCommande envoie Idempotency-Key, le jeton et la langue, et lit la commande', () async {
    final a = api((_) => json(commandeJson, 201));
    final c = await a.passerCommande(saisie, cleIdempotence: 'cle-unique');
    expect(c.numero, 'DR-0042');
    expect(c.total, 5500);
    final r = adaptateur.requetes.single;
    expect(r.uri.toString(), 'https://api.test/api/v1/commandes');
    expect(r.headers['Idempotency-Key'], 'cle-unique');
    expect(r.headers['Authorization'], 'Bearer jeton-1');
    expect(r.headers['Accept-Language'], 'en');
    expect((r.data as Map)['livraison']['telephone'], '+237690123441');
  });

  test('un renvoi après coupure réutilise la même clé', () async {
    var essais = 0;
    final a = api((o) {
      if (essais++ == 0) throw DioException.connectionError(requestOptions: o, reason: 'coupure');
      return json(commandeJson, 201);
    });
    await expectLater(
      a.passerCommande(saisie, cleIdempotence: 'cle-unique'),
      throwsA(isA<ErreurApi>().having((e) => e.code, 'code', ErreurApi.reseau)),
    );
    await a.passerCommande(saisie, cleIdempotence: 'cle-unique');
    expect(adaptateur.requetes.map((r) => r.headers['Idempotency-Key']), ['cle-unique', 'cle-unique']);
  });

  test('une erreur {code, message} devient ErreurApi avec le code', () async {
    final a = api((_) => json({'code': 'CRENEAU_COMPLET', 'message': 'Complet'}, 409));
    await expectLater(
      a.reserver(
        const ReservationSaisie(
          restaurantId: 'r',
          date: '2026-12-16',
          heure: '20:00',
          personnes: 4,
          clientNom: 'Ange K.',
          clientTelephone: '+237690123441',
        ),
        cleIdempotence: 'k',
      ),
      throwsA(
        isA<ErreurApi>().having((e) => e.code, 'code', 'CRENEAU_COMPLET').having((e) => e.statutHttp, 'statut', 409),
      ),
    );
  });

  test('sur 401, renouvelle la session une fois puis rejoue la requête', () async {
    final a = api(
      (o) => o.headers['Authorization'] == 'Bearer jeton-2'
          ? json({
              'id': 'u',
              'nom': 'Ange',
              'roles': ['client'],
              'langue': 'fr',
            }, 200)
          : json({'code': 'JETON_INVALIDE', 'message': ''}, 401),
      nouveauJeton: 'jeton-2',
    );
    final u = await a.lireProfil();
    expect(u.nom, 'Ange');
    expect(jetons.renouvellements, 1);
    expect(adaptateur.requetes, hasLength(2));
  });

  test('les filtres de statut des commandes restaurant partent en liste séparée par des virgules', () async {
    final a = api((_) => json([], 200));
    await a.listerCommandesRestaurant('r1', statuts: [StatutCommande.recue, StatutCommande.enPreparation]);
    expect(adaptateur.requetes.single.uri.query, 'statut=recue%2Cen_preparation');
  });

  test('suivreCommande lit le flux SSE et se reconnecte avec Last-Event-ID', () async {
    final entetes = <Map<String, String>>[];
    var connexions = 0;
    final flux = MockClient.streaming((req, _) async {
      entetes.add(req.headers);
      connexions++;
      final corps = connexions == 1
          ? 'id: 1\nevent: commande\ndata: ${jsonEncode(commandeJson)}\n\n'
          : ': ping\n\nid: 2\nevent: commande\ndata: ${jsonEncode({...commandeJson, 'statut': 'acceptee'})}\n\n';
      return http.StreamedResponse(Stream.value(utf8.encode(corps)), 200);
    });
    final a = api((_) => json({}, 200), flux: flux);
    final recus = await a.suivreCommande('11111111-1111-4111-8111-111111111111').take(2).toList();
    expect(recus.map((c) => c.statut), [StatutCommande.recue, StatutCommande.acceptee]);
    expect(entetes.first['Authorization'], 'Bearer jeton-1');
    expect(entetes.first['Accept'], 'text/event-stream');
    expect(entetes.first.containsKey('Last-Event-ID'), isFalse);
    expect(entetes[1]['Last-Event-ID'], '1');
  });

  test('suivreCourse lit les événements `course`', () async {
    final flux = MockClient.streaming((req, _) async {
      final course = {
        'id': 'k1',
        'commandeId': 'c1',
        'restaurantId': 'r1',
        'statut': 'recuperee',
        'codeRemise': '4729',
      };
      return http.StreamedResponse(
        Stream.value(utf8.encode('event: commande\ndata: {}\n\nid: 3\nevent: course\ndata: ${jsonEncode(course)}\n\n')),
        200,
      );
    });
    final a = api((_) => json({}, 200), flux: flux);
    final k = await a.suivreCourse('k1').first;
    expect(k.codeRemise, '4729');
    expect(k.statut.valeur, 'recuperee');
  });

  test('temps de préparation et double confirmation : chemins, corps et champs lus', () async {
    final a = api(
      (o) => o.path.startsWith('courses/')
          ? json({
              'id': 'k',
              'commandeId': 'c',
              'restaurantId': 'r',
              'statut': 'acceptee',
              'platPret': true,
              'preteVers': '2026-12-29T12:20:00.000Z',
              'platRemisLe': '2026-12-29T12:25:00.000Z',
            }, 200)
          : json({
              ...commandeJson,
              'trajetMinutes': 12,
              'preparationMinutes': 20,
              'preteVers': '2026-12-29T12:20:00.000Z',
              'arriveeVers': '2026-12-29T12:42:00.000Z',
              'retard': {'minutes': 15, 'restaurantMinutes': 10, 'livreurMinutes': 5},
            }, 200),
    );
    final c = await a.changerStatutCommande('c', StatutCommande.acceptee, preparationMinutes: 20);
    expect((c.trajetMinutes, c.preparationMinutes, c.retard!.restaurant), (12, 20, 10));
    expect(c.arriveeVers, DateTime.utc(2026, 12, 29, 12, 42));
    await a.ajouterTempsPreparation('c', 15);
    final k = await a.confirmerRemiseLivreur('k');
    expect((k.platPret, k.platRemisLe), (true, DateTime.utc(2026, 12, 29, 12, 25)));
    expect(adaptateur.requetes.map((r) => r.path), [
      'commandes/c/statut',
      'commandes/c/preparation',
      'courses/k/remise',
    ]);
    expect(adaptateur.requetes.first.data, {'statut': 'acceptee', 'preparationMinutes': 20});
    expect(adaptateur.requetes[1].data, {'minutes': 15});
  });

  test('changerStatutCourse envoie le code de remise ; un code faux donne CODE_REMISE_INVALIDE', () async {
    final a = api((_) => json({'code': 'CODE_REMISE_INVALIDE', 'message': ''}, 422));
    await expectLater(
      a.changerStatutCourse('k1', StatutCourse.livree, codeRemise: '0000'),
      throwsA(isA<ErreurApi>().having((e) => e.code, 'code', 'CODE_REMISE_INVALIDE')),
    );
    expect(adaptateur.requetes.single.data, {'statut': 'livree', 'codeRemise': '0000'});
  });

  test('le rapport PDF arrive en octets ; une erreur JSON dans le corps binaire est relue', () async {
    var essai = 0;
    final a = api(
      (_) => essai++ == 0
          ? ResponseBody.fromBytes(
              utf8.encode('%PDF-1.4'),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/pdf'],
              },
            )
          : json({'code': 'PERIODE_TROP_LONGUE', 'message': ''}, 400),
    );
    final pdf = await a.telechargerRapportRestaurant('r1', du: '2026-12-01', au: '2026-12-15');
    expect(utf8.decode(pdf), startsWith('%PDF'));
    expect(adaptateur.requetes.first.queryParameters, {'du': '2026-12-01', 'au': '2026-12-15'});
    await expectLater(
      a.telechargerRapportGlobal(du: '2026-01-01', au: '2026-12-31'),
      throwsA(isA<ErreurApi>().having((e) => e.code, 'code', 'PERIODE_TROP_LONGUE')),
    );
  });

  test('la boîte de notifications lit nonLues ; marquer tout lu n\'envoie pas d\'ids', () async {
    final a = api(
      (o) => o.method == 'GET'
          ? json({
              'elements': [
                {
                  'id': 'n1',
                  'type': 'annonce',
                  'titre': 'Fête',
                  'texte': '-10 %',
                  'lue': false,
                  'creeLe': '2026-12-19T10:00:00Z',
                },
              ],
              'page': 1,
              'taillePage': 20,
              'total': 1,
              'nonLues': 1,
            }, 200)
          : ResponseBody.fromString('', 204),
    );
    final b = await a.listerMesNotifications();
    expect(b.nonLues, 1);
    expect(b.page.elements.single.titre, 'Fête');
    await a.marquerNotificationsLues();
    expect(adaptateur.requetes.last.data, <String, dynamic>{});
  });
}
