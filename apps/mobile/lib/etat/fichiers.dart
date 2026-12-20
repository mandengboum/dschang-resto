import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'plateforme/fichier.dart' as plateforme;

/// Enregistre un fichier reçu (rapport PDF) sur l'appareil et permet de le partager.
abstract interface class EnregistreurFichiers {
  /// Renvoie le chemin (mobile) ou le nom du fichier téléchargé (web).
  Future<String> enregistrer(Uint8List octets, String nom);

  /// Vrai si [partager] ouvre la feuille de partage du système (faux sur le web).
  bool get partagePossible;
  Future<void> partager(String chemin);
}

class EnregistreurAppareil implements EnregistreurFichiers {
  const EnregistreurAppareil();

  @override
  Future<String> enregistrer(Uint8List octets, String nom) => plateforme.ecrireFichier(octets, nom);

  @override
  bool get partagePossible => plateforme.partagePossible;

  @override
  Future<void> partager(String chemin) => plateforme.partagerFichier(chemin, 'application/pdf');
}

/// Pour les tests : garde les fichiers en mémoire.
class EnregistreurMemoire implements EnregistreurFichiers {
  final fichiers = <String, Uint8List>{};
  final partages = <String>[];

  @override
  Future<String> enregistrer(Uint8List octets, String nom) async {
    fichiers[nom] = octets;
    return '/memoire/$nom';
  }

  @override
  bool get partagePossible => true;

  @override
  Future<void> partager(String chemin) async => partages.add(chemin);
}

final enregistreurFichiersProvider = Provider<EnregistreurFichiers>((ref) => const EnregistreurAppareil());
