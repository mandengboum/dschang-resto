import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'adaptatif.dart';
import 'mouvement.dart';

/// Attente d'une page : cinq losanges ndop qui se remplissent l'un après l'autre
/// (même dessin que le chargement du site, dans web/index.html).
class LosangesAttente extends StatefulWidget {
  const LosangesAttente({super.key, this.couleur = Couleurs.safran});
  final Color couleur;

  @override
  State<LosangesAttente> createState() => _EtatLosanges();
}

class _EtatLosanges extends State<LosangesAttente> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sansMouvement(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).chargementEnCours,
    child: CustomPaint(size: const Size(96, 14), painter: _PeintreLosanges(_c, widget.couleur)),
  );
}

class _PeintreLosanges extends CustomPainter {
  _PeintreLosanges(this.avance, this.couleur) : super(repaint: avance);
  final Animation<double> avance;
  final Color couleur;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    final pas = (size.width - size.height) / 4;
    for (var i = 0; i < 5; i++) {
      // Chaque losange s'allume 0,12 cycle après le précédent, puis s'éteint.
      final t = (avance.value - i * 0.12) % 1.0;
      final f = t < 0.5 ? Curves.easeInOut.transform(1 - (t * 4 - 1).abs().clamp(0.0, 1.0)) : 0.0;
      final c = Offset(r + i * pas, r);
      final losange = Path()
        ..moveTo(c.dx - r, c.dy)
        ..lineTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx, c.dy + r)
        ..close();
      canvas.drawPath(losange, Paint()..color = couleur.withValues(alpha: 0.25 + 0.75 * f));
    }
  }

  @override
  bool shouldRepaint(_PeintreLosanges old) => old.couleur != couleur;
}

/// Donne le même reflet à tous les [Bloc] qu'il contient. Le squelette n'apparaît qu'après un court
/// délai : une réponse rapide n'affiche donc aucun clignotement.
class Squelette extends StatefulWidget {
  const Squelette({super.key, required this.child});
  final Widget child;

  @override
  State<Squelette> createState() => _EtatSquelette();
}

class _EtatSquelette extends State<Squelette> with TickerProviderStateMixin {
  late final _reflet = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _entree = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))..forward();
  late final _opacite = CurvedAnimation(parent: _entree, curve: const Interval(0.45, 1));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sansMouvement(context) ? _reflet.stop() : _reflet.repeat();
  }

  @override
  void dispose() {
    _opacite.dispose();
    _entree.dispose();
    _reflet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).chargementEnCours,
    container: true,
    child: ExcludeSemantics(
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _opacite,
          child: AnimatedBuilder(
            animation: _reflet,
            child: widget.child,
            builder: (_, enfant) => ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) {
                final x = -1.5 + 4 * _reflet.value;
                return LinearGradient(
                  begin: Alignment(x - 0.7, -0.2),
                  end: Alignment(x + 0.7, 0.2),
                  colors: const [Couleurs.ligne, Couleurs.brume, Couleurs.ligne],
                ).createShader(r);
              },
              child: enfant,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Aplat gris d'un [Squelette] ; sans [largeur], il prend toute la place.
class Bloc extends StatelessWidget {
  const Bloc({super.key, this.largeur, required this.hauteur, this.rayon = Rayons.badge});
  final double? largeur;
  final double hauteur;
  final double rayon;

  @override
  Widget build(BuildContext context) => Container(
    width: largeur ?? double.infinity,
    height: hauteur,
    decoration: BoxDecoration(color: Couleurs.ligne, borderRadius: BorderRadius.circular(rayon)),
  );
}

/// Contenu d'un squelette, à placer dans un [Squelette] : il est coupé s'il dépasse l'écran.
Widget _colonne(EdgeInsets marge, List<Widget> enfants) => Squelette(
  child: SingleChildScrollView(
    physics: const NeverScrollableScrollPhysics(),
    padding: marge,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: enfants),
  ),
);

/// Carte de restaurant en attente, aux dimensions de la vraie carte.
class BlocCarteRestaurant extends StatelessWidget {
  const BlocCarteRestaurant({super.key, required this.largeur, this.hauteurPhoto = 140});
  final double largeur;
  final double hauteurPhoto;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: largeur,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Bloc(hauteur: hauteurPhoto, rayon: Rayons.carte),
        const SizedBox(height: Espace.e12),
        Bloc(largeur: largeur * 0.6, hauteur: 16),
        const SizedBox(height: Espace.e8),
        Bloc(largeur: largeur * 0.8, hauteur: 12),
      ],
    ),
  );
}

/// Grille de restaurants en attente (recherche).
class SqueletteGrille extends StatelessWidget {
  const SqueletteGrille({super.key});

  @override
  Widget build(BuildContext context) =>
      _colonne(const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e16), [
        GrilleAdaptative(
          nombre: estLarge(context) ? 6 : 3,
          construire: (_, largeur) => BlocCarteRestaurant(largeur: largeur),
        ),
      ]);
}

/// Liste de cartes en attente (commandes, réservations, écrans des professionnels).
class SqueletteListe extends StatelessWidget {
  const SqueletteListe({super.key, this.nombre = 4, this.hauteur = 104});
  final int nombre;
  final double hauteur;

  @override
  Widget build(BuildContext context) => _colonne(const EdgeInsets.all(Espace.e16), [
    const Bloc(largeur: 140, hauteur: 18),
    const SizedBox(height: Espace.e12),
    for (var i = 0; i < nombre; i++) ...[
      Bloc(hauteur: hauteur, rayon: Rayons.carte),
      const SizedBox(height: Espace.e12),
    ],
  ]);
}

/// Lignes « visuel + texte » en attente (plats).
class SqueletteLignes extends StatelessWidget {
  const SqueletteLignes({super.key, this.nombre = 5});
  final int nombre;

  @override
  Widget build(BuildContext context) => _colonne(const EdgeInsets.all(Espace.e16), [
    for (var i = 0; i < nombre; i++)
      const Padding(
        padding: EdgeInsets.only(bottom: Espace.e24),
        child: Row(
          children: [
            Bloc(largeur: 92, hauteur: 92, rayon: Rayons.bouton),
            SizedBox(width: Espace.e12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bloc(largeur: 180, hauteur: 16),
                  SizedBox(height: Espace.e8),
                  Bloc(hauteur: 12),
                  SizedBox(height: Espace.e8),
                  Bloc(largeur: 80, hauteur: 14),
                ],
              ),
            ),
          ],
        ),
      ),
  ]);
}

/// Fiche d'un restaurant en attente : photo, nom, infos, puis la carte (et le panier à droite sur grand écran).
class SqueletteFiche extends StatelessWidget {
  const SqueletteFiche({super.key});

  @override
  Widget build(BuildContext context) {
    final large = estLarge(context);
    final fiche = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Bloc(hauteur: large ? 300 : 244, rayon: large ? Rayons.feuille : 0),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: large ? 0 : Espace.e16, vertical: Espace.e24),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Bloc(largeur: 220, hauteur: 26),
              SizedBox(height: Espace.e12),
              Bloc(largeur: 160, hauteur: 14),
              SizedBox(height: Espace.e20),
              Bloc(hauteur: 60, rayon: Rayons.bouton),
              SizedBox(height: Espace.e24),
              Bloc(hauteur: 84, rayon: Rayons.champ),
              SizedBox(height: Espace.e14),
              Bloc(hauteur: 84, rayon: Rayons.champ),
            ],
          ),
        ),
      ],
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: largeurContenuMax),
        child: _colonne(large ? const EdgeInsets.all(Espace.e24) : EdgeInsets.zero, [
          if (large)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: fiche),
                const SizedBox(width: Espace.e32),
                const Bloc(largeur: 340, hauteur: 180, rayon: Rayons.feuille),
              ],
            )
          else
            fiche,
        ]),
      ),
    );
  }
}
