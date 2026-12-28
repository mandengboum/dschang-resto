import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../etat/panier.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../api/modeles.dart';
import '../../ui/adaptatif.dart';
import '../../ui/barre_espaces.dart';
import '../../ui/composants.dart';
import '../../ui/mouvement.dart';
import 'fiche_restaurant.dart';
import 'onglets_a_venir.dart';

/// Coquille des onglets client : Accueil, Recherche, Commandes, Réservations, Profil.
class CoquilleClient extends ConsumerWidget {
  const CoquilleClient({super.key, required this.coquille});
  final StatefulNavigationShell coquille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panier = ref.watch(panierProvider);
    // Accueil et Recherche : le panier reste à portée pendant qu'on passe d'un restaurant à l'autre.
    final montrerPanier = !panier.vide && coquille.currentIndex <= 1;
    return AvecBarreEspaces(
      espace: Role.client,
      child: Scaffold(
        backgroundColor: Couleurs.blanc,
        body: FonduChangement(cle: coquille.currentIndex, child: coquille),
        bottomNavigationBar: estLarge(context)
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (montrerPanier)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e8),
                      child: BarrePanier(panier: panier),
                    ),
                  BarreOngletsClient(
                    actif: coquille.currentIndex,
                    onChoisir: (i) {
                      // Les listes Commandes et Réservations sont relues à chaque ouverture de leur onglet.
                      if (i == 2) ref.invalidate(mesCommandesProvider);
                      if (i == 3) ref.invalidate(mesReservationsProvider);
                      coquille.goBranch(i, initialLocation: i == coquille.currentIndex);
                    },
                  ),
                ],
              ),
      ),
    );
  }
}

class BarreOngletsClient extends StatelessWidget {
  const BarreOngletsClient({super.key, required this.actif, required this.onChoisir});
  final int actif;
  final ValueChanged<int> onChoisir;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final onglets = [
      (Icons.home_outlined, l.ongletAccueil),
      (Icons.search_rounded, l.ongletRecherche),
      (Icons.shopping_bag_outlined, l.ongletCommandes),
      (Icons.calendar_today_outlined, l.ongletReservations),
      (Icons.person_outline_rounded, l.ongletProfil),
    ];
    return Container(
      decoration: const BoxDecoration(
        color: Couleurs.blanc,
        border: Border(top: BorderSide(color: Couleurs.ligne)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: Tailles.barreOnglets - 14,
          child: Row(
            children: [
              for (var i = 0; i < onglets.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == actif,
                    button: true,
                    child: InkWell(
                      onTap: () => onChoisir(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: duree(context, Mouvement.moyen),
                            curve: Mouvement.courbe,
                            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                            decoration: BoxDecoration(
                              color: i == actif ? Couleurs.indigoClair : Couleurs.indigoClair.withValues(alpha: 0),
                              borderRadius: BorderRadius.circular(Rayons.pilule),
                            ),
                            child: Icon(onglets[i].$1, size: 22, color: i == actif ? Couleurs.indigo : Couleurs.gris),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            onglets[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: texte(
                              Typo.onglet,
                              graisse: i == actif ? 700 : 500,
                              couleur: i == actif ? Couleurs.indigo : Couleurs.gris,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
