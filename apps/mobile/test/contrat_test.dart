import 'dart:convert';
import 'dart:io';

import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import '../tool/generer_tokens.dart' as tokens;

/// Routes que l'app n'appelle jamais (rappel serveur à serveur de l'agrégateur).
// lireVideo : l'app affiche ces fichiers par leur URL, sans appel dédié.
const horsApp = {'recevoirNotificationAgregateur', 'lireVideo'};

void main() {
  final contrat = loadYaml(File('../../packages/contracts/openapi/api-v1.yaml').readAsStringSync()) as YamlMap;

  test('chaque operationId du contrat a sa méthode dans ApiDschang, et inversement', () {
    final ops = <String>{};
    (contrat['paths'] as YamlMap).forEach((_, chemin) {
      (chemin as YamlMap).forEach((verbe, op) {
        if (op is YamlMap && op['operationId'] != null) ops.add(op['operationId'] as String);
      });
    });
    final source = File('lib/api/api_dschang.dart').readAsStringSync();
    final methodes = RegExp(
      r'^\s+(?:Future|Stream)<[^;]*?>\s+(\w+)\(',
      multiLine: true,
    ).allMatches(source).map((m) => m.group(1)!).toSet();
    expect(methodes, ops.difference(horsApp));
  });

  test('les enums Dart suivent les enums du contrat', () {
    final schemas = (contrat['components'] as YamlMap)['schemas'] as YamlMap;
    List<String> e(String nom) => ((schemas[nom] as YamlMap)['enum'] as YamlList).cast<String>();
    expect(StatutCommande.values.map((v) => v.valeur), e('StatutCommande'));
    expect(StatutReservation.values.map((v) => v.valeur), e('StatutReservation'));
    expect(StatutRestaurant.values.map((v) => v.valeur), e('StatutRestaurant'));
    expect(StatutCourse.values.map((v) => v.valeur), e('StatutCourse'));
    expect(StatutVersement.values.map((v) => v.valeur), e('StatutVersement'));
    expect(TypeProbleme.values.map((v) => v.valeur), e('TypeProbleme'));
    expect(MotifReclamation.values.map((v) => v.valeur), e('MotifReclamation'));
    expect(StatutReclamation.values.map((v) => v.valeur), e('StatutReclamation'));
    expect(ModeCommande.values.map((v) => v.valeur), e('ModeCommande'));
    expect(ModePaiement.values.map((v) => v.valeur), e('ModePaiement'));
    expect(Role.values.map((v) => v.valeur), e('Role'));
  });

  test('lib/theme/tokens.g.dart est à jour avec design/tokens-charte.json', () {
    final attendu = tokens.genererTokens(jsonDecode(File(tokens.source).readAsStringSync()) as Map<String, dynamic>);
    expect(File(tokens.cible).readAsStringSync(), attendu, reason: 'Relancer : dart run tool/generer_tokens.dart');
  });
}
