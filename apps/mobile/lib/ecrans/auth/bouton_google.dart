import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../etat/google.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';

/// « Continuer avec Google ». [onJeton] reçoit le jeton d'identité à envoyer au serveur.
/// Sur le web, Google impose son propre bouton ; ailleurs, ce bouton ouvre la fenêtre Google.
class BoutonGoogle extends ConsumerStatefulWidget {
  const BoutonGoogle({super.key, required this.onJeton, this.actif = true, this.onErreur});
  final Future<void> Function(String jeton) onJeton;
  final bool actif;
  final void Function(Object erreur)? onErreur;

  @override
  ConsumerState<BoutonGoogle> createState() => _EtatBoutonGoogle();
}

class _EtatBoutonGoogle extends ConsumerState<BoutonGoogle> {
  StreamSubscription<String>? _abonnement;

  @override
  void initState() {
    super.initState();
    final g = ref.read(serviceGoogleProvider);
    if (g.configure && g.boutonSdkRequis) _abonnement = g.jetons.listen(widget.onJeton);
  }

  @override
  void dispose() {
    _abonnement?.cancel();
    super.dispose();
  }

  Future<void> _toucher() async {
    final l = AppLocalizations.of(context);
    final g = ref.read(serviceGoogleProvider);
    if (!g.configure) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.googleNonConfigure)));
      return;
    }
    try {
      final jeton = await g.connecter();
      if (jeton != null) await widget.onJeton(jeton);
    } catch (e) {
      widget.onErreur?.call(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final g = ref.watch(serviceGoogleProvider);
    if (g.configure && g.boutonSdkRequis) return Center(child: g.boutonSdk());
    return OutlinedButton(
      onPressed: widget.actif ? _toucher : null,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: Couleurs.ligne),
        backgroundColor: Couleurs.blanc,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _LogoG(),
          const SizedBox(width: Espace.e12),
          Flexible(child: Text(l.actionContinuerGoogle, style: texte(15, graisse: 600))),
        ],
      ),
    );
  }
}

/// « G » aux couleurs de Google, dessiné sans image.
class _LogoG extends StatelessWidget {
  const _LogoG();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Couleurs.blanc),
      child: ShaderMask(
        shaderCallback: (r) => const SweepGradient(
          colors: [Color(0xFF4285F4), Color(0xFF34A853), Color(0xFFFBBC05), Color(0xFFEA4335), Color(0xFF4285F4)],
        ).createShader(r),
        child: Text('G', style: texte(18, graisse: 800, couleur: Couleurs.blanc)),
      ),
    ),
  );
}
