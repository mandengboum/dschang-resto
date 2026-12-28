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

/// Modes de commande proposés par un restaurant (sur place : toujours).
List<ModeCommande> modesProposes(RestaurantResume r) => [
  if (r.services.livraison) ModeCommande.livraison,
  if (r.services.emporter) ModeCommande.emporter,
  ModeCommande.surPlace,
];

/// Part du panier commandée dans un restaurant : elle devient une commande à elle seule,
/// avec son mode (livraison, à emporter, sur place) et sa clé d'idempotence.
class PanierRestaurant {
  const PanierRestaurant({
    required this.restaurant,
    required this.lignes,
    required this.mode,
    required this.cleIdempotence,
  });

  final RestaurantResume restaurant;
  final List<LignePanier> lignes;
  final ModeCommande mode;

  /// Clé d'idempotence de cette commande : générée une fois, réutilisée à chaque renvoi,
  /// renouvelée seulement quand cette part du panier change.
  final String cleIdempotence;

  int get nombre => lignes.fold(0, (s, l) => s + l.quantite);
  int get sousTotal => lignes.fold(0, (s, l) => s + l.total);

  /// Prix unique fixé par le restaurant, une fois par commande quel que soit le nombre de plats.
  int get fraisLivraison => mode == ModeCommande.livraison ? restaurant.services.fraisLivraison : 0;
  int get total => sousTotal + fraisLivraison;
  int quantite(String platId) => lignes.where((l) => l.plat.id == platId).fold(0, (s, l) => s + l.quantite);
}

/// Panier du client, séparé par restaurant : chaque restaurant reçoit sa propre commande.
/// Les prix affichés sont indicatifs : le serveur relit les prix à la commande.
class Panier {
  const Panier({this.groupes = const [], this.modePrefere = ModeCommande.livraison});

  /// Un groupe par restaurant, dans l'ordre d'ajout ; jamais de groupe sans plat.
  final List<PanierRestaurant> groupes;

  /// Dernier mode choisi, repris pour le restaurant suivant s'il le propose.
  final ModeCommande modePrefere;

  bool get vide => groupes.isEmpty;
  int get nombre => groupes.fold(0, (s, g) => s + g.nombre);
  int get sousTotal => groupes.fold(0, (s, g) => s + g.sousTotal);
  int get fraisLivraison => groupes.fold(0, (s, g) => s + g.fraisLivraison);
  int get total => sousTotal + fraisLivraison;
  bool get avecLivraison => groupes.any((g) => g.mode == ModeCommande.livraison);
  int quantite(String platId) => groupes.fold(0, (s, g) => s + g.quantite(platId));

  PanierRestaurant? groupe(String restaurantId) => groupes.where((g) => g.restaurant.id == restaurantId).firstOrNull;

  /// Mode de commande chez [r] : celui déjà choisi, sinon le dernier choisi ailleurs, s'il est proposé.
  ModeCommande modePour(RestaurantResume r) {
    final modes = modesProposes(r);
    final voulu = groupe(r.id)?.mode ?? modePrefere;
    return modes.contains(voulu) ? voulu : modes.first;
  }
}

const _uuid = Uuid();
const quantiteMax = 50;

/// Panier → JSON pour l'appareil (les clés d'idempotence sont gardées : un renvoi après relance reste le même).
String panierVersJson(Panier p) => jsonEncode({
  'groupes': [
    for (final g in p.groupes)
      {
        'restaurant': g.restaurant.toJsonResume(),
        'lignes': [
          for (final l in g.lignes) {'plat': l.plat.toJson(), 'quantite': l.quantite},
        ],
        'mode': g.mode.valeur,
        'cle': g.cleIdempotence,
      },
  ],
  'mode': p.modePrefere.valeur,
});

Panier? panierDepuisJson(String texte) {
  try {
    final j = jsonDecode(texte) as Map<String, dynamic>;
    // Ancien format : un seul restaurant, dont les champs sont à la racine.
    final groupes = (j['groupes'] as List? ?? [j]).cast<Map<String, dynamic>>();
    return Panier(
      groupes: [
        for (final g in groupes)
          if (g['restaurant'] != null && (g['lignes'] as List).isNotEmpty)
            PanierRestaurant(
              restaurant: RestaurantResume.fromJson(g['restaurant'] as Map<String, dynamic>),
              lignes: [
                for (final l in (g['lignes'] as List).cast<Map<String, dynamic>>())
                  LignePanier(Plat.fromJson(l['plat'] as Map<String, dynamic>), l['quantite'] as int),
              ],
              mode: ModeCommande.depuis(g['mode']),
              cleIdempotence: g['cle'] as String? ?? _uuid.v4(),
            ),
      ],
      modePrefere: ModeCommande.depuis(j['mode']),
    );
  } catch (_) {
    return null; // Format abîmé : on repart d'un panier vide.
  }
}

class ControleurPanier extends Notifier<Panier> {
  @override
  Panier build() {
    unawaited(_restaurer());
    return const Panier();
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

  /// Remplace la part de [r] (retirée si [lignes] est vide), sans toucher aux autres restaurants.
  void _remplacer(RestaurantResume r, List<LignePanier> lignes, {ModeCommande? mode}) {
    final nouveau = PanierRestaurant(
      restaurant: r,
      lignes: lignes,
      mode: mode ?? state.modePour(r),
      cleIdempotence: _uuid.v4(),
    );
    final existe = state.groupe(r.id) != null;
    state = Panier(
      groupes: [
        for (final g in state.groupes)
          if (g.restaurant.id != r.id) g else if (lignes.isNotEmpty) nouveau,
        if (!existe && lignes.isNotEmpty) nouveau,
      ],
      modePrefere: mode ?? state.modePrefere,
    );
  }

  void ajouter(RestaurantResume r, Plat p) {
    final lignes = state.groupe(r.id)?.lignes ?? const <LignePanier>[];
    final q = lignes.where((l) => l.plat.id == p.id).fold(0, (s, l) => s + l.quantite);
    if (q >= quantiteMax) return;
    _remplacer(
      r,
      q == 0
          ? [...lignes, LignePanier(p, 1)]
          : [for (final l in lignes) l.plat.id == p.id ? LignePanier(l.plat, l.quantite + 1) : l],
    );
  }

  void retirer(String platId) {
    final g = state.groupes.where((g) => g.quantite(platId) > 0).firstOrNull;
    if (g == null) return;
    _remplacer(g.restaurant, [
      for (final l in g.lignes)
        if (l.plat.id != platId) l else if (l.quantite > 1) LignePanier(l.plat, l.quantite - 1),
    ]);
  }

  void choisirMode(RestaurantResume r, ModeCommande m) {
    final g = state.groupe(r.id);
    if (g == null) {
      state = Panier(groupes: state.groupes, modePrefere: m);
    } else if (g.mode != m) {
      _remplacer(g.restaurant, g.lignes, mode: m);
    }
  }

  /// Nouvelle clé après un refus du restaurant : le serveur garde 24 h la réponse d'une clé, refus compris.
  void renouvelerCle(String cle) => state = Panier(
    groupes: [
      for (final g in state.groupes)
        if (g.cleIdempotence != cle)
          g
        else
          PanierRestaurant(restaurant: g.restaurant, lignes: g.lignes, mode: g.mode, cleIdempotence: _uuid.v4()),
    ],
    modePrefere: state.modePrefere,
  );

  /// Retire la part d'un restaurant une fois sa commande envoyée ; [cle] évite d'effacer une part modifiée depuis.
  void retirerEnvoyee(String cle) => state = Panier(
    groupes: [
      for (final g in state.groupes)
        if (g.cleIdempotence != cle) g,
    ],
    modePrefere: state.modePrefere,
  );

  void vider() => state = Panier(modePrefere: state.modePrefere);
}

final panierProvider = NotifierProvider<ControleurPanier, Panier>(ControleurPanier.new);
