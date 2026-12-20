import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Android : dossier de l'app sur le stockage partagé (`Android/data/APPLI/files`, visible dans « Fichiers »).
/// iOS : dossier Documents, visible dans l'app Fichiers (UIFileSharingEnabled).
Future<String> ecrireFichier(Uint8List octets, String nom) async {
  final dossier =
      (Platform.isAndroid ? await getExternalStorageDirectory() : null) ?? await getApplicationDocumentsDirectory();
  final f = File('${dossier.path}${Platform.pathSeparator}$nom');
  await f.writeAsBytes(octets, flush: true);
  return f.path;
}

/// Ouvre la feuille de partage du système (WhatsApp, Drive, e-mail, « Enregistrer dans Fichiers »).
Future<void> partagerFichier(String chemin, String type) async {
  await SharePlus.instance.share(ShareParams(files: [XFile(chemin, mimeType: type)]));
}

const partagePossible = true;
