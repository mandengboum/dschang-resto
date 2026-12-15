import 'package:material_ui/material_ui.dart';

import '../theme/tokens.g.dart';

class EcranChargement extends StatelessWidget {
  const EcranChargement({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: Couleurs.indigo,
    body: Center(child: CircularProgressIndicator(color: Couleurs.safran)),
  );
}
