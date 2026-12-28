import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../alertes.dart';

Alertes creerAlertes() => _AlertesNavigateur();

class _AlertesNavigateur implements Alertes {
  // Safari sur iPhone n'a pas cette API hors app installée ; Chrome sur Android l'expose mais refuse le constructeur.
  final bool _prisesEnCharge = globalContext.has('Notification') && !web.window.navigator.userAgent.contains('Android');

  @override
  EtatAlertes get etat {
    if (!_prisesEnCharge) return EtatAlertes.indisponible;
    return switch (web.Notification.permission) {
      'granted' => EtatAlertes.accordees,
      'denied' => EtatAlertes.refusees,
      _ => EtatAlertes.aDemander,
    };
  }

  @override
  Future<EtatAlertes> demander() async {
    if (_prisesEnCharge) await web.Notification.requestPermission().toDart;
    return etat;
  }

  @override
  bool get horsChamp => web.document.visibilityState == 'hidden' || !web.document.hasFocus();

  @override
  void afficher({required String id, required String titre, required String texte, required void Function() onClic}) {
    if (etat != EtatAlertes.accordees) return;
    try {
      final n = web.Notification(
        titre,
        // Même `tag` : deux onglets ouverts n'affichent qu'une alerte.
        web.NotificationOptions(body: texte, icon: 'icons/Icon-192.png', tag: id),
      );
      n.onclick = (web.Event _) {
        web.window.focus();
        n.close();
        onClic();
      }.toJS;
    } catch (_) {
      // Navigateur qui refuse malgré l'autorisation : la bannière et la boîte restent.
    }
  }

  @override
  Stream<Map<String, String>> get ouvertures {
    late StreamController<Map<String, String>> sortie;
    JSFunction? ecoute;
    final conteneur = web.window.navigator.has('serviceWorker') ? web.window.navigator.serviceWorker : null;
    sortie = StreamController<Map<String, String>>(
      onListen: () {
        // Onglet ouvert par le clic : `?notif=1&type=…&lien=…`, retirés ensuite de l'adresse.
        final uri = Uri.base;
        if (uri.queryParameters['notif'] == '1') {
          sortie.add(uri.queryParameters);
          final reste = {...uri.queryParameters}
            ..removeWhere((k, _) => const {'notif', 'type', 'lien', 'notificationId'}.contains(k));
          // `replace(queryParameters: null)` garderait l'ancienne requête : on la vide explicitement.
          final propre = reste.isEmpty
              ? uri.replace(query: '').toString().replaceFirst('?', '')
              : uri.replace(queryParameters: reste).toString();
          web.window.history.replaceState(null, '', propre);
        }
        // Onglet déjà ouvert : message du service worker.
        ecoute = (web.MessageEvent e) {
          final d = e.data.dartify();
          if (d is Map && d['source'] == 'notification-cliquee' && d['donnees'] is Map) {
            sortie.add((d['donnees'] as Map).map((k, v) => MapEntry('$k', '$v')));
          }
        }.toJS;
        conteneur?.addEventListener('message', ecoute);
      },
      onCancel: () => conteneur?.removeEventListener('message', ecoute),
    );
    return sortie.stream;
  }
}
