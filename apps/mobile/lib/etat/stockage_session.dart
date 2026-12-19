import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/modeles.dart';

/// Où la session est gardée entre deux lancements.
abstract interface class StockageSession {
  Future<Session?> lire();
  Future<void> ecrire(Session? session);
}

class StockageSessionSecurise implements StockageSession {
  StockageSessionSecurise([FlutterSecureStorage? stockage]) : _s = stockage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  static const _cle = 'session';

  @override
  Future<Session?> lire() async {
    try {
      final v = await _s.read(key: _cle);
      return v == null ? null : Session.fromJson(jsonDecode(v) as Json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> ecrire(Session? session) =>
      session == null ? _s.delete(key: _cle) : _s.write(key: _cle, value: jsonEncode(session.toJson()));
}

class StockageSessionMemoire implements StockageSession {
  Session? _v;
  @override
  Future<Session?> lire() async => _v;
  @override
  Future<void> ecrire(Session? session) async => _v = session;
}
