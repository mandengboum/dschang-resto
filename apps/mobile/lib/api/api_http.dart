import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import 'api_dschang.dart';
import 'erreur_api.dart';
import 'modeles.dart';
import 'modeles_retard.dart';
import 'modeles_sprint2.dart';
import 'plateforme/client_flux.dart';
import 'reveil_serveur.dart';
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
    ReveilServeur? reveil,
    this.delaiReconnexion = const Duration(seconds: 2),
  }) : _base = urlBase.endsWith('/') ? urlBase.substring(0, urlBase.length - 1) : urlBase,
       _dio = dio ?? Dio(),
       _clientFlux = clientFlux ?? creerClientFlux() {
    _dio.options
      ..baseUrl = '$_base/'
      // Sur le web, ce délai court jusqu'à la réponse, pas seulement jusqu'à la connexion.
      ..connectTimeout = const Duration(seconds: kIsWeb ? 45 : 15)
      ..receiveTimeout = const Duration(seconds: 30)
      ..contentType = Headers.jsonContentType;
    if (reveil != null) _dio.interceptors.add(IntercepteurReveil(reveil));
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
  Future<Session> verifierCodeSms(
    String telephone,
    String code, {
    String? nom,
    Role? role,
    String? conditionsVersion,
  }) => _appel(
    () => _dio.post(
      'auth/otp/verification',
      data: _sansNuls({
        'telephone': telephone,
        'code': code,
        'nom': nom,
        'role': role?.valeur,
        'conditionsVersion': conditionsVersion,
      }),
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
    String? conditionsVersion,
  }) => _appel(
    () => _dio.post(
      'auth/inscription',
      data: _sansNuls({
        'email': email,
        'motDePasse': motDePasse,
        'nom': nom,
        'telephone': telephone,
        'role': role?.valeur,
        'conditionsVersion': conditionsVersion,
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
  Future<void> demanderCodeEmail(String email) =>
      _appel(() => _dio.post('auth/email/demande', data: {'email': email}), (_) {});

  @override
  Future<Session> verifierCodeEmail(
    String email,
    String code, {
    String? nom,
    String? telephone,
    Role? role,
    String? conditionsVersion,
  }) => _appel(
    () => _dio.post(
      'auth/email/verification',
      data: _sansNuls({
        'email': email,
        'code': code,
        'nom': nom,
        'telephone': telephone,
        'role': role?.valeur,
        'conditionsVersion': conditionsVersion,
      }),
    ),
    (d) => Session.fromJson(d as Json),
  );

  @override
  Future<Session> connecterGoogle(String idToken, {Role? role, String? conditionsVersion}) => _appel(
    () => _dio.post(
      'auth/google',
      data: _sansNuls({'idToken': idToken, 'role': role?.valeur, 'conditionsVersion': conditionsVersion}),
    ),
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
  Future<Utilisateur> modifierProfil({
    String? nom,
    Langue? langue,
    String? telephone,
    String? photoUrl,
    String? quartier,
    String? adresse,
  }) => _appel(
    () => _dio.patch(
      'moi',
      data: _sansNuls({
        'nom': nom,
        'langue': langue?.valeur,
        'telephone': telephone,
        'photoUrl': photoUrl,
        'quartier': quartier,
        'adresse': adresse,
      }),
    ),
    (d) => Utilisateur.fromJson(d as Json),
  );

  @override
  Future<Utilisateur> accepterConditions(String conditionsVersion) => _appel(
    () => _dio.post('moi/conditions', data: {'conditionsVersion': conditionsVersion}),
    (d) => Utilisateur.fromJson(d as Json),
  );

  @override
  Future<Session> changerMotDePasse({required String actuel, required String nouveau}) => _appel(
    () => _dio.post('moi/mot-de-passe', data: {'actuel': actuel, 'nouveau': nouveau}),
    (d) => Session.fromJson(d as Json),
  );

  @override
  Future<void> supprimerMonCompte() => _appel(() => _dio.delete('moi'), (_) {});

  @override
  Future<String> envoyerImage(Uint8List octets, {required String type, bool privee = false}) => _appel(
    () => _dio.post(
      'images',
      data: {'type': type, 'contenu': base64Encode(octets), if (privee) 'privee': true},
      options: Options(sendTimeout: const Duration(seconds: 60)),
    ),
    (d) => (d as Json)['url'] as String,
  );

  /// Seul l'identifiant est repris de l'adresse : le jeton ne part jamais vers un autre serveur.
  @override
  Future<Uint8List> lireImage(String url) => _appel(
    () => _dio.get<List<int>>(
      'images/${Uri.encodeComponent(url.split('/').last)}',
      options: Options(responseType: ResponseType.bytes, headers: {'Accept': 'image/*'}),
    ),
    (d) => Uint8List.fromList((d as List).cast<int>()),
  );

  @override
  Future<String> envoyerVideo(Uint8List octets, {required String type, void Function(double)? onProgres}) => _appel(
    () => _dio.post(
      'videos',
      data: octets,
      options: Options(
        contentType: type,
        headers: {Headers.contentLengthHeader: octets.length},
        sendTimeout: const Duration(minutes: 5),
        receiveTimeout: const Duration(minutes: 5),
      ),
      onSendProgress: onProgres == null ? null : (n, total) => onProgres(total > 0 ? n / total : 0),
    ),
    (d) => (d as Json)['url'] as String,
  );

  @override
  Future<Session> ajouterMonRole(Role role) =>
      _appel(() => _dio.post('moi/roles', data: {'role': role.valeur}), (d) => Session.fromJson(d as Json));

  // ----------------------------------------------------------- restaurants

  @override
  Future<Categories> listerCategories() => _appel(() => _dio.get('categories'), (d) => Categories.fromJson(d as Json));

  @override
  Future<Categorie> ajouterCuisine(String libelle) =>
      _appel(() => _dio.post('categories/cuisines', data: {'libelle': libelle}), (d) => Categorie.fromJson(d as Json));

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
  Future<EtatEspeces> lireEtatEspeces() =>
      _appel(() => _dio.get('commandes/especes'), (d) => EtatEspeces.fromJson(d as Json));

  @override
  Future<List<Bon>> listerMesBons() => _appel(() => _dio.get('bons'), (d) => _tableau(d, Bon.fromJson));

  @override
  Future<PageResultat<Commande>> listerMesCommandes({int page = 1, int taillePage = 20}) => _appel(
    () => _dio.get('commandes', queryParameters: {'page': page, 'taillePage': taillePage}),
    (d) => PageResultat.fromJson(d as Json, Commande.fromJson),
  );

  @override
  Future<Commande> lireCommande(String commandeId) =>
      _appel(() => _dio.get('commandes/$commandeId'), (d) => Commande.fromJson(d as Json));

  @override
  Future<Commande> changerStatutCommande(
    String commandeId,
    StatutCommande statut, {
    String? motif,
    int? preparationMinutes,
  }) => _appel(
    () => _dio.post(
      'commandes/$commandeId/statut',
      data: _sansNuls({'statut': statut.valeur, 'motif': motif, 'preparationMinutes': preparationMinutes}),
    ),
    (d) => Commande.fromJson(d as Json),
  );

  @override
  Future<Commande> ajouterTempsPreparation(String commandeId, int minutes) => _appel(
    () => _dio.post('commandes/$commandeId/preparation', data: {'minutes': minutes}),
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
      _fluxSse('restaurants/$restaurantId/commandes/flux', 'commande', Commande.fromJson);

  @override
  Stream<Commande> suivreCommande(String commandeId) =>
      _fluxSse('commandes/$commandeId/flux', 'commande', Commande.fromJson);

  /// Flux SSE d'événements [evenement], avec reconnexion automatique (`Last-Event-ID`).
  Stream<T> _fluxSse<T>(String chemin, String evenement, T Function(Json) lire) {
    late StreamController<T> sortie;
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
            if (ev.evenement != evenement) continue;
            sortie.add(lire(jsonDecode(ev.donnees) as Json));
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

    sortie = StreamController<T>(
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
  Future<Reservation> changerStatutReservation(
    String reservationId,
    StatutReservation statut, {
    String? table,
    String? message,
  }) => _appel(
    () => _dio.post(
      'reservations/$reservationId/statut',
      data: _sansNuls({'statut': statut.valeur, 'table': table, 'message': message}),
    ),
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
    String? commandeId,
    String? reservationId,
    required Operateur operateur,
    required String telephone,
    required String cleIdempotence,
  }) => _appel(
    () => _dio.post(
      'paiements',
      data: _sansNuls({
        'commandeId': commandeId,
        'reservationId': reservationId,
        'operateur': operateur.valeur,
        'telephone': telephone,
      }),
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
  Future<PageResultat<UtilisateurAdmin>> listerUtilisateursAdmin({
    Role? role,
    StatutCompte? statut,
    String? q,
    int page = 1,
    int taillePage = 20,
  }) => _appel(
    () => _dio.get(
      'admin/utilisateurs',
      queryParameters: _sansNuls({
        'role': role?.valeur,
        'statut': statut?.valeur,
        'q': (q == null || q.trim().isEmpty) ? null : q.trim(),
        'page': page,
        'taillePage': taillePage,
      }),
    ),
    (d) => PageResultat.fromJson(d as Json, UtilisateurAdmin.fromJson),
  );

  @override
  Future<UtilisateurAdmin> creerUtilisateurAdmin({
    required String nom,
    required List<Role> roles,
    required Langue langue,
    String? telephone,
    String? email,
    String? motDePasse,
  }) => _appel(
    () => _dio.post(
      'admin/utilisateurs',
      data: _sansNuls({
        'nom': nom,
        'roles': roles.map((r) => r.valeur).toList(),
        'langue': langue.valeur,
        'telephone': telephone,
        'email': email,
        'motDePasse': motDePasse,
      }),
    ),
    (d) => UtilisateurAdmin.fromJson(d as Json),
  );

  @override
  Future<UtilisateurAdmin> modifierUtilisateurAdmin(
    String utilisateurId, {
    required String nom,
    required Langue langue,
    required String? telephone,
    required String? email,
  }) => _appel(
    () => _dio.patch(
      'admin/utilisateurs/$utilisateurId',
      data: {'nom': nom, 'langue': langue.valeur, 'telephone': telephone, 'email': email},
    ),
    (d) => UtilisateurAdmin.fromJson(d as Json),
  );

  @override
  Future<void> supprimerUtilisateurAdmin(String utilisateurId) =>
      _appel(() => _dio.delete('admin/utilisateurs/$utilisateurId'), (_) {});

  @override
  Future<UtilisateurAdmin> changerStatutUtilisateur(String utilisateurId, StatutCompte statut, {String? motif}) =>
      _appel(
        () => _dio.post(
          'admin/utilisateurs/$utilisateurId/statut',
          data: _sansNuls({'statut': statut.valeur, 'motif': motif}),
        ),
        (d) => UtilisateurAdmin.fromJson(d as Json),
      );

  @override
  Future<UtilisateurAdmin> changerRolesUtilisateur(String utilisateurId, List<Role> roles) => _appel(
    () => _dio.post('admin/utilisateurs/$utilisateurId/roles', data: {'roles': roles.map((r) => r.valeur).toList()}),
    (d) => UtilisateurAdmin.fromJson(d as Json),
  );

  @override
  Future<PageResultat<Commande>> listerCommandesAdmin({
    List<StatutCommande>? statuts,
    String? restaurantId,
    String? du,
    String? au,
    int page = 1,
    int taillePage = 20,
  }) => _appel(
    () => _dio.get(
      'admin/commandes',
      queryParameters: _sansNuls({
        'statut': (statuts == null || statuts.isEmpty) ? null : statuts.map((s) => s.valeur).join(','),
        'restaurantId': restaurantId,
        'du': du,
        'au': au,
        'page': page,
        'taillePage': taillePage,
      }),
    ),
    (d) => PageResultat.fromJson(d as Json, Commande.fromJson),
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
  // ------------------------------------------------------------ livraisons

  @override
  Future<Livreur> inscrireLivreur(InscriptionLivreur saisie) =>
      _appel(() => _dio.post('livreurs', data: saisie.toJson()), (d) => Livreur.fromJson(d as Json));

  @override
  Future<Livreur> lireMonProfilLivreur() => _appel(() => _dio.get('livreurs/moi'), (d) => Livreur.fromJson(d as Json));

  @override
  Future<Livreur> modifierMonProfilLivreur(Json champs) =>
      _appel(() => _dio.patch('livreurs/moi', data: champs), (d) => Livreur.fromJson(d as Json));

  @override
  Future<Livreur> changerDisponibilite(bool disponible) => _appel(
    () => _dio.put('livreurs/moi/disponibilite', data: {'disponible': disponible}),
    (d) => Livreur.fromJson(d as Json),
  );

  @override
  Future<List<Collaboration>> listerMesCollaborations() =>
      _appel(() => _dio.get('livreurs/moi/collaborations'), (d) => _tableau(d, Collaboration.fromJson));

  @override
  Future<Collaboration> demanderCollaboration(String restaurantId, {String? message}) => _appel(
    () => _dio.post('livreurs/moi/collaborations', data: _sansNuls({'restaurantId': restaurantId, 'message': message})),
    (d) => Collaboration.fromJson(d as Json),
  );

  @override
  Future<List<Course>> listerMesCourses({String? restaurantId, bool? enCours}) => _appel(
    () => _dio.get(
      'livreurs/moi/courses',
      queryParameters: _sansNuls({'restaurantId': restaurantId, 'enCours': enCours}),
    ),
    (d) => _tableau(d, Course.fromJson),
  );

  @override
  Future<Gains> lireMesGains({required String du, required String au}) => _appel(
    () => _dio.get('livreurs/moi/gains', queryParameters: {'du': du, 'au': au}),
    (d) => Gains.fromJson(d as Json),
  );

  @override
  Future<List<Livreur>> listerLivreursRestaurant(String restaurantId) =>
      _appel(() => _dio.get('restaurants/$restaurantId/livreurs'), (d) => _tableau(d, Livreur.fromJson));

  @override
  Future<Livreur> ajouterLivreurRestaurant(String restaurantId, {required String nom, required String telephone}) =>
      _appel(
        () => _dio.post('restaurants/$restaurantId/livreurs', data: {'nom': nom, 'telephone': telephone}),
        (d) => Livreur.fromJson(d as Json),
      );

  @override
  Future<List<Collaboration>> listerCollaborationsRestaurant(String restaurantId, {StatutCollaboration? statut}) =>
      _appel(
        () => _dio.get(
          'restaurants/$restaurantId/collaborations',
          queryParameters: _sansNuls({'statut': statut?.valeur}),
        ),
        (d) => _tableau(d, Collaboration.fromJson),
      );

  @override
  Future<Collaboration> changerStatutCollaboration(
    String collaborationId,
    StatutCollaboration statut, {
    String? motif,
  }) => _appel(
    () =>
        _dio.post('collaborations/$collaborationId/statut', data: _sansNuls({'statut': statut.valeur, 'motif': motif})),
    (d) => Collaboration.fromJson(d as Json),
  );

  @override
  Future<Course> lireCourseCommande(String commandeId) =>
      _appel(() => _dio.get('commandes/$commandeId/course'), (d) => Course.fromJson(d as Json));

  @override
  Future<Course> attribuerCourse(String courseId, String livreurId) => _appel(
    () => _dio.post('courses/$courseId/attribution', data: {'livreurId': livreurId}),
    (d) => Course.fromJson(d as Json),
  );

  @override
  Future<Course> changerStatutCourse(
    String courseId,
    StatutCourse statut, {
    String? codeRemise,
    int? especesEncaissees,
  }) => _appel(
    () => _dio.post(
      'courses/$courseId/statut',
      data: _sansNuls({'statut': statut.valeur, 'codeRemise': codeRemise, 'especesEncaissees': especesEncaissees}),
    ),
    (d) => Course.fromJson(d as Json),
  );

  @override
  Future<Course> confirmerRemiseLivreur(String courseId) =>
      _appel(() => _dio.post('courses/$courseId/remise'), (d) => Course.fromJson(d as Json));

  @override
  Future<void> envoyerPositionCourse(String courseId, Position position) =>
      _appel(() => _dio.put('courses/$courseId/position', data: position.toJson()), (_) {});

  @override
  Future<Course> reinitialiserCodeRemise(String courseId) =>
      _appel(() => _dio.post('courses/$courseId/code/reinitialisation'), (d) => Course.fromJson(d as Json));

  @override
  Future<Course> signalerProblemeCourse(
    String courseId, {
    required TypeProbleme type,
    required String photoUrl,
    required Position position,
    int? especesEncaissees,
  }) => _appel(
    () => _dio.post(
      'courses/$courseId/probleme',
      data: _sansNuls({
        'type': type.valeur,
        'photoUrl': photoUrl,
        'position': position.toJson(),
        'especesEncaissees': especesEncaissees,
      }),
    ),
    (d) => Course.fromJson(d as Json),
  );

  @override
  Future<Ponctualite> lirePonctualite() =>
      _appel(() => _dio.get('livreurs/moi/ponctualite'), (d) => Ponctualite.fromJson(d as Json));

  @override
  Future<Avertissement> expliquerRetard(String avertissementId, {required MotifExcuse motif, String? description}) =>
      _appel(
        () => _dio.post(
          'avertissements/$avertissementId/raison',
          data: _sansNuls({'motif': motif.valeur, 'description': description}),
        ),
        (d) => Avertissement.fromJson(d as Json),
      );

  @override
  Future<List<Avertissement>> listerAvertissementsAdmin({bool contestes = false}) => _appel(
    () => _dio.get('admin/avertissements', queryParameters: {'contestes': contestes}),
    (d) => _tableau(d, Avertissement.fromJson),
  );

  @override
  Future<Avertissement> trancherAvertissement(String avertissementId, {required bool annuler}) => _appel(
    () => _dio.post(
      'admin/avertissements/$avertissementId/decision',
      data: {'decision': annuler ? 'annule' : 'maintenu'},
    ),
    (d) => Avertissement.fromJson(d as Json),
  );

  @override
  Future<Reclamation> reclamerCommande(
    String commandeId, {
    required MotifReclamation motif,
    String? description,
    String? photoUrl,
  }) => _appel(
    () => _dio.post(
      'commandes/$commandeId/reclamation',
      data: _sansNuls({'motif': motif.valeur, 'description': description, 'photoUrl': photoUrl}),
    ),
    (d) => Reclamation.fromJson(d as Json),
  );

  @override
  Future<List<ReclamationAdmin>> listerReclamationsAdmin({StatutReclamation? statut}) => _appel(
    () => _dio.get('admin/reclamations', queryParameters: _sansNuls({'statut': statut?.valeur})),
    (d) => _tableau(d, ReclamationAdmin.fromJson),
  );

  @override
  Future<ReclamationAdmin> trancherReclamation(
    String reclamationId, {
    required bool acceptee,
    String? reponse,
    bool rembourser = false,
    bool retirerGain = false,
  }) => _appel(
    () => _dio.post(
      'admin/reclamations/$reclamationId/decision',
      data: _sansNuls({
        'decision': (acceptee ? StatutReclamation.acceptee : StatutReclamation.refusee).valeur,
        'reponse': reponse,
        'rembourser': rembourser,
        'retirerGain': retirerGain,
      }),
    ),
    (d) => ReclamationAdmin.fromJson(d as Json),
  );

  @override
  Future<GainsLivreurs> lireGainsLivreursRestaurant(String restaurantId, {required String du, required String au}) =>
      _appel(
        () => _dio.get('restaurants/$restaurantId/livreurs/gains', queryParameters: {'du': du, 'au': au}),
        (d) => GainsLivreurs.fromJson(d as Json),
      );

  @override
  Stream<Course> suivreCourse(String courseId) => _fluxSse('courses/$courseId/flux', 'course', Course.fromJson);

  @override
  Future<List<Livreur>> listerLivreursAdmin({StatutLivreur? statut}) => _appel(
    () => _dio.get('admin/livreurs', queryParameters: _sansNuls({'statut': statut?.valeur})),
    (d) => _tableau(d, Livreur.fromJson),
  );

  @override
  Future<Livreur> deciderLivreur(String livreurId, StatutLivreur decision, {String? motif}) {
    assert(decision != StatutLivreur.enAttente, 'Décision : valide, refuse ou suspendu');
    return _appel(
      () => _dio.post(
        'admin/livreurs/$livreurId/decision',
        data: _sansNuls({'decision': decision.valeur, 'motif': motif}),
      ),
      (d) => Livreur.fromJson(d as Json),
    );
  }

  // --------------------------------------------------------- notifications

  @override
  Future<void> enregistrerAppareil(String jetonFcm, Plateforme plateforme) =>
      _appel(() => _dio.post('appareils', data: {'jetonFcm': jetonFcm, 'plateforme': plateforme.valeur}), (_) {});

  @override
  Future<void> oublierAppareil(String jetonFcm) =>
      _appel(() => _dio.delete('appareils/${Uri.encodeComponent(jetonFcm)}'), (_) {});

  @override
  Future<BoiteNotifications> listerMesNotifications({int page = 1, int taillePage = 20}) => _appel(
    () => _dio.get('notifications', queryParameters: {'page': page, 'taillePage': taillePage}),
    (d) => BoiteNotifications.fromJson(d as Json),
  );

  @override
  Future<void> marquerNotificationsLues({List<String>? ids}) =>
      _appel(() => _dio.post('notifications/lues', data: _sansNuls({'ids': ids})), (_) {});

  @override
  Future<String> publierAnnonce(CibleAnnonce cible, {required TexteBilingue titre, required TexteBilingue texte}) =>
      _appel(
        () => _dio.post(
          'admin/annonces',
          data: {'cible': cible.valeur, 'titre': titre.toJson(), 'texte': texte.toJson()},
        ),
        (d) => (d as Json)['id'] as String,
      );

  // ------------------------------------------------------------------ avis

  @override
  Future<PageAvis> listerAvis(String restaurantId, {int page = 1, int taillePage = 20}) => _appel(
    () => _dio.get('restaurants/$restaurantId/avis', queryParameters: {'page': page, 'taillePage': taillePage}),
    (d) => PageAvis.fromJson(d as Json),
  );

  @override
  Future<Avis> publierAvis(String restaurantId, {required int note, String? commentaire}) => _appel(
    () => _dio.post('restaurants/$restaurantId/avis', data: _sansNuls({'note': note, 'commentaire': commentaire})),
    (d) => Avis.fromJson(d as Json),
  );

  @override
  Future<Avis> repondreAvis(String avisId, String texte) =>
      _appel(() => _dio.put('avis/$avisId/reponse', data: {'texte': texte}), (d) => Avis.fromJson(d as Json));

  @override
  Future<List<Avis>> listerAvisAdmin({StatutAvis? statut, String? restaurantId, bool signales = false}) => _appel(
    () => _dio.get(
      'admin/avis',
      queryParameters: {..._filtreModeration(statut, signales), 'restaurantId': ?restaurantId},
    ),
    (d) => _tableau(d, Avis.fromJson),
  );

  @override
  Future<Avis> modererAvis(String avisId, StatutAvis statut, {String? motif}) => _appel(
    () => _dio.post('admin/avis/$avisId/moderation', data: _sansNuls({'statut': statut.valeur, 'motif': motif})),
    (d) => Avis.fromJson(d as Json),
  );

  Json _filtreModeration(StatutAvis? statut, bool signales) => {
    'statut': ?statut?.valeur,
    if (signales) 'signales': 'true',
  };

  @override
  Future<PageCommentaires> listerCommentaires(
    String restaurantId, {
    CibleCommentaire? cible,
    String? platId,
    int page = 1,
    int taillePage = 20,
  }) => _appel(
    () => _dio.get(
      'restaurants/$restaurantId/commentaires',
      queryParameters: {'cible': ?cible?.valeur, 'platId': ?platId, 'page': page, 'taillePage': taillePage},
    ),
    (d) => PageCommentaires.fromJson(d as Json),
  );

  @override
  Future<Commentaire> publierCommentaire(
    String restaurantId, {
    required String texte,
    CibleCommentaire? cible,
    String? platId,
    String? parentId,
  }) => _appel(
    () => _dio.post(
      'restaurants/$restaurantId/commentaires',
      data: {'texte': texte, 'cible': ?cible?.valeur, 'platId': ?platId, 'parentId': ?parentId},
    ),
    (d) => Commentaire.fromJson(d as Json),
  );

  @override
  Future<Commentaire> corrigerCommentaire(String commentaireId, String texte) => _appel(
    () => _dio.put('commentaires/$commentaireId', data: {'texte': texte}),
    (d) => Commentaire.fromJson(d as Json),
  );

  @override
  Future<void> supprimerCommentaire(String commentaireId) =>
      _appel(() => _dio.delete('commentaires/$commentaireId'), (_) {});

  @override
  Future<void> aimerCommentaire(String commentaireId) =>
      _appel(() => _dio.put('commentaires/$commentaireId/jaime'), (_) {});

  @override
  Future<void> nePlusAimerCommentaire(String commentaireId) =>
      _appel(() => _dio.delete('commentaires/$commentaireId/jaime'), (_) {});

  @override
  Future<void> signalerContenu(TypeContenuAvis type, String contenuId, MotifSignalement motif) => _appel(
    () => _dio.post('signalements', data: {'type': type.valeur, 'contenuId': contenuId, 'motif': motif.valeur}),
    (_) {},
  );

  @override
  Future<List<Commentaire>> listerCommentairesAdmin({StatutAvis? statut, bool signales = false}) => _appel(
    () => _dio.get('admin/commentaires', queryParameters: _filtreModeration(statut, signales)),
    (d) => _tableau(d, Commentaire.fromJson),
  );

  @override
  Future<Commentaire> modererCommentaire(String commentaireId, StatutAvis statut, {String? motif}) => _appel(
    () => _dio.post('admin/commentaires/$commentaireId/moderation', data: {'statut': statut.valeur, 'motif': ?motif}),
    (d) => Commentaire.fromJson(d as Json),
  );

  @override
  Future<NoteLivreur> noterLivreur(String courseId, {required int note, String? commentaire}) => _appel(
    () => _dio.put('courses/$courseId/note', data: {'note': note, 'commentaire': ?commentaire}),
    (d) => NoteLivreur.fromJson(d as Json),
  );

  @override
  Future<MesNotes> lireMesNotes() => _appel(() => _dio.get('livreurs/moi/notes'), (d) => MesNotes.fromJson(d as Json));

  @override
  Future<List<MoyenneLivreur>> lireMoyennesLivreurs(List<String> ids) => _appel(
    () => _dio.get('notes-livreurs', queryParameters: {'ids': ids.join(',')}),
    (d) => _tableau(d, MoyenneLivreur.fromJson),
  );

  @override
  Future<List<NoteLivreur>> listerNotesLivreursRestaurant(String restaurantId) =>
      _appel(() => _dio.get('restaurants/$restaurantId/notes-livreurs'), (d) => _tableau(d, NoteLivreur.fromJson));

  @override
  Future<List<NoteLivreur>> listerNotesLivreursAdmin({StatutAvis? statut, bool signales = false}) => _appel(
    () => _dio.get('admin/notes-livreurs', queryParameters: _filtreModeration(statut, signales)),
    (d) => _tableau(d, NoteLivreur.fromJson),
  );

  @override
  Future<NoteLivreur> modererNoteLivreur(String noteId, StatutAvis statut, {String? motif}) => _appel(
    () => _dio.post('admin/notes-livreurs/$noteId/moderation', data: {'statut': statut.valeur, 'motif': ?motif}),
    (d) => NoteLivreur.fromJson(d as Json),
  );

  // ---------------------------------------------------------- statistiques

  @override
  Future<Statistiques> lireStatistiquesRestaurant(String restaurantId, {required String du, required String au}) =>
      _appel(
        () => _dio.get('restaurants/$restaurantId/statistiques', queryParameters: {'du': du, 'au': au}),
        (d) => Statistiques.fromJson(d as Json),
      );

  @override
  Future<Uint8List> telechargerRapportRestaurant(String restaurantId, {required String du, required String au}) =>
      _pdf('restaurants/$restaurantId/rapport.pdf', du, au);

  @override
  Future<Statistiques> lireStatistiquesGlobales({required String du, required String au}) => _appel(
    () => _dio.get('admin/statistiques', queryParameters: {'du': du, 'au': au}),
    (d) => Statistiques.fromJson(d as Json),
  );

  @override
  Future<Uint8List> telechargerRapportGlobal({required String du, required String au}) =>
      _pdf('admin/rapport.pdf', du, au);

  /// Les erreurs d'un PDF arrivent en JSON dans un corps binaire : on les relit avant de convertir.
  Future<Uint8List> _pdf(String chemin, String du, String au) async {
    try {
      final r = await _dio.get<List<int>>(
        chemin,
        queryParameters: {'du': du, 'au': au},
        options: Options(responseType: ResponseType.bytes, headers: {'Accept': 'application/pdf'}),
      );
      return Uint8List.fromList(r.data!);
    } on DioException catch (e) {
      final d = e.response?.data;
      if (d is List<int>) throw _erreurDepuisCorps(e.response!.statusCode ?? 0, utf8.decode(d, allowMalformed: true));
      throw _convertir(e);
    }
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
