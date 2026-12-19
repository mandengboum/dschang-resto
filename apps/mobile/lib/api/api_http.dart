import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;

import 'api_dschang.dart';
import 'erreur_api.dart';
import 'modeles.dart';
import 'plateforme/client_flux.dart';
import 'sse.dart';

/// Ce dont l'API a besoin pour authentifier ses requêtes. Implémenté par la session.
abstract interface class FournisseurJetons {
  String? get jetonAcces;

  /// Renouvelle la session avec le jeton de rafraîchissement ; renvoie le nouveau
  /// jeton d'accès, ou `null` si la session est perdue (l'app renvoie alors à la connexion).
  Future<String?> rafraichir();
}

/// Implémentation de [ApiDschang] contre la passerelle réelle.
class ApiHttp implements ApiDschang {
  ApiHttp({
    required String urlBase,
    required this.jetons,
    required this.langue,
    Dio? dio,
    http.Client? clientFlux,
    this.delaiReconnexion = const Duration(seconds: 2),
  }) : _base = urlBase.endsWith('/') ? urlBase.substring(0, urlBase.length - 1) : urlBase,
       _dio = dio ?? Dio(),
       _clientFlux = clientFlux ?? creerClientFlux() {
    _dio.options
      ..baseUrl = '$_base/'
      ..connectTimeout = const Duration(seconds: 15)
      ..receiveTimeout = const Duration(seconds: 30)
      ..contentType = Headers.jsonContentType;
    _dio.interceptors.add(_IntercepteurAuth(this));
  }

  final String _base;
  final Dio _dio;
  final http.Client _clientFlux;
  final FournisseurJetons jetons;

  /// Langue courante (`fr` ou `en`), envoyée en `Accept-Language`.
  final String Function() langue;
  final Duration delaiReconnexion;

  // ---------------------------------------------------------------- outils

  Future<T> _appel<T>(Future<Response<dynamic>> Function() requete, T Function(dynamic) lire) async {
    try {
      final r = await requete();
      return lire(r.data);
    } on DioException catch (e) {
      throw _convertir(e);
    }
  }

  static ErreurApi _convertir(DioException e) {
    if (e.error is ErreurApi) return e.error as ErreurApi;
    final r = e.response;
    if (r == null) return const ErreurApi(ErreurApi.reseau);
    final d = r.data;
    if (d is Map && d['code'] is String) {
      return ErreurApi(
        d['code'] as String,
        statutHttp: r.statusCode,
        message: d['message'] as String?,
        details: (d['details'] as Map?)?.cast<String, dynamic>(),
      );
    }
    return ErreurApi(ErreurApi.inconnue, statutHttp: r.statusCode);
  }

  Options _idem(String cle) => Options(headers: {'Idempotency-Key': cle});

  Json _sansNuls(Json m) => m..removeWhere((_, v) => v == null);

  List<T> _tableau<T>(dynamic d, T Function(Json) f) => (d as List).map((e) => f(e as Json)).toList();

  // --------------------------------------------------------------- comptes

  @override
  Future<void> demanderCodeSms(String telephone) =>
      _appel(() => _dio.post('auth/otp/demande', data: {'telephone': telephone}), (_) {});

  @override
  Future<Session> verifierCodeSms(String telephone, String code, {String? nom, Role? role}) => _appel(
    () => _dio.post(
      'auth/otp/verification',
      data: _sansNuls({'telephone': telephone, 'code': code, 'nom': nom, 'role': role?.valeur}),
    ),
    (d) => Session.fromJson(d as Json),
  );

  @override
  Future<Session> inscrire({
    required String email,
    required String motDePasse,
    required String nom,
    String? telephone,
    Role? role,
  }) => _appel(
    () => _dio.post(
      'auth/inscription',
      data: _sansNuls({
        'email': email,
        'motDePasse': motDePasse,
        'nom': nom,
        'telephone': telephone,
        'role': role?.valeur,
      }),
    ),
    (d) => Session.fromJson(d as Json),
  );

  @override
  Future<Session> connecter(String email, String motDePasse) => _appel(
    () => _dio.post('auth/connexion', data: {'email': email, 'motDePasse': motDePasse}),
    (d) => Session.fromJson(d as Json),
  );

  @override
  Future<Session> rafraichirSession(String jetonRafraichissement) => _appel(
    () => _dio.post('auth/rafraichir', data: {'jetonRafraichissement': jetonRafraichissement}),
    (d) => Session.fromJson(d as Json),
  );

  @override
  Future<void> deconnecter(String jetonRafraichissement) =>
      _appel(() => _dio.post('auth/deconnexion', data: {'jetonRafraichissement': jetonRafraichissement}), (_) {});

  @override
  Future<Utilisateur> lireProfil() => _appel(() => _dio.get('moi'), (d) => Utilisateur.fromJson(d as Json));

  @override
  Future<Utilisateur> modifierProfil({String? nom, Langue? langue}) => _appel(
    () => _dio.patch('moi', data: _sansNuls({'nom': nom, 'langue': langue?.valeur})),
    (d) => Utilisateur.fromJson(d as Json),
  );

  // ----------------------------------------------------------- restaurants

  @override
  Future<Categories> listerCategories() => _appel(() => _dio.get('categories'), (d) => Categories.fromJson(d as Json));

  @override
  Future<PageResultat<RestaurantResume>> listerRestaurants({
    String? quartier,
    String? cuisine,
    int? prixMax,
    bool? livraison,
    bool? ouvertMaintenant,
    int page = 1,
    int taillePage = 20,
  }) => _appel(
    () => _dio.get(
      'restaurants',
      queryParameters: _sansNuls({
        'quartier': quartier,
        'cuisine': cuisine,
        'prixMax': prixMax,
        'livraison': livraison,
        'ouvertMaintenant': ouvertMaintenant,
        'page': page,
        'taillePage': taillePage,
      }),
    ),
    (d) => PageResultat.fromJson(d as Json, RestaurantResume.fromJson),
  );

  @override
  Future<Restaurant> inscrireRestaurant(Json saisie) =>
      _appel(() => _dio.post('restaurants', data: saisie), (d) => Restaurant.fromJson(d as Json));

  @override
  Future<List<Restaurant>> listerMesRestaurants() =>
      _appel(() => _dio.get('restaurants/mes-restaurants'), (d) => _tableau(d, Restaurant.fromJson));

  @override
  Future<Restaurant> lireRestaurant(String restaurantId) =>
      _appel(() => _dio.get('restaurants/$restaurantId'), (d) => Restaurant.fromJson(d as Json));

  @override
  Future<Restaurant> modifierRestaurant(String restaurantId, Json saisie) =>
      _appel(() => _dio.patch('restaurants/$restaurantId', data: saisie), (d) => Restaurant.fromJson(d as Json));

  @override
  Future<Plat> creerPlat(String restaurantId, Json saisie) =>
      _appel(() => _dio.post('restaurants/$restaurantId/plats', data: saisie), (d) => Plat.fromJson(d as Json));

  @override
  Future<Plat> modifierPlat(String restaurantId, String platId, Json saisie) => _appel(
    () => _dio.patch('restaurants/$restaurantId/plats/$platId', data: saisie),
    (d) => Plat.fromJson(d as Json),
  );

  @override
  Future<void> supprimerPlat(String restaurantId, String platId) =>
      _appel(() => _dio.delete('restaurants/$restaurantId/plats/$platId'), (_) {});

  @override
  Future<PageResultat<ResultatPlat>> rechercherPlats(
    String q, {
    String? quartier,
    bool? livraison,
    int? prixMax,
    int page = 1,
    int taillePage = 20,
  }) => _appel(
    () => _dio.get(
      'recherche/plats',
      queryParameters: _sansNuls({
        'q': q,
        'quartier': quartier,
        'livraison': livraison,
        'prixMax': prixMax,
        'page': page,
        'taillePage': taillePage,
      }),
    ),
    (d) => PageResultat.fromJson(d as Json, ResultatPlat.fromJson),
  );

  // ------------------------------------------------------------- commandes

  @override
  Future<Commande> passerCommande(CommandeSaisie saisie, {required String cleIdempotence}) => _appel(
    () => _dio.post('commandes', data: saisie.toJson(), options: _idem(cleIdempotence)),
    (d) => Commande.fromJson(d as Json),
  );

  @override
  Future<PageResultat<Commande>> listerMesCommandes({int page = 1, int taillePage = 20}) => _appel(
    () => _dio.get('commandes', queryParameters: {'page': page, 'taillePage': taillePage}),
    (d) => PageResultat.fromJson(d as Json, Commande.fromJson),
  );

  @override
  Future<Commande> lireCommande(String commandeId) =>
      _appel(() => _dio.get('commandes/$commandeId'), (d) => Commande.fromJson(d as Json));

  @override
  Future<Commande> changerStatutCommande(String commandeId, StatutCommande statut, {String? motif}) => _appel(
    () => _dio.post('commandes/$commandeId/statut', data: _sansNuls({'statut': statut.valeur, 'motif': motif})),
    (d) => Commande.fromJson(d as Json),
  );

  @override
  Future<List<Commande>> listerCommandesRestaurant(
    String restaurantId, {
    List<StatutCommande>? statuts,
    String? date,
  }) => _appel(
    () => _dio.get(
      'restaurants/$restaurantId/commandes',
      queryParameters: _sansNuls({
        // style: form, explode: false → statut=recue,acceptee
        'statut': statuts?.map((s) => s.valeur).join(','),
        'date': date,
      }),
    ),
    (d) => _tableau(d, Commande.fromJson),
  );

  @override
  Stream<Commande> suivreCommandesRestaurant(String restaurantId) =>
      _fluxCommandes('restaurants/$restaurantId/commandes/flux');

  @override
  Stream<Commande> suivreCommande(String commandeId) => _fluxCommandes('commandes/$commandeId/flux');

  /// Flux SSE d'événements `commande`, avec reconnexion automatique (`Last-Event-ID`).
  Stream<Commande> _fluxCommandes(String chemin) {
    late StreamController<Commande> sortie;
    var actif = true;
    String? dernierId;
    http.StreamedResponse? reponse;

    Future<void> boucle() async {
      var attente = delaiReconnexion;
      var jetonRenouvele = false;
      while (actif) {
        try {
          final req = http.Request('GET', Uri.parse('$_base/$chemin'))
            ..headers.addAll({
              'Accept': 'text/event-stream',
              'Accept-Language': langue(),
              'Cache-Control': 'no-cache',
              if (jetons.jetonAcces != null) 'Authorization': 'Bearer ${jetons.jetonAcces}',
              'Last-Event-ID': ?dernierId,
            });
          reponse = await _clientFlux.send(req);
          final r = reponse!;
          if (r.statusCode == 401 && !jetonRenouvele) {
            jetonRenouvele = true;
            await r.stream.drain<void>();
            if (await jetons.rafraichir() == null) throw const ErreurApi('NON_AUTHENTIFIE', statutHttp: 401);
            continue;
          }
          if (r.statusCode != 200) {
            final corps = await r.stream.bytesToString();
            throw _erreurDepuisCorps(r.statusCode, corps);
          }
          jetonRenouvele = false;
          attente = delaiReconnexion;
          await for (final ev in decoderSse(r.stream)) {
            if (!actif) break;
            if (ev.id != null) dernierId = ev.id;
            if (ev.evenement != 'commande') continue;
            sortie.add(Commande.fromJson(jsonDecode(ev.donnees) as Json));
          }
        } on ErreurApi catch (e) {
          if (!e.reessayable) {
            if (actif) sortie.addError(e);
            break;
          }
        } catch (_) {
          // Coupure réseau : on se reconnecte.
        }
        if (!actif) break;
        await Future<void>.delayed(attente);
        attente = attente * 2 > const Duration(seconds: 30) ? const Duration(seconds: 30) : attente * 2;
      }
      if (!sortie.isClosed) await sortie.close();
    }

    sortie = StreamController<Commande>(
      onListen: boucle,
      onCancel: () {
        actif = false;
      },
    );
    return sortie.stream;
  }

  static ErreurApi _erreurDepuisCorps(int statut, String corps) {
    try {
      final d = jsonDecode(corps);
      if (d is Map && d['code'] is String) {
        return ErreurApi(d['code'] as String, statutHttp: statut, message: d['message'] as String?);
      }
    } catch (_) {}
    return ErreurApi(ErreurApi.inconnue, statutHttp: statut);
  }

  // ---------------------------------------------------------- réservations

  @override
  Future<List<Creneau>> listerCreneaux(String restaurantId, {required String date, int personnes = 2}) => _appel(
    () => _dio.get('restaurants/$restaurantId/creneaux', queryParameters: {'date': date, 'personnes': personnes}),
    (d) => _tableau(d, Creneau.fromJson),
  );

  @override
  Future<Reservation> reserver(ReservationSaisie saisie, {required String cleIdempotence}) => _appel(
    () => _dio.post('reservations', data: saisie.toJson(), options: _idem(cleIdempotence)),
    (d) => Reservation.fromJson(d as Json),
  );

  @override
  Future<List<Reservation>> listerMesReservations() =>
      _appel(() => _dio.get('reservations'), (d) => _tableau(d, Reservation.fromJson));

  @override
  Future<Reservation> changerStatutReservation(String reservationId, StatutReservation statut) => _appel(
    () => _dio.post('reservations/$reservationId/statut', data: {'statut': statut.valeur}),
    (d) => Reservation.fromJson(d as Json),
  );

  @override
  Future<List<Reservation>> listerReservationsRestaurant(String restaurantId, {String? date}) => _appel(
    () => _dio.get('restaurants/$restaurantId/reservations', queryParameters: _sansNuls({'date': date})),
    (d) => _tableau(d, Reservation.fromJson),
  );

  // ------------------------------------------------------------- paiements

  @override
  Future<Paiement> initierPaiement({
    required String commandeId,
    required Operateur operateur,
    required String telephone,
    required String cleIdempotence,
  }) => _appel(
    () => _dio.post(
      'paiements',
      data: {'commandeId': commandeId, 'operateur': operateur.valeur, 'telephone': telephone},
      options: _idem(cleIdempotence),
    ),
    (d) => Paiement.fromJson(d as Json),
  );

  @override
  Future<Paiement> lirePaiement(String paiementId) =>
      _appel(() => _dio.get('paiements/$paiementId'), (d) => Paiement.fromJson(d as Json));

  // ----------------------------------------------------------------- admin

  @override
  Future<List<Restaurant>> listerRestaurantsAdmin({StatutRestaurant? statut}) => _appel(
    () => _dio.get('admin/restaurants', queryParameters: _sansNuls({'statut': statut?.valeur})),
    (d) => _tableau(d, Restaurant.fromJson),
  );

  @override
  Future<Restaurant> deciderRestaurant(String restaurantId, StatutRestaurant decision, {String? motif}) {
    assert(decision != StatutRestaurant.enAttente, 'Décision : valide, refuse ou suspendu');
    return _appel(
      () => _dio.post(
        'admin/restaurants/$restaurantId/decision',
        data: _sansNuls({'decision': decision.valeur, 'motif': motif}),
      ),
      (d) => Restaurant.fromJson(d as Json),
    );
  }
}

/// Ajoute le jeton et la langue ; sur 401, renouvelle la session une fois puis rejoue.
class _IntercepteurAuth extends QueuedInterceptor {
  _IntercepteurAuth(this.api);
  final ApiHttp api;

  static const _dejaRejoue = 'dejaRejoue';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Accept-Language'] = api.langue();
    final jeton = api.jetons.jetonAcces;
    if (jeton != null && !options.path.startsWith('auth/')) {
      options.headers['Authorization'] = 'Bearer $jeton';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final o = err.requestOptions;
    if (err.response?.statusCode != 401 || o.path.startsWith('auth/') || o.extra[_dejaRejoue] == true) {
      return handler.next(err);
    }
    final nouveau = await api.jetons.rafraichir();
    if (nouveau == null) return handler.next(err);
    try {
      o.extra[_dejaRejoue] = true;
      o.headers['Authorization'] = 'Bearer $nouveau';
      handler.resolve(await api._dio.fetch<dynamic>(o));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
