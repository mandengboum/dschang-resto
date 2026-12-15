import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api/modeles.dart';
import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/composants.dart';
import 'connexion.dart';

/// Espace d'un rôle dont les maquettes ne sont pas encore validées.
class EspaceAVenir extends ConsumerWidget {
  const EspaceAVenir({super.key, required this.role});
  final Role role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final nom = switch (role) {
      Role.client => l.roleClient,
      Role.restaurateur => l.roleRestaurateur,
      Role.livreur => l.roleLivreur,
      Role.admin => l.roleAdmin,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(l.espaceEnPreparation(nom)),
        actions: const [
          BasculeLangue(),
          SizedBox(width: Espace.e8),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Espace.e24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.espaceEnPreparationAide,
                textAlign: TextAlign.center,
                style: texte(15, couleur: Couleurs.gris),
              ),
              const SizedBox(height: Espace.e24),
              OutlinedButton(
                onPressed: () => ref.read(sessionProvider.notifier).deconnecter(),
                child: Text(l.actionSeDeconnecter),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
