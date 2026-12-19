import 'dart:io';

import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/ecrans/client/suivi_commande.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations_fr.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l = AppLocalizationsFr();

  test('chaque code d\'erreur du contrat a son propre message', () {
    final source = File('../../packages/contracts/src/common.ts').readAsStringSync();
    final blocs = RegExp(r'CODES_ERREUR_(?:COMMUNS|METIER) = \{([\s\S]*?)\n\} as const').allMatches(source);
    final codes = {
      for (final b in blocs)
        ...RegExp(r'^\s+([A-Z][A-Z_]+):\s*\d{3}', multiLine: true).allMatches(b.group(1)!).map((m) => m.group(1)!),
    };
    expect(codes, contains('HORS_ZONE_LIVRAISON'));
    // Un statut inconnu (418) force le repli : un code sans message dédié tomberait sur « erreurInconnue ».
    final sansMessage = codes
        .where((c) => messageErreur(l, ErreurApi(c, statutHttp: 418)) == l.erreurInconnue)
        .toList();
    expect(sansMessage, isEmpty);
  });

  test('un code inconnu retombe sur le statut HTTP', () {
    expect(messageErreur(l, const ErreurApi('NOUVEAU_CODE', statutHttp: 404)), l.erreurIntrouvable);
    expect(messageErreur(l, const ErreurApi('NOUVEAU_CODE', statutHttp: 500)), l.erreurInconnue);
    expect(messageErreur(l, const ErreurApi(ErreurApi.reseau)), l.erreurReseau);
  });

  test('l\'estimation suit le délai de préparation du restaurant', () {
    Commande c(StatutCommande s, ModeCommande m) => Commande(
      id: 'c',
      numero: 'DR-1',
      restaurantId: 'r',
      clientId: 'u',
      mode: m,
      modePaiement: ModePaiement.especes,
      statut: s,
      lignes: const [],
      sousTotal: 0,
      fraisLivraison: 0,
      total: 0,
      creeLe: DateTime.utc(2026),
    );
    expect(minutesRestantes(c(StatutCommande.recue, ModeCommande.livraison), 25), 25 + minutesTrajet);
    expect(minutesRestantes(c(StatutCommande.enPreparation, ModeCommande.emporter), 25), 13);
    expect(minutesRestantes(c(StatutCommande.prete, ModeCommande.emporter), 25), isNull);
    expect(minutesRestantes(c(StatutCommande.livree, ModeCommande.livraison), 25), isNull);
  });
}
