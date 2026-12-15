import 'package:material_ui/material_ui.dart';

import '../theme/tokens.g.dart';
import '../ui/composants.dart';
import '../ui/logo.dart';

/// Écran de démarrage : logo blanc sur indigo, pendant la lecture de la session.
class EcranChargement extends StatelessWidget {
  const EcranChargement({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: Couleurs.indigo,
    body: Stack(
      children: [
        Positioned.fill(child: MotifNdop(opacite: 0.08)),
        Center(child: LogoComplet(surIndigo: true, tailleIcone: 72)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 64,
          child: Center(
            child: SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Couleurs.safran),
            ),
          ),
        ),
      ],
    ),
  );
}
