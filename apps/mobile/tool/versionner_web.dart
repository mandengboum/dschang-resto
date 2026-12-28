import 'dart:convert';
import 'dart:io';

/// Donne un numéro de version aux fichiers de `build/web`, après `flutter build web`.
///
/// L'hébergeur laisse les navigateurs garder les fichiers plusieurs minutes. Avec une adresse différente à chaque
/// publication, ils ne peuvent plus mélanger ou rejouer une ancienne version. `web/index.html` compare aussi sa
/// version à `publication.json` pour se mettre à jour.
///
///   dart run tool/versionner_web.dart `version` [dossier]
void main(List<String> args) {
  if (args.isEmpty || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(args.first)) {
    stderr.writeln('Usage : dart run tool/versionner_web.dart <version> [dossier]');
    exit(64);
  }
  final version = args.first;
  final dossier = args.length > 1 ? args[1] : 'build/web';

  void remplacer(String fichier, Map<String, String> changements) {
    final f = File('$dossier/$fichier');
    var contenu = f.readAsStringSync();
    changements.forEach((avant, apres) {
      // Un changement de Flutter ou d'index.html doit se voir ici, pas chez les visiteurs.
      if (avant.allMatches(contenu).length != 1) {
        stderr.writeln('$fichier : « $avant » devrait apparaître une seule fois.');
        exit(1);
      }
      contenu = contenu.replaceFirst(avant, apres);
    });
    f.writeAsStringSync(contenu);
  }

  remplacer('flutter_bootstrap.js', {
    '"mainWasmPath":"main.dart.wasm"': '"mainWasmPath":"main.dart.wasm?v=$version"',
    '"jsSupportRuntimePath":"main.dart.mjs"': '"jsSupportRuntimePath":"main.dart.mjs?v=$version"',
    '"mainJsPath":"main.dart.js"': '"mainJsPath":"main.dart.js?v=$version"',
  });
  remplacer('index.html', {"var version = '';": "var version = '$version';"});
  File('$dossier/publication.json').writeAsStringSync(jsonEncode({'version': version}));
}
