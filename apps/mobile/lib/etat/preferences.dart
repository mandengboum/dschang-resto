import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Petites valeurs gardées sur l'appareil entre deux lancements : langue, panier, rôle de démo,
/// écrans de bienvenue déjà vus.
/// (La session réelle, elle, reste dans le stockage chiffré : voir StockageSession.)
abstract interface class PreferencesLocales {
  Future<String?> lire(String cle);

  /// `null` efface la valeur.
  Future<void> ecrire(String cle, String? valeur);
}

class PreferencesAppareil implements PreferencesLocales {
  PreferencesAppareil([SharedPreferencesAsync? p]) : _instance = p;
  SharedPreferencesAsync? _instance;

  // Créé à la première lecture : sans greffon (tests), le constructeur lève une erreur.
  SharedPreferencesAsync get _p => _instance ??= SharedPreferencesAsync();

  // Une préférence illisible ne doit jamais empêcher l'app de démarrer.
  @override
  Future<String?> lire(String cle) async {
    try {
      return await _p.getString(cle);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> ecrire(String cle, String? valeur) async {
    try {
      valeur == null ? await _p.remove(cle) : await _p.setString(cle, valeur);
    } catch (_) {
      // Sans stockage, l'app fonctionne comme avant : rien n'est gardé.
    }
  }
}

class PreferencesMemoire implements PreferencesLocales {
  PreferencesMemoire([Map<String, String>? depart]) : valeurs = {...?depart};
  final Map<String, String> valeurs;

  @override
  Future<String?> lire(String cle) async => valeurs[cle];

  @override
  Future<void> ecrire(String cle, String? valeur) async => valeur == null ? valeurs.remove(cle) : valeurs[cle] = valeur;
}

final preferencesProvider = Provider<PreferencesLocales>((ref) => PreferencesAppareil());

/// Clés utilisées.
abstract final class ClesPreferences {
  static const langue = 'langue';
  static const panier = 'panier';
  static const roleDemo = 'role_demo';
  static const bienvenueVue = 'bienvenue_vue';
}
