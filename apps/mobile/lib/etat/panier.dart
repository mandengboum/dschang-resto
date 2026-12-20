import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../api/modeles.dart';
import 'preferences.dart';

class LignePanier {
  const LignePanier(this.plat, this.quantite);
  final Plat plat;
  final int quantite;
  int get total => plat.prix * quantite;
}

/// Panier d'un seul restaurant. Les prix affichés sont indicatifs :
/// le serveur relit les prix à la commande.
class Panier {
  const Panier({
    this.restaurant,
    this.lignes = const [],
    this.mode = ModeCommande.livraison,
    required this.cleIdempotence,
  });

  final RestaurantResume? restaurant;
  final List<LignePanier> lignes;
  final ModeCommande mode;

  /// Clé d'idempotence de la commande en cours : générée une fois, réutilisée à chaque renvoi,
  /// renouvelée seulement quand le panier change ou après une commande réussie.
  final String cleIdempotence;

  bool get vide => lignes.isEmpty;
  int get nombre => lignes.fold(0, (s, l) => s + l.quantite);
  int get sousTotal => lignes.fold(0, (s, l) => s + l.total);
  int get fraisLivraison => mode == ModeCommande.livraison ? (restaurant?.services.fraisLivraison ?? 0) : 0;
  int get total => sousTotal + fraisLivraison;
  int quantite(String platId) => lignes.where((l) => l.plat.id == platId).fold(0, (s, l) => s + l.quantite);
}

const _uuid = Uuid();
const quantiteMax = 50;

/// Panier → JSON pour l'appareil (la clé d'idempotence est gardée : un renvoi après relance reste le même).
String panierVersJson(Panier p) => jsonEncode({
  'restaurant': p.restaurant?.toJsonResume(),
  'lignes': [
    for (final l in p.lignes) {'plat': l.plat.toJson(), 'quantite': l.quantite},
  ],
  'mode': p.mode.valeur,
  'cle': p.cleIdempotence,
});

Panier? panierDepuisJson(String texte) {
  try {
    final j = jsonDecode(texte) as Map<String, dynamic>;
    final lignes = [
      for (final l in (j['lignes'] as List).cast<Map<String, dynamic>>())
        LignePanier(Plat.fromJson(l['plat'] as Map<String, dynamic>), l['quantite'] as int),
    ];
    final r = j['restaurant'] as Map<String, dynamic>?;
    return Panier(
      restaurant: r == null || lignes.isEmpty ? null : RestaurantResume.fromJson(r),
      lignes: r == null ? const [] : lignes,
      mode: ModeCommande.depuis(j['mode']),
      cleIdempotence: j['cle'] as String? ?? _uuid.v4(),
    );
  } catch (_) {
    return null; // Format ancien ou abîmé : on repart d'un panier vide.
  }
}

class ControleurPanier extends Notifier<Panier> {
  @override
  Panier build() {
    unawaited(_restaurer());
    return Panier(cleIdempotence: _uuid.v4());
  }

  PreferencesLocales get _prefs => ref.read(preferencesProvider);

  Future<void> _restaurer() async {
    final texte = await _prefs.lire(ClesPreferences.panier);
    final p = texte == null ? null : panierDepuisJson(texte);
    // Si l'utilisateur a déjà rempli le panier pendant la lecture, on garde le sien.
    if (p != null && state.vide && ref.mounted) state = p;
  }

  @override
  set state(Panier valeur) {
    super.state = valeur;
    unawaited(_prefs.ecrire(ClesPreferences.panier, valeur.vide ? null : panierVersJson(valeur)));
  }

  Panier _modifie({RestaurantResume? restaurant, List<LignePanier>? lignes, ModeCommande? mode}) {
    final l = lignes ?? state.lignes;
    return Panier(
      restaurant: l.isEmpty ? null : (restaurant ?? state.restaurant),
      lignes: l,
      mode: mode ?? state.mode,
      cleIdempotence: _uuid.v4(),
    );
  }

  /// Vrai si ajouter un plat de [r] viderait le panier d'un autre restaurant.
  bool changeraitDeRestaurant(RestaurantResume r) => !state.vide && state.restaurant?.id != r.id;

  void ajouter(RestaurantResume r, Plat p) {
    final base = changeraitDeRestaurant(r) ? <LignePanier>[] : state.lignes;
    final q = base.where((l) => l.plat.id == p.id).fold(0, (s, l) => s + l.quantite);
    if (q >= quantiteMax) return;
    final lignes = q == 0
        ? [...base, LignePanier(p, 1)]
        : [for (final l in base) l.plat.id == p.id ? LignePanier(l.plat, l.quantite + 1) : l];
    state = _modifie(restaurant: r, lignes: lignes);
  }

  void retirer(String platId) {
    final lignes = <LignePanier>[
      for (final l in state.lignes)
        if (l.plat.id != platId) l else if (l.quantite > 1) LignePanier(l.plat, l.quantite - 1),
    ];
    state = _modifie(lignes: lignes);
  }

  void choisirMode(ModeCommande m) {
    if (m != state.mode) state = _modifie(mode: m);
  }

  void vider() => state = Panier(mode: state.mode, cleIdempotence: _uuid.v4());
}

final panierProvider = NotifierProvider<ControleurPanier, Panier>(ControleurPanier.new);
