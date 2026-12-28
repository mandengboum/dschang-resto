import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../pro/commun_pro.dart';
import 'etat_restaurateur.dart';

/// Du lundi au dimanche, [recul] semaines avant celle de [aujourdhui].
({DateTime du, DateTime au}) semaine(int recul, [DateTime? aujourdhui]) {
  final j = aujourdhui ?? DateTime.now();
  final lundi = DateTime(j.year, j.month, j.day - (j.weekday - 1) - 7 * recul);
  return (du: lundi, au: DateTime(lundi.year, lundi.month, lundi.day + 6));
}

/// Sommes dues aux livreurs, par nombre de semaines en arrière (0 : semaine en cours).
final paieLivreursProvider = FutureProvider.autoDispose.family<GainsLivreurs, int>((ref, recul) async {
  final r = await ref.watch(monRestaurantProvider.future);
  final s = semaine(recul);
  final f = DateFormat('yyyy-MM-dd');
  return ref.watch(apiProvider).lireGainsLivreursRestaurant(r.id, du: f.format(s.du), au: f.format(s.au));
});

/// 12 bis · Ce que le restaurant doit à chacun de ses livreurs, semaine par semaine.
class EcranPaieLivreurs extends ConsumerStatefulWidget {
  const EcranPaieLivreurs({super.key});

  @override
  ConsumerState<EcranPaieLivreurs> createState() => _EtatPaieLivreurs();
}

class _EtatPaieLivreurs extends ConsumerState<EcranPaieLivreurs> {
  int _recul = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = semaine(_recul);
    final f = DateFormat.MMMd(l.localeName);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnTeteSimple(intitule: l.paieTitre),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Espace.e8),
            child: Row(
              children: [
                IconButton(
                  tooltip: l.paieSemainePrecedente,
                  onPressed: () => setState(() => _recul++),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(l.proDuAu(f.format(s.du), f.format(s.au)), style: texte(15, graisse: 700)),
                      if (_recul == 0) Text(l.paieSemaineEnCours, style: texte(12, couleur: Couleurs.gris)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l.paieSemaineSuivante,
                  onPressed: _recul == 0 ? null : () => setState(() => _recul--),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: asynchrone(
              context,
              ref.watch(paieLivreursProvider(_recul)),
              () => ref.invalidate(paieLivreursProvider(_recul)),
              (g) => ListView(
                padding: const EdgeInsets.all(Espace.e16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(Espace.e16),
                    decoration: BoxDecoration(
                      color: Couleurs.indigo,
                      borderRadius: BorderRadius.circular(Rayons.carte),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.paieAVerser, style: texte(13, graisse: 500, couleur: texteSurIndigo)),
                        const SizedBox(height: Espace.e4),
                        Text(formaterXaf(context, g.total), style: titre(30, graisse: 800, couleur: Couleurs.blanc)),
                        const SizedBox(height: Espace.e4),
                        Text(l.paieAide, style: texte(13, couleur: texteSurIndigo)),
                      ],
                    ),
                  ),
                  const SizedBox(height: Espace.e16),
                  if (g.parLivreur.isEmpty)
                    VidePro(icone: Icons.payments_outlined, titreVide: l.paieVide, aide: l.paieVideAide),
                  for (final x in g.parLivreur) _LignePaie(gains: x),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LignePaie extends StatelessWidget {
  const _LignePaie({required this.gains});
  final GainsLivreur gains;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final g = gains;
    return CartePro(
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(nom: g.livreurNom ?? '?'),
              const SizedBox(width: Espace.e12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.livreurNom ?? '', style: texte(15, graisse: 700)),
                    if (g.livreurTelephone != null)
                      SelectableText(g.livreurTelephone!, style: texte(13, couleur: Couleurs.gris)),
                  ],
                ),
              ),
              Text(formaterXaf(context, g.gains), style: titre(Typo.section)),
            ],
          ),
          const SizedBox(height: Espace.e8),
          Text(
            [
              l.livreurNombreCourses(g.courses),
              if (g.nonRemises > 0) l.paieDontNonRemises('${g.nonRemises}'),
            ].join(', '),
            style: texte(13, couleur: Couleurs.gris),
          ),
          if (g.especesEncaissees > 0)
            Text(l.paieEspeces(formaterXaf(context, g.especesEncaissees)), style: texte(13, couleur: Couleurs.gris)),
        ],
      ),
    );
  }
}
