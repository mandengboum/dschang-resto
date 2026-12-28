import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../restaurateur/etat_restaurateur.dart' show courseCommandeProvider;
import 'commun_pro.dart';

/// Vrai quand le livreur a épuisé ses essais : il ne peut plus confirmer la remise.
bool codeBloque(Course k) => k.statut == StatutCourse.recuperee && k.essaisCodeRestants == 0;

/// Alerte « code bloqué » d'une livraison, avec le bouton qui rend 5 essais au livreur
/// (restaurant et admin). N'affiche rien si le code n'est pas bloqué.
class DeblocageCode extends ConsumerWidget {
  const DeblocageCode({super.key, required this.commandeId});
  final String commandeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final k = ref.watch(courseCommandeProvider(commandeId)).value;
    if (k == null || !codeBloque(k)) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: Espace.e12),
      padding: const EdgeInsets.all(Espace.e12),
      decoration: BoxDecoration(color: Couleurs.pimentClair, borderRadius: BorderRadius.circular(Rayons.champ)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.codeBloqueTitre, style: texte(15, graisse: 700, couleur: Couleurs.pimentTexte)),
          const SizedBox(height: Espace.e4),
          Text(l.codeBloqueAide, style: texte(13)),
          if (k.livreurTelephone != null)
            SelectableText('${k.livreurNom ?? ''} · ${k.livreurTelephone}', style: texte(14, graisse: 600)),
          const SizedBox(height: Espace.e12),
          ElevatedButton.icon(
            onPressed: () => executer(context, () async {
              await ref.read(apiProvider).reinitialiserCodeRemise(k.id);
              ref.invalidate(courseCommandeProvider(commandeId));
            }, succes: l.codeDebloque),
            icon: const Icon(Icons.lock_open_rounded, size: 18),
            label: Text(l.codeDebloquer),
          ),
        ],
      ),
    );
  }
}
