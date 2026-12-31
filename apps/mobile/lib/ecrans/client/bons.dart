import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_retard.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';

/// Bons encore utilisables, le premier à finir en tête.
final bonsProvider = FutureProvider.autoDispose<List<Bon>>(
  (ref) async => [
    for (final b in await ref.watch(apiProvider).listerMesBons())
      if (b.statut == StatutBon.disponible) b,
  ],
);

/// Rappelle au client ses bons disponibles, ou seulement celui de la commande [commandeId].
class EncartBon extends ConsumerWidget {
  const EncartBon({super.key, this.commandeId});
  final String? commandeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final bons = ref.watch(bonsProvider).value ?? const [];
    return Column(
      children: [
        for (final b in bons.where((b) => commandeId == null || b.commandeId == commandeId))
          Container(
            margin: const EdgeInsets.only(top: Espace.e12),
            padding: const EdgeInsets.all(Espace.e14),
            decoration: BoxDecoration(color: Couleurs.feuilleClair, borderRadius: BorderRadius.circular(Rayons.bouton)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.card_giftcard_rounded, color: Couleurs.feuilleTexte),
                const SizedBox(width: Espace.e12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.bonTitre(formaterXaf(context, b.montant)),
                        style: texte(15, graisse: 700, couleur: Couleurs.feuilleTexte),
                      ),
                      Text(
                        l.bonAide(b.restaurantNom, DateFormat('d MMMM', l.localeName).format(b.expireLe.toLocal())),
                        style: texte(14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
