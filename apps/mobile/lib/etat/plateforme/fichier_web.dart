import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Web : le navigateur télécharge le fichier (dossier Téléchargements).
Future<String> ecrireFichier(Uint8List octets, String nom) async {
  final blob = web.Blob([octets.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf'));
  final url = web.URL.createObjectURL(blob);
  final lien = web.HTMLAnchorElement()
    ..href = url
    ..download = nom
    ..style.display = 'none';
  web.document.body?.append(lien);
  lien.click();
  lien.remove();
  // Laisse le temps au navigateur de lancer le téléchargement avant de libérer l'URL.
  Future<void>.delayed(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  return nom;
}

Future<void> partagerFichier(String chemin, String type) async {}

const partagePossible = false;
