import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'composants.dart';

/// Explique l'attente pendant le réveil du serveur, au bas de l'écran, sans bloquer l'app.
class BandeauReveil extends ConsumerWidget {
  const BandeauReveil({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reveil = ref.watch(reveilProvider);
    if (reveil == null) return child;
    return Stack(
      children: [
        child,
        ValueListenableBuilder(
          valueListenable: reveil.enCours,
          builder: (context, enCours, _) => enCours
              ? Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: SafeArea(
                    child: Semantics(
                      liveRegion: true,
                      child: Material(
                        color: Couleurs.encre,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  AppLocalizations.of(context).reveilServeur,
                                  style: texte(14, couleur: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
