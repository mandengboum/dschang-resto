import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'composants.dart';

/// Note déjà donnée, en étoiles.
class Etoiles extends StatelessWidget {
  const Etoiles({super.key, required this.note, this.taille = 18});
  final int note;
  final double taille;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).avisEtoiles(note),
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            Icon(i <= note ? Icons.star_rounded : Icons.star_outline_rounded, size: taille, color: couleurEtoile),
        ],
      ),
    ),
  );
}

/// Cinq étoiles à toucher.
class ChoixEtoiles extends StatelessWidget {
  const ChoixEtoiles({super.key, required this.note, required this.onChoisir, this.taille = 40});

  /// 0 : rien de choisi.
  final int note;
  final ValueChanged<int> onChoisir;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            tooltip: '${l.avisEtoiles(i)}, ${motEtoiles(l, i)}',
            isSelected: i == note,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: EdgeInsets.zero,
            onPressed: () => onChoisir(i),
            icon: Icon(
              i <= note ? Icons.star_rounded : Icons.star_outline_rounded,
              size: taille,
              color: i <= note ? couleurEtoile : Couleurs.gris,
            ),
          ),
      ],
    );
  }
}

String motEtoiles(AppLocalizations l, int note) => switch (note) {
  1 => l.avisEtoile1,
  2 => l.avisEtoile2,
  3 => l.avisEtoile3,
  4 => l.avisEtoile4,
  5 => l.avisEtoile5,
  _ => '',
};
