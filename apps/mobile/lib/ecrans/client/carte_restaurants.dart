import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../etat/localisation.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/carte.dart';
import '../../ui/choix_position.dart' show BoutonMaPosition;
import '../../ui/composants.dart';
import '../pro/commun_pro.dart' show asynchrone;
import 'commun_client.dart';

/// 07 · Restaurants proches : carte et liste triée par distance.
class EcranCarteRestaurants extends ConsumerStatefulWidget {
  const EcranCarteRestaurants({super.key});

  @override
  ConsumerState<EcranCarteRestaurants> createState() => _EtatCarteRestaurants();
}

class _EtatCarteRestaurants extends ConsumerState<EcranCarteRestaurants> {
  final _lignes = <String, GlobalKey>{};
  String? _choisi;
  bool _recherche = false;

  @override
  void initState() {
    super.initState();
    _situerSansDemander();
  }

  /// Si l'autorisation est déjà donnée, les distances s'affichent sans rien toucher.
  Future<void> _situerSansDemander() async {
    if (!await ref.read(serviceLocalisationProvider).prete() || !mounted) return;
    try {
      await ref.read(maPositionProvider.notifier).situer();
    } on ErreurLocalisation {
      // Le bouton « Ma position » expliquera le problème.
    }
  }

  Future<void> _situer() async {
    setState(() => _recherche = true);
    await situerDansLaVille(context, ref);
    if (mounted) setState(() => _recherche = false);
  }

  void _choisir(String id) {
    setState(() => _choisi = id);
    final ligne = _lignes[id]?.currentContext;
    if (ligne != null) Scrollable.ensureVisible(ligne, duration: const Duration(milliseconds: 250));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final connue = ref.watch(maPositionProvider);
    final moi = connue != null && dansLaVille(connue) ? connue : null;
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTeteSimple(intitule: l.carteTitre, sousTitre: moi == null ? l.carteAideDistances : null),
          Expanded(
            child: asynchrone(
              context,
              ref.watch(restaurantsCarteProvider),
              () => ref.invalidate(restaurantsCarteProvider),
              (liste) {
                final tries = trierParDistance(liste, moi);
                final carte = Stack(
                  children: [
                    CarteOsm(
                      reperes: [
                        if (moi != null) repereMoi(l, moi),
                        // Le restaurant choisi est dessiné en dernier, au-dessus des autres.
                        for (final r in [
                          ...liste.where((r) => r.id != _choisi),
                          ...liste.where((r) => r.id == _choisi),
                        ])
                          repereRestaurant(r.position!, r.nom, choisi: r.id == _choisi, onTap: () => _choisir(r.id)),
                      ],
                    ),
                    Positioned(
                      right: Espace.e16,
                      bottom: Espace.e32,
                      child: BoutonMaPosition(enCours: _recherche, onPressed: _situer),
                    ),
                  ],
                );
                final lignes = liste.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(Espace.e24),
                          child: Text(
                            l.carteAucunRestaurant,
                            textAlign: TextAlign.center,
                            style: texte(15, couleur: Couleurs.gris),
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                        child: Column(
                          children: [
                            for (final (r, d) in tries)
                              _Ligne(
                                key: _lignes.putIfAbsent(r.id, GlobalKey.new),
                                restaurant: r,
                                distance: d,
                                choisi: r.id == _choisi,
                              ),
                          ],
                        ),
                      );
                return estLarge(context)
                    ? Row(
                        children: [
                          Expanded(flex: 3, child: carte),
                          Expanded(flex: 2, child: lignes),
                        ],
                      )
                    : Column(
                        children: [
                          Expanded(flex: 5, child: carte),
                          Expanded(flex: 4, child: lignes),
                        ],
                      );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Ligne extends ConsumerWidget {
  const _Ligne({super.key, required this.restaurant, required this.distance, required this.choisi});
  final RestaurantResume restaurant;
  final double? distance;
  final bool choisi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final r = restaurant;
    return Material(
      color: choisi ? Couleurs.indigoClair : Couleurs.blanc,
      child: InkWell(
        onTap: () => context.push('/client/restaurants/${r.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espace.e16, vertical: Espace.e12),
          child: Row(
            children: [
              Visuel(url: r.photoUrl, largeur: 56, hauteur: 56, rayon: Espace.e12, graine: r.nom),
              const SizedBox(width: Espace.e12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(16, graisse: 700)),
                    const SizedBox(height: 2),
                    Meta(metaRestaurant(context, ref, r)),
                    if (!r.ouvertMaintenant)
                      Text(l.restaurantFerme, style: texte(12, graisse: 600, couleur: Couleurs.pimentTexte)),
                  ],
                ),
              ),
              if (distance != null) ...[
                const SizedBox(width: Espace.e8),
                Text(formaterDistance(l, distance!), style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
