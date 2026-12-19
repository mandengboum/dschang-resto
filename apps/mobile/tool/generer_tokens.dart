// Génère lib/theme/tokens.g.dart à partir de design/tokens-charte.json.
// Usage : dart run tool/generer_tokens.dart
// Le JSON vient de la maquette Figma ; on ne recopie jamais les valeurs à la main.
import 'dart:convert';
import 'dart:io';

const source = 'design/tokens-charte.json';
const cible = 'lib/theme/tokens.g.dart';

String genererTokens(Map<String, dynamic> json) {
  final b = StringBuffer()
    ..writeln('// FICHIER GÉNÉRÉ par tool/generer_tokens.dart depuis $source.')
    ..writeln('// Ne pas modifier à la main : relancer `dart run tool/generer_tokens.dart`.')
    ..writeln('// ignore_for_file: constant_identifier_names')
    ..writeln()
    ..writeln("import 'dart:ui' show Color;")
    ..writeln();

  b.writeln('/// Couleurs de la charte.');
  b.writeln('abstract final class Couleurs {');
  (json['couleurs'] as Map<String, dynamic>).forEach((nom, hex) {
    final h = (hex as String).replaceFirst('#', '').toUpperCase();
    b.writeln('  static const $nom = Color(0xFF$h);');
  });
  b.writeln('}');
  b.writeln();

  final typo = json['typo'] as Map<String, dynamic>;
  final couleurs = json['couleurs'] as Map<String, dynamic>;
  String resoudre(String v) {
    v = v.trim();
    if (v.startsWith('#')) return 'Color(0xFF${v.substring(1).toUpperCase()})';
    if (!couleurs.containsKey(v)) throw StateError('Couleur inconnue : $v');
    return 'Couleurs.$v';
  }

  b.writeln('/// Couleurs (fond, texte) des pastilles de statut de commande.');
  b.writeln('abstract final class CouleursStatut {');
  final statuts = (json['roles'] as Map<String, dynamic>)['statuts'] as Map<String, dynamic>;
  statuts.forEach((nom, v) {
    final parts = (v as String).split('/');
    b.writeln('  static const ${nom}Fond = ${resoudre(parts[0])};');
    b.writeln('  static const ${nom}Texte = ${resoudre(parts[1])};');
  });
  b.writeln('}');
  b.writeln();

  b.writeln('/// Typographie : familles et échelle (tailles en points logiques).');
  b.writeln('abstract final class Typo {');
  b.writeln("  static const familleTitres = '${typo['titres']['famille']}';");
  b.writeln("  static const familleTexte = '${typo['texte']['famille']}';");
  (typo['echelle'] as Map<String, dynamic>).forEach((nom, v) {
    b.writeln('  static const double $nom = ${(v as num).toDouble()};');
  });
  b.writeln('}');
  b.writeln();

  b.writeln('/// Espacements autorisés.');
  b.writeln('abstract final class Espace {');
  for (final v in json['espacements'] as List) {
    b.writeln('  static const double e$v = ${(v as num).toDouble()};');
  }
  b.writeln('}');
  b.writeln();

  b.writeln('/// Rayons des coins.');
  b.writeln('abstract final class Rayons {');
  (json['rayons'] as Map<String, dynamic>).forEach((nom, v) {
    b.writeln('  static const double $nom = ${(v as num).toDouble()};');
  });
  b.writeln('}');
  b.writeln();

  b.writeln('/// Tailles de référence.');
  b.writeln('abstract final class Tailles {');
  (json['tailles'] as Map<String, dynamic>).forEach((nom, v) {
    if (v is num) b.writeln('  static const double $nom = ${v.toDouble()};');
  });
  b.writeln('}');
  return b.toString();
}

void main() {
  final json = jsonDecode(File(source).readAsStringSync()) as Map<String, dynamic>;
  File(cible).writeAsStringSync(genererTokens(json));
  stdout.writeln('$cible régénéré depuis $source');
}
