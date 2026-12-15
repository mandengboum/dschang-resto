import 'package:material_ui/material_ui.dart';

import '../theme/tokens.g.dart';
import 'composants.dart';

/// Couleur de « saveurs » dans le mot-symbole (design/logo/README.md).
const couleurSaveurs = Color(0xFFE09B00);

/// Monogramme « D » de Dschang Saveurs, dessiné d'après design/logo/logo-icone*.svg (viewBox 160).
///
/// - [LogoIcone.couleur] : fond safran, D indigo (icône d'appli, favicon).
/// - [LogoIcone.monochrome] : sans fond, D blanc, pour les fonds indigo.
class LogoIcone extends StatelessWidget {
  const LogoIcone.couleur({super.key, this.taille = 48, this.coinsArrondis = true}) : monochrome = false;
  const LogoIcone.blanc({super.key, this.taille = 48}) : monochrome = true, coinsArrondis = false;

  final double taille;
  final bool monochrome;

  /// Faux pour les icônes iOS et « maskable » : le système arrondit lui-même.
  final bool coinsArrondis;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Dschang Saveurs',
    image: true,
    child: CustomPaint(
      size: Size.square(taille),
      painter: PeintreLogo(monochrome: monochrome, coinsArrondis: coinsArrondis),
    ),
  );
}

class PeintreLogo extends CustomPainter {
  PeintreLogo({required this.monochrome, this.coinsArrondis = true, this.echelleMotif = 1});
  final bool monochrome;
  final bool coinsArrondis;

  /// < 1 pour garder le motif dans la zone sûre d'une icône « maskable ».
  final double echelleMotif;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 160;
    canvas.scale(s);
    final dessin = monochrome ? Couleurs.blanc : Couleurs.indigo;
    final fond = monochrome ? Couleurs.indigo : Couleurs.safran;
    if (!monochrome) {
      final r = Paint()..color = Couleurs.safran;
      coinsArrondis
          ? canvas.drawRRect(RRect.fromLTRBR(0, 0, 160, 160, const Radius.circular(44)), r)
          : canvas.drawRect(const Rect.fromLTWH(0, 0, 160, 160), r);
    }
    canvas.translate(80, 80);
    canvas.scale(echelleMotif);
    canvas.translate(-80, -80);
    // D : rectangle 40→70 prolongé d'un demi-disque de rayon 46 centré en (70, 80).
    canvas.drawPath(
      Path()
        ..moveTo(40, 34)
        ..lineTo(70, 34)
        ..arcToPoint(const Offset(70, 126), radius: const Radius.circular(46))
        ..lineTo(40, 126)
        ..close(),
      Paint()..color = dessin,
    );
    // Losange ndop découpé dans le D.
    canvas.drawPath(
      Path()
        ..moveTo(60, 58)
        ..lineTo(72, 80)
        ..lineTo(60, 102)
        ..lineTo(48, 80)
        ..close(),
      Paint()..color = fond,
    );
    // Fourchette.
    final trait = Paint()
      ..color = dessin
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(122, 44), const Offset(122, 116), trait);
    canvas.drawPath(
      Path()
        ..moveTo(131, 44)
        ..lineTo(131, 66)
        ..arcToPoint(const Offset(113, 66), radius: const Radius.circular(9))
        ..lineTo(113, 44),
      trait,
    );
  }

  @override
  bool shouldRepaint(PeintreLogo old) =>
      old.monochrome != monochrome || old.coinsArrondis != coinsArrondis || old.echelleMotif != echelleMotif;
}

/// Logo complet : icône + mot-symbole. Sur fond indigo : icône blanche et « dschang saveurs » en blanc sur une ligne ;
/// sur fond clair : icône couleur, « dschang » indigo et « saveurs » #E09B00 sur deux lignes.
class LogoComplet extends StatelessWidget {
  const LogoComplet({super.key, this.surIndigo = false, this.tailleIcone = 48});
  final bool surIndigo;
  final double tailleIcone;

  @override
  Widget build(BuildContext context) {
    TextStyle mot(Color c) =>
        titre(tailleIcone * 0.42, graisse: 800, couleur: c, espacement: tailleIcone * 0.42 * -0.03);
    final texte = surIndigo
        ? Text('dschang saveurs', style: mot(Couleurs.blanc))
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('dschang', style: mot(Couleurs.indigo).copyWith(height: 1)),
              Text('saveurs', style: mot(couleurSaveurs).copyWith(height: 1)),
            ],
          );
    return Semantics(
      label: 'Dschang Saveurs',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          surIndigo ? LogoIcone.blanc(taille: tailleIcone) : LogoIcone.couleur(taille: tailleIcone),
          SizedBox(width: tailleIcone / 4),
          Flexible(
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: texte),
          ),
        ],
      ),
    );
  }
}
