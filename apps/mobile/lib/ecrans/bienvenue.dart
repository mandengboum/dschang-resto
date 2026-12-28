import 'dart:math' as math;

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/composants.dart';
import '../ui/mouvement.dart';
import 'connexion.dart' show BasculeLangue;

typedef _Page = ({String image, Color fond, String titre, String texte});

/// Présentation illustrée de la première ouverture, avant la connexion : on fait défiler au doigt
/// ou avec « Suivant », et « Passer » mène droit à la connexion. Vue une seule fois par appareil.
/// Illustrations : design/bienvenue/*.svg, exportées dans assets/bienvenue/.
class EcranBienvenue extends ConsumerStatefulWidget {
  const EcranBienvenue({super.key});

  @override
  ConsumerState<EcranBienvenue> createState() => _EtatBienvenue();
}

class _EtatBienvenue extends ConsumerState<EcranBienvenue> {
  static const _images = ['plats', 'livraison', 'table', 'paiement'];
  final _defilement = PageController();
  var _index = 0;

  static String _fichier(String nom) => 'assets/bienvenue/$nom.webp';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Images prêtes avant le premier glissement.
    for (final i in _images) {
      precacheImage(AssetImage(_fichier(i)), context);
    }
  }

  @override
  void dispose() {
    _defilement.dispose();
    super.dispose();
  }

  void _allerA(int i) => sansMouvement(context)
      ? _defilement.jumpToPage(i)
      : _defilement.animateToPage(i, duration: const Duration(milliseconds: 360), curve: Mouvement.courbe);

  void _terminer(String chemin) {
    ref.read(bienvenueVueProvider.notifier).terminer();
    context.go(chemin);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final pages = <_Page>[
      (image: _images[0], fond: Couleurs.safran, titre: l.bienvenuePlatsTitre, texte: l.bienvenuePlatsTexte),
      (image: _images[1], fond: Couleurs.indigo, titre: l.bienvenueLivraisonTitre, texte: l.bienvenueLivraisonTexte),
      (image: _images[2], fond: Couleurs.piment, titre: l.bienvenueTableTitre, texte: l.bienvenueTableTexte),
      (image: _images[3], fond: Couleurs.feuille, titre: l.bienvenuePaiementTitre, texte: l.bienvenuePaiementTexte),
    ];
    final derniere = _index == pages.length - 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _index == 0 ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: PopScope(
        // Retour Android : écran précédent, puis sortie de l'app depuis le premier.
        canPop: _index == 0,
        onPopInvokedWithResult: (sorti, _) {
          if (!sorti) _allerA(_index - 1);
        },
        child: Scaffold(
          backgroundColor: Couleurs.blanc,
          body: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _defilement,
                      itemCount: pages.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (_, i) => _VuePage(page: pages[i], index: i, defilement: _defilement),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(Espace.e24, Espace.e8, Espace.e24, Espace.e8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Avancement(index: _index, total: pages.length),
                            const SizedBox(height: Espace.e16),
                            FilledButton(
                              onPressed: () => derniere ? _terminer('/inscription') : _allerA(_index + 1),
                              child: Text(derniere ? l.actionCreerUnCompte : l.actionSuivant),
                            ),
                            const SizedBox(height: Espace.e4),
                            TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(Tailles.zoneTactileMin, 48),
                                foregroundColor: Couleurs.indigo,
                              ),
                              onPressed: () => _terminer('/connexion'),
                              child: Text(
                                derniere ? l.actionJaiUnCompte : l.actionPasser,
                                style: texte(Typo.corps, graisse: 700, couleur: Couleurs.indigo),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const Positioned(
                top: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(padding: EdgeInsets.all(Espace.e12), child: BasculeLangue(surFondClair: true)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un écran : illustration sur fond de couleur, puis le texte sur une feuille blanche.
/// Téléphone couché : les deux côte à côte.
class _VuePage extends StatelessWidget {
  const _VuePage({required this.page, required this.index, required this.defilement});
  final _Page page;
  final int index;
  final PageController defilement;

  @override
  Widget build(BuildContext context) {
    final illustration = ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const MotifNdop(opacite: 0.12),
          _Profondeur(
            index: index,
            defilement: defilement,
            // Toute la largeur, posée sur la feuille ; un écran bas ne rogne que le haut du dessin.
            child: Image.asset(
              _EtatBienvenue._fichier(page.image),
              fit: BoxFit.fitWidth,
              alignment: Alignment.bottomCenter,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (_, c) {
        final couche = c.maxWidth > c.maxHeight * 1.4;
        final hauteurMax = couche ? double.infinity : c.maxHeight * 0.6;
        final textes = Container(
          alignment: couche ? Alignment.center : null,
          constraints: BoxConstraints(minHeight: math.min(172, hauteurMax), maxHeight: hauteurMax),
          width: double.infinity,
          decoration: BoxDecoration(
            color: Couleurs.blanc,
            borderRadius: couche
                ? const BorderRadius.horizontal(left: Radius.circular(Rayons.feuille))
                : const BorderRadius.vertical(top: Radius.circular(Rayons.feuille)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Espace.e24, Espace.e24, Espace.e24, Espace.e8),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        page.titre,
                        textAlign: TextAlign.center,
                        style: titre(Typo.display, graisse: 800, espacement: -0.6),
                      ),
                    ),
                    const SizedBox(height: Espace.e8),
                    Text(
                      page.texte,
                      textAlign: TextAlign.center,
                      style: texte(Typo.sousTitre, couleur: Couleurs.gris).copyWith(height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        return ColoredBox(
          color: page.fond,
          child: couche
              ? Row(
                  children: [
                    Expanded(child: illustration),
                    Expanded(child: textes),
                  ],
                )
              : Column(
                  children: [
                    Expanded(child: illustration),
                    textes,
                  ],
                ),
        );
      },
    );
  }
}

/// Pendant le glissement, le dessin avance un peu moins vite que sa page.
class _Profondeur extends StatelessWidget {
  const _Profondeur({required this.index, required this.defilement, required this.child});
  final int index;
  final PageController defilement;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (sansMouvement(context)) return child;
    return AnimatedBuilder(
      animation: defilement,
      child: child,
      builder: (_, enfant) {
        final p = defilement.position.haveDimensions ? defilement.page! : defilement.initialPage.toDouble();
        final ecart = (p - index).clamp(-1.0, 1.0);
        return Transform.translate(
          offset: Offset(ecart * 60, 0),
          child: Transform.scale(scale: 1 + ecart.abs() * 0.12, alignment: Alignment.bottomCenter, child: enfant),
        );
      },
    );
  }
}

/// Losanges ndop : un par écran, celui en cours s'élargit.
class _Avancement extends StatelessWidget {
  const _Avancement({required this.index, required this.total});
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).bienvenueEtape(index + 1, total),
    liveRegion: true,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < total; i++)
          AnimatedContainer(
            duration: duree(context, Mouvement.moyen),
            curve: Mouvement.courbe,
            width: i == index ? 28 : 12,
            height: 12,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: ShapeDecoration(
              color: i == index ? Couleurs.indigo : Couleurs.indigo.withValues(alpha: 0.22),
              shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
            ),
          ),
      ],
    ),
  );
}
