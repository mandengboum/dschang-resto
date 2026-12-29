import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'erreur_api.dart';

/// L'hébergement gratuit endort le serveur après 15 minutes sans visite, et son réveil dépasse le délai
/// d'une requête. Avant la première requête, puis après un long silence, on attend donc que `/health`
/// réponde. La requête elle-même ne part qu'une fois : rien n'est envoyé en double.
class ReveilServeur {
  ReveilServeur(
    String urlApi, {
    Dio? dio,
    this.patience = const Duration(minutes: 3),
    this.pause = const Duration(seconds: 3),
    this.delaiAffichage = const Duration(seconds: 3),
    this.validite = const Duration(minutes: 10),
  }) : _sante = Uri.parse(urlApi).resolve('/health').toString(),
       _dio = dio ?? Dio() {
    // Sur le web, connectTimeout court jusqu'à la réponse : il doit laisser le temps au réveil.
    _dio.options
      ..connectTimeout = const Duration(seconds: 60)
      ..receiveTimeout = const Duration(seconds: 60);
  }

  final String _sante;
  final Dio _dio;

  /// Durée totale d'attente avant d'abandonner.
  final Duration patience;
  final Duration pause;

  /// L'attente n'est signalée à l'écran qu'au-delà de ce délai.
  final Duration delaiAffichage;

  /// Durée pendant laquelle une réponse prouve que le serveur est éveillé.
  final Duration validite;

  /// Vrai quand l'attente dure assez pour être expliquée à l'utilisateur.
  final enCours = ValueNotifier(false);

  final _horloge = Stopwatch()..start();
  Duration? _derniereReponse;
  Future<void>? _attente;

  /// À appeler à chaque réponse du serveur.
  void signalerReponse() => _derniereReponse = _horloge.elapsed;

  /// Se termine quand le serveur répond ; lève [ErreurApi] RESEAU s'il est injoignable.
  Future<void> attendre() {
    final vu = _derniereReponse;
    if (vu != null && _horloge.elapsed - vu < validite) return Future.value();
    return _attente ??= _interroger().whenComplete(() => _attente = null);
  }

  Future<void> _interroger() async {
    final affichage = Timer(delaiAffichage, () => enCours.value = true);
    final debut = _horloge.elapsed;
    var reveil = false;
    try {
      while (true) {
        try {
          await _dio.get<dynamic>(_sante);
          signalerReponse();
          return;
        } on DioException catch (e) {
          reveil |= switch (e.type) {
            DioExceptionType.connectionTimeout || DioExceptionType.receiveTimeout => true,
            DioExceptionType.badResponse => true,
            _ => false,
          };
          // Refus immédiat dès le premier essai : c'est l'appareil qui n'a pas de réseau.
          if (!reveil || _horloge.elapsed - debut >= patience) throw const ErreurApi(ErreurApi.reseau);
        }
        await Future<void>.delayed(pause);
      }
    } finally {
      affichage.cancel();
      enCours.value = false;
    }
  }
}

/// Retient chaque requête jusqu'à ce que le serveur soit éveillé.
class IntercepteurReveil extends Interceptor {
  IntercepteurReveil(this.reveil);
  final ReveilServeur reveil;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    try {
      await reveil.attendre();
      handler.next(options);
    } on ErreurApi catch (e) {
      handler.reject(DioException(requestOptions: options, error: e));
    }
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    reveil.signalerReponse();
    handler.next(response);
  }
}
