import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.g.dart';
import 'adaptatif.dart';
import 'mouvement.dart';
import 'photos.dart';

/// Couleur de l'étoile des notes (maquette : #E09B00).
const couleurEtoile = Color(0xFFE09B00);

/// Texte secondaire clair sur fond indigo (maquette : #C9CFF2).
const texteSurIndigo = Color(0xFFC9CFF2);

const ombreCarteFlottante = [BoxShadow(color: Color(0x2E14162B), offset: Offset(0, 6), blurRadius: 16)];
const ombreBarrePanier = [BoxShadow(color: Color(0x4014162B), offset: Offset(0, 8), blurRadius: 20)];

TextStyle titre(double taille, {int graisse = 700, Color couleur = Couleurs.encre, double? espacement}) => styleTexte(
  famille: Typo.familleTitres,
  taille: taille,
  graisse: graisse,
  couleur: couleur,
  hauteur: 1.15,
).copyWith(letterSpacing: espacement);

TextStyle texte(double taille, {int graisse = 400, Color couleur = Couleurs.encre}) =>
    styleTexte(famille: Typo.familleTexte, taille: taille, graisse: graisse, couleur: couleur, hauteur: 1.3);

/// « 2 500 FCFA » (FR) ou « 2,500 FCFA » (EN).
String formaterXaf(BuildContext context, int montant) {
  final l = AppLocalizations.of(context);
  // Espace insécable classique : l'espace fine (U+202F) d'intl manque dans certaines polices.
  final n = NumberFormat.decimalPattern(l.localeName).format(montant).replaceAll('\u202F', '\u00A0');
  return l.montantXaf(n);
}

/// Motif ndop (losanges et zigzags) en surimpression des en-têtes.
class MotifNdop extends StatelessWidget {
  const MotifNdop({super.key, this.opacite = 0.13, this.couleur = Couleurs.blanc, this.tisse = false});
  final double opacite;
  final Color couleur;

  /// Vrai : le motif se tisse de gauche à droite à l'arrivée sur la page.
  final bool tisse;

  Widget _dessin(double avance) => CustomPaint(
    painter: _PeintreNdop(couleur.withValues(alpha: opacite), avance),
    size: Size.infinite,
  );

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // Couche à part : le motif n'est pas redessiné quand le reste de la page bouge.
    child: RepaintBoundary(
      child: tisse && !sansMouvement(context)
          ? TweenAnimationBuilder(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: Mouvement.long,
              curve: Curves.easeOut,
              builder: (_, avance, _) => _dessin(avance),
            )
          : _dessin(1),
    ),
  );
}

class _PeintreNdop extends CustomPainter {
  _PeintreNdop(this.couleur, this.avance);
  final Color couleur;

  /// Part du motif déjà tissée, de 0 à 1.
  final double avance;

  @override
  void paint(Canvas canvas, Size size) {
    const s = 28.0;
    final p = Paint()
      ..color = couleur
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.clipRect(Offset.zero & size);
    for (var y = 0.0; y < size.height + s; y += s * 2) {
      for (var x = 0.0; x < size.width + s; x += s) {
        // Chaque losange grandit depuis son centre, les plus à gauche d'abord.
        final part = ((avance * 1.5 - x / (size.width + s)) / 0.5).clamp(0.0, 1.0);
        if (part == 0) continue;
        final r = s / 2 * part;
        final c = Offset(x + s / 2, y + s / 2);
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - r, c.dy)
            ..lineTo(c.dx, c.dy - r)
            ..lineTo(c.dx + r, c.dy)
            ..lineTo(c.dx, c.dy + r)
            ..close(),
          p,
        );
      }
      final z = Path()..moveTo(0, y + s * 1.5);
      var i = 0;
      for (var x = 0.0; x < (size.width + s) * avance; x += s / 2, i++) {
        z.lineTo(x + s / 2, y + s * 1.5 + (i.isOdd ? -7 : 7));
      }
      canvas.drawPath(z, p);
    }
  }

  @override
  bool shouldRepaint(_PeintreNdop old) => old.couleur != couleur || old.avance != avance;
}

/// Bouton rond à icône (44 px par défaut).
class BoutonIcone extends StatelessWidget {
  const BoutonIcone({
    super.key,
    required this.icone,
    required this.libelle,
    this.onPressed,
    this.fond = Couleurs.blanc,
    this.couleur = Couleurs.encre,
    this.taille = 44,
  });

  final IconData icone;
  final String libelle;
  final VoidCallback? onPressed;
  final Color fond;
  final Color couleur;
  final double taille;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: libelle,
    child: Material(
      color: fond,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: taille,
          child: Icon(icone, size: 20, color: couleur),
        ),
      ),
    ),
  );
}

/// Pastille de filtre (pilule 8×14, 13 px SemiBold).
class Puce extends StatelessWidget {
  const Puce({super.key, required this.libelle, this.active = false, this.onTap});
  final String libelle;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    button: true,
    child: Material(
      color: active ? Couleurs.indigo : Couleurs.brume,
      shape: const StadiumBorder(),
      animationDuration: Mouvement.court,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Espace.e8, horizontal: Espace.e14),
          child: Text(libelle, style: texte(13, graisse: 600, couleur: active ? Couleurs.blanc : Couleurs.encre)),
        ),
      ),
    ),
  );
}

class Etiquette extends StatelessWidget {
  const Etiquette({super.key, required this.libelle, required this.fond, required this.couleur});
  final String libelle;
  final Color fond;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: Espace.e4, horizontal: Espace.e8),
    decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(Rayons.badge)),
    child: Text(libelle, style: texte(12, graisse: 700, couleur: couleur)),
  );
}

/// Étoile + note (« 4,7 ») + nombre d'avis facultatif.
class Note extends StatelessWidget {
  const Note({super.key, required this.valeur, this.avis});
  final double valeur;
  final String? avis;

  @override
  Widget build(BuildContext context) {
    final v = NumberFormat('0.0', AppLocalizations.of(context).localeName).format(valeur);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 16, color: couleurEtoile),
        const SizedBox(width: Espace.e4),
        Text(v, style: texte(13, graisse: 700)),
        if (avis != null) ...[
          const SizedBox(width: Espace.e4),
          Text('($avis)', style: texte(13, couleur: Couleurs.gris)),
        ],
      ],
    );
  }
}

/// Méta-informations séparées par des points (« Local · 25–35 min · 500 FCFA »).
class Meta extends StatelessWidget {
  const Meta(this.elements, {super.key, this.couleur = Couleurs.gris});
  final List<String> elements;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    children: [
      for (var i = 0; i < elements.length; i++) ...[
        if (i > 0)
          Container(
            width: 3,
            height: 3,
            decoration: BoxDecoration(color: Couleurs.gris.withValues(alpha: 0.6), shape: BoxShape.circle),
          ),
        Text(elements[i], style: texte(13, couleur: couleur)),
      ],
    ],
  );
}

/// Bouton « + » rond blanc (36 px).
class BoutonAjouter extends StatelessWidget {
  const BoutonAjouter({super.key, required this.onPressed, required this.libelle});
  final VoidCallback? onPressed;
  final String libelle;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: libelle,
    child: Material(
      color: Couleurs.blanc,
      shape: const CircleBorder(side: BorderSide(color: Couleurs.ligne)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 36,
          child: Icon(Icons.add_rounded, size: 20, color: onPressed == null ? Couleurs.gris : Couleurs.indigo),
        ),
      ),
    ),
  );
}

/// Pilule indigo « − n + ».
class Compteur extends StatelessWidget {
  const Compteur({super.key, required this.valeur, required this.onMoins, required this.onPlus});
  final int valeur;
  final VoidCallback onMoins;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget b(IconData i, VoidCallback? f, String lib) => Semantics(
      button: true,
      label: lib,
      child: InkResponse(
        onTap: f,
        radius: 20,
        child: SizedBox.square(dimension: 36, child: Icon(i, size: 18, color: Couleurs.blanc)),
      ),
    );
    return Container(
      height: 36,
      decoration: BoxDecoration(color: Couleurs.indigo, borderRadius: BorderRadius.circular(Rayons.pilule)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          b(Icons.remove_rounded, onMoins, l.actionRetirerUn),
          Rebond(
            valeur: valeur,
            child: Text('$valeur', style: texte(15, graisse: 700, couleur: Couleurs.blanc)),
          ),
          b(Icons.add_rounded, onPlus, l.actionAjouterUn),
        ],
      ),
    );
  }
}

/// Visuel d'un plat ou d'un restaurant. Sans photo, un aplat de la charte avec le motif ndop.
class Visuel extends StatelessWidget {
  const Visuel({
    super.key,
    this.url,
    required this.largeur,
    required this.hauteur,
    this.rayon = 0,
    this.graine = '',
    this.icone = Icons.restaurant_rounded,
  });
  final String? url;
  final double largeur;
  final double hauteur;
  final double rayon;

  /// Choisit la teinte de l'aplat, pour que deux plats voisins se distinguent.
  final String graine;

  /// Dessin affiché quand il n'y a pas de photo.
  final IconData icone;

  static const _teintes = [
    (Couleurs.safranClair, Couleurs.safran),
    (Couleurs.pimentClair, Couleurs.piment),
    (Couleurs.feuilleClair, Couleurs.feuille),
    (Couleurs.indigoClair, Couleurs.indigo),
  ];

  @override
  Widget build(BuildContext context) {
    final t = _teintes[graine.codeUnits.fold(0, (a, b) => a + b) % _teintes.length];
    final repli = Container(
      color: t.$1,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MotifNdop(couleur: t.$2, opacite: 0.22),
          Center(
            child: Icon(icone, color: t.$2, size: (hauteur * 0.32).clamp(16, 48)),
          ),
        ],
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(rayon),
      child: SizedBox(
        width: largeur,
        height: hauteur,
        child: url == null ? repli : imageDepuis(url!, repli: repli),
      ),
    );
  }
}

/// Encadré d'erreur avec un bouton « Réessayer ».
class BlocErreur extends StatelessWidget {
  const BlocErreur({super.key, required this.message, required this.onReessayer});
  final String message;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Espace.e24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, color: Couleurs.gris, size: 32),
          const SizedBox(height: Espace.e12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: texte(15, couleur: Couleurs.gris),
          ),
          const SizedBox(height: Espace.e16),
          OutlinedButton(onPressed: onReessayer, child: Text(AppLocalizations.of(context).actionReessayer)),
        ],
      ),
    ),
  );
}

/// En-tête des écrans secondaires : retour + titre (Outfit 22) + sous-titre.
class EnTeteSimple extends StatelessWidget {
  const EnTeteSimple({super.key, required this.intitule, this.sousTitre, this.onRetour});
  final String intitule;
  final String? sousTitre;
  final VoidCallback? onRetour;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e12),
      child: Row(
        children: [
          BoutonIcone(
            icone: Icons.arrow_back_ios_new_rounded,
            libelle: AppLocalizations.of(context).actionRetour,
            fond: Couleurs.brume,
            onPressed: onRetour ?? () => retourOuAccueil(context),
          ),
          const SizedBox(width: Espace.e12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(intitule, style: titreStyle),
                if (sousTitre != null) Text(sousTitre!, style: texte(13, couleur: Couleurs.gris)),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  static final titreStyle = titre(22, espacement: -0.5);
}
