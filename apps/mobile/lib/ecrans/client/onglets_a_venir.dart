import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../connexion.dart';

/// Onglets client sans maquette validée : un simple emplacement en attendant.
class _OngletAVenir extends StatelessWidget {
  const _OngletAVenir({required this.intitule, this.enPlus = const []});
  final String intitule;
  final List<Widget> enPlus;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Espace.e16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(intitule, style: titre(Typo.titreEcran)),
            const SizedBox(height: Espace.e12),
            Text(l.espaceEnPreparationAide, style: texte(15, couleur: Couleurs.gris)),
            ...enPlus,
          ],
        ),
      ),
    );
  }
}

class OngletCommandes extends StatelessWidget {
  const OngletCommandes({super.key});
  @override
  Widget build(BuildContext context) => _OngletAVenir(intitule: AppLocalizations.of(context).ongletCommandes);
}

class OngletReservations extends StatelessWidget {
  const OngletReservations({super.key});
  @override
  Widget build(BuildContext context) => _OngletAVenir(intitule: AppLocalizations.of(context).ongletReservations);
}

class OngletProfil extends ConsumerWidget {
  const OngletProfil({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final u = ref.watch(sessionProvider).utilisateur;
    return _OngletAVenir(
      intitule: u?.nom ?? l.ongletProfil,
      enPlus: [
        const SizedBox(height: Espace.e24),
        Row(
          children: [
            Expanded(child: Text(l.langue, style: texte(15, graisse: 600))),
            const BasculeLangue(surFondClair: true),
          ],
        ),
        const SizedBox(height: Espace.e24),
        OutlinedButton(
          onPressed: () => ref.read(sessionProvider.notifier).deconnecter(),
          child: Text(l.actionSeDeconnecter),
        ),
      ],
    );
  }
}
