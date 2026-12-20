// Génère web/firebase-config.js (lu par web/firebase-messaging-sw.js) depuis config.json :
//   dart run tool/config_firebase_web.dart [config.json]
// Le fichier généré est ignoré par git. Voir docs/configuration.md.
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  final source = File(args.isEmpty ? 'config.json' : args.first);
  if (!source.existsSync()) {
    stderr.writeln('${source.path} introuvable : copiez config.example.json vers config.json et remplissez-le.');
    exit(1);
  }
  final c = jsonDecode(source.readAsStringSync()) as Map<String, dynamic>;
  String v(String cle) => (c[cle] as String?) ?? '';
  final config = {
    'apiKey': v('FIREBASE_API_KEY'),
    'appId': v('FIREBASE_APP_ID'),
    'messagingSenderId': v('FIREBASE_SENDER_ID'),
    'projectId': v('FIREBASE_PROJECT_ID'),
  };
  if (config.values.any((x) => x.isEmpty)) {
    stderr.writeln('Clés FIREBASE_* incomplètes dans ${source.path}.');
    exit(1);
  }
  File('web/firebase-config.js').writeAsStringSync(
    '// Généré par tool/config_firebase_web.dart ; ne pas commiter.\n'
    'self.FIREBASE_CONFIG = ${const JsonEncoder.withIndent('  ').convert(config)};\n',
  );
  stdout.writeln('web/firebase-config.js écrit.');
}
