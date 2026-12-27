import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.g.dart';

/// Durées et courbes communes : un seul rythme dans toute l'app.
abstract final class Mouvement {
  /// Réponse à un survol ou à un appui.
  static const court = Duration(milliseconds: 140);

  /// Changement d'état ou de page.
  static const moyen = Duration(milliseconds: 220);

  /// Entrée d'un élément important (barre panier, motif de l'en-tête).
  static const long = Duration(milliseconds: 900);

  static const courbe = Curves.easeOutCubic;
}

/// Vrai si la personne a demandé moins d'animations (`prefers-reduced-motion` sur le web).
bool sansMouvement(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// [d], ou zéro si la personne a demandé moins d'animations.
Duration duree(BuildContext context, Duration d) => sansMouvement(context) ? Duration.zero : d;

/// À la souris, les listes horizontales se font aussi glisser (par défaut, le web ne le permet qu'au doigt).
class DefilementSite extends MaterialScrollBehavior {
  const DefilementSite();

  @override
  Set<PointerDeviceKind> get dragDevices => {...super.dragDevices, PointerDeviceKind.mouse};
}

/// Changement de page sur le site : la nouvelle page apparaît en fondu, à peine agrandie.
/// Les applis Android et iOS gardent la transition de leur système.
class TransitionSite extends PageTransitionsBuilder {
  const TransitionSite();

  @override
  Duration get transitionDuration => Mouvement.moyen;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (sansMouvement(context)) return child;
    final a = CurvedAnimation(parent: animation, curve: Mouvement.courbe, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: 0.985, end: 1.0).animate(a), child: child),
    );
  }
}

/// Transitions de page du thème : [TransitionSite] sur le web, celles du système ailleurs.
const transitionsPages = kIsWeb
    ? PageTransitionsTheme(
        builders: {
          TargetPlatform.android: TransitionSite(),
          TargetPlatform.iOS: TransitionSite(),
          TargetPlatform.linux: TransitionSite(),
          TargetPlatform.macOS: TransitionSite(),
          TargetPlatform.windows: TransitionSite(),
          TargetPlatform.fuchsia: TransitionSite(),
        },
      )
    : PageTransitionsTheme();

/// Court fondu quand [cle] change (onglet choisi), sans reconstruire l'enfant.
class FonduChangement extends StatefulWidget {
  const FonduChangement({super.key, required this.cle, required this.child});
  final Object cle;
  final Widget child;

  @override
  State<FonduChangement> createState() => _EtatFondu();
}

class _EtatFondu extends State<FonduChangement> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Mouvement.moyen, value: 1);
  late final _opacite = CurvedAnimation(parent: _c, curve: Mouvement.courbe);

  @override
  void didUpdateWidget(FonduChangement old) {
    super.didUpdateWidget(old);
    if (old.cle != widget.cle && !sansMouvement(context)) _c.forward(from: 0.2);
  }

  @override
  void dispose() {
    _opacite.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _opacite, child: widget.child);
}

/// Petit rebond quand [valeur] change : le compteur du panier attire l'œil au moment de l'ajout.
class Rebond extends StatefulWidget {
  const Rebond({super.key, required this.valeur, required this.child});
  final Object valeur;
  final Widget child;

  @override
  State<Rebond> createState() => _EtatRebond();
}

class _EtatRebond extends State<Rebond> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);
  late final _echelle = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.22), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.22, end: 1.0), weight: 65),
  ]).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut));

  @override
  void didUpdateWidget(Rebond old) {
    super.didUpdateWidget(old);
    if (old.valeur != widget.valeur && !sansMouvement(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: _echelle, child: widget.child);
}

/// Zone cliquable qui dit à [construire] si elle est survolée (ou choisie au clavier).
/// L'anneau indigo n'apparaît qu'au clavier ; à l'appui, la carte se tasse légèrement.
class CarteTactile extends StatefulWidget {
  const CarteTactile({super.key, required this.onTap, required this.construire, this.rayon = Rayons.carte});
  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool actif) construire;
  final double rayon;

  @override
  State<CarteTactile> createState() => _EtatCarteTactile();
}

class _EtatCarteTactile extends State<CarteTactile> {
  bool _survol = false;
  bool _focus = false;
  bool _appui = false;

  @override
  Widget build(BuildContext context) {
    final forme = BorderRadius.circular(widget.rayon);
    return AnimatedScale(
      scale: _appui && !sansMouvement(context) ? 0.98 : 1,
      duration: Mouvement.court,
      curve: Mouvement.courbe,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: forme,
          border: _focus && !_survol
              ? Border.all(color: Couleurs.indigo, width: 2, strokeAlign: BorderSide.strokeAlignOutside)
              : null,
        ),
        child: InkWell(
          borderRadius: forme,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: widget.onTap,
          onHover: (v) => setState(() => _survol = v),
          onFocusChange: (v) => setState(() => _focus = v),
          onHighlightChanged: (v) => setState(() => _appui = v),
          child: widget.construire(context, _survol || _focus),
        ),
      ),
    );
  }
}

/// Agrandit doucement [child] dans son cadre arrondi quand [actif] (photo d'une carte survolée).
class ZoomDoux extends StatelessWidget {
  const ZoomDoux({super.key, required this.actif, required this.rayon, required this.child});
  final bool actif;
  final double rayon;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(rayon),
    child: AnimatedScale(
      scale: actif && !sansMouvement(context) ? 1.05 : 1,
      duration: const Duration(milliseconds: 320),
      curve: Mouvement.courbe,
      child: child,
    ),
  );
}
