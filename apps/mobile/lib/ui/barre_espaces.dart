import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/modeles.dart';
import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'adaptatif.dart';
import 'composants.dart';
import 'mouvement.dart';

/// Sur téléphone, ajoute au-dessus des onglets le choix « Client | Restaurateur » d'un compte qui a
/// un rôle en plus de client. Un simple client ne voit rien, et sur grand écran le menu de la barre
/// du haut ([SelecteurEspace]) joue ce rôle.
class AvecBarreEspaces extends ConsumerWidget {
  const AvecBarreEspaces({super.key, required this.espace, required this.child});
  final Role espace;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(sessionProvider).utilisateur?.roles ?? const <Role>[];
    if (estLarge(context) || roles.length < 2) return child;
    return Column(
      children: [
        BarreEspaces(actuel: espace, roles: roles),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
        ),
      ],
    );
  }
}

class BarreEspaces extends StatelessWidget {
  const BarreEspaces({super.key, required this.actuel, required this.roles});
  final Role actuel;
  final List<Role> roles;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final espaces = Role.values.where(roles.contains).toList();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: Couleurs.indigo,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16, vertical: Espace.e4),
            child: Semantics(
              container: true,
              label: l.espacesTitre,
              child: Row(
                children: [
                  for (final r in espaces) Expanded(child: _segment(context, l, r, icone: espaces.length < 3)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Zone tactile de 48 px autour d'une pilule plus fine. Sans icône à partir de trois espaces.
  Widget _segment(BuildContext context, AppLocalizations l, Role r, {required bool icone}) {
    final actif = r == actuel;
    final couleur = actif ? Couleurs.indigo : Couleurs.blanc;
    return Semantics(
      selected: actif,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Rayons.pilule),
        onTap: actif ? null : () => context.go(accueilDuRole(r)),
        child: SizedBox(
          height: Tailles.zoneTactileMin,
          child: Center(
            child: AnimatedContainer(
              duration: duree(context, Mouvement.moyen),
              curve: Mouvement.courbe,
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: Espace.e8),
              decoration: BoxDecoration(
                color: actif ? Couleurs.blanc : Couleurs.blanc.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(Rayons.pilule),
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icone) ...[Icon(iconeRole(r), size: 18, color: couleur), const SizedBox(width: Espace.e8)],
                    Text(
                      libelleRoleCourt(l, r),
                      style: texte(14, graisse: actif ? 700 : 600, couleur: couleur),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
