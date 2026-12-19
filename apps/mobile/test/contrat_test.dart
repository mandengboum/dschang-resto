import 'dart:convert';
import 'dart:io';

import 'package:dschang_saveurs/api/modeles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import '../tool/generer_tokens.dart' as tokens;

/// Routes que l'app n'appelle jamais (rappel serveur à serveur de l'agrégateur).
const horsApp = {'recevoirNotificationAgregateur'};

/// Routes du sprint 2 (livraisons, notifications, avis, rapports, admin) pas encore branchées dans l'app :
/// leurs services ne sont pas encore livrés. Retirer une route d'ici quand sa méthode arrive dans ApiDschang.
const sprint2AVenir = {
  'ajouterLivreurRestaurant',
  'attribuerCourse',
  'changerDisponibilite',
  'changerStatutCollaboration',
  'changerStatutCourse',
  'deciderLivreur',
  'demanderCollaboration',
  'enregistrerAppareil',
  'inscrireLivreur',
  'lireCourseCommande',
  'lireMesGains',
  'lireMonProfilLivreur',
  'lireStatistiquesGlobales',
  'lireStatistiquesRestaurant',
  'listerAvis',
  'listerAvisAdmin',
  'listerCollaborationsRestaurant',
  'listerLivreursAdmin',
  'listerLivreursRestaurant',
  'listerMesCollaborations',
  'listerMesCourses',
  'listerMesNotifications',
  'marquerNotificationsLues',
  'modererAvis',
  'oublierAppareil',
  'publierAnnonce',
  'publierAvis',
  'repondreAvis',
  'suivreCourse',
  'telechargerRapportGlobal',
  'telechargerRapportRestaurant',
};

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
    expect(ops, containsAll(sprint2AVenir), reason: 'Une route « à venir » a disparu du contrat');
    expect(methodes, ops.difference(horsApp).difference(sprint2AVenir));
  });

  test('les enums Dart suivent les enums du contrat', () {
    final schemas = (contrat['components'] as YamlMap)['schemas'] as YamlMap;
    List<String> e(String nom) => ((schemas[nom] as YamlMap)['enum'] as YamlList).cast<String>();
    expect(StatutCommande.values.map((v) => v.valeur), e('StatutCommande'));
    expect(StatutReservation.values.map((v) => v.valeur), e('StatutReservation'));
    expect(StatutRestaurant.values.map((v) => v.valeur), e('StatutRestaurant'));
    expect(ModeCommande.values.map((v) => v.valeur), e('ModeCommande'));
    expect(ModePaiement.values.map((v) => v.valeur), e('ModePaiement'));
    expect(Role.values.map((v) => v.valeur), e('Role'));
  });

  test('lib/theme/tokens.g.dart est à jour avec design/tokens-charte.json', () {
    final attendu = tokens.genererTokens(jsonDecode(File(tokens.source).readAsStringSync()) as Map<String, dynamic>);
    expect(File(tokens.cible).readAsStringSync(), attendu, reason: 'Relancer : dart run tool/generer_tokens.dart');
  });
}
