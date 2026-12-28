import 'package:material_ui/material_ui.dart';

import '../ui/mouvement.dart';
import 'tokens.g.dart';

/// Style de texte d'une famille de la charte. Les polices sont variables :
/// on fixe à la fois [FontWeight] et l'axe `wght` pour un rendu identique partout.
TextStyle styleTexte({
  required String famille,
  required double taille,
  required int graisse,
  Color couleur = Couleurs.encre,
  double? hauteur,
}) {
  return TextStyle(
    fontFamily: famille,
    fontSize: taille,
    fontWeight: FontWeight.values[(graisse ~/ 100) - 1],
    fontVariations: [FontVariation.weight(graisse.toDouble())],
    color: couleur,
    height: hauteur,
  );
}

TextStyle _titre(double t, int g) => styleTexte(famille: Typo.familleTitres, taille: t, graisse: g, hauteur: 1.2);
TextStyle _texte(double t, int g, [Color c = Couleurs.encre]) =>
    styleTexte(famille: Typo.familleTexte, taille: t, graisse: g, couleur: c, hauteur: 1.4);

/// Thème de l'application, construit uniquement à partir des tokens générés.
ThemeData construireTheme() {
  final schema = ColorScheme(
    brightness: Brightness.light,
    primary: Couleurs.indigo,
    onPrimary: Couleurs.blanc,
    primaryContainer: Couleurs.indigoClair,
    onPrimaryContainer: Couleurs.indigoNuit,
    secondary: Couleurs.safran,
    onSecondary: Couleurs.encre,
    secondaryContainer: Couleurs.safranClair,
    onSecondaryContainer: Couleurs.encre,
    tertiary: Couleurs.feuille,
    onTertiary: Couleurs.blanc,
    error: Couleurs.piment,
    onError: Couleurs.blanc,
    errorContainer: Couleurs.pimentClair,
    onErrorContainer: Couleurs.pimentTexte,
    surface: Couleurs.blanc,
    onSurface: Couleurs.encre,
    onSurfaceVariant: Couleurs.gris,
    surfaceContainerLowest: Couleurs.blanc,
    surfaceContainerLow: Couleurs.brume,
    surfaceContainer: Couleurs.brume,
    outline: Couleurs.ligne,
    outlineVariant: Couleurs.ligne,
  );

  final textes = TextTheme(
    displaySmall: _titre(Typo.display, 800),
    headlineSmall: _titre(Typo.titreEcran, 700),
    titleLarge: _titre(Typo.section, 700),
    titleMedium: _titre(Typo.sousTitre, 600),
    bodyLarge: _texte(Typo.corps, 400),
    bodyMedium: _texte(Typo.corps, 400),
    bodySmall: _texte(Typo.secondaire, 400, Couleurs.gris),
    labelLarge: _texte(Typo.corps, 600),
    labelMedium: _texte(Typo.secondaire, 600),
    labelSmall: _texte(Typo.legende, 500, Couleurs.gris),
  );

  final formeBouton = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Rayons.bouton));
  const tailleBouton = Size(Tailles.zoneTactileMin, Tailles.bouton);

  return ThemeData(
    useMaterial3: true,
    pageTransitionsTheme: transitionsPages,
    colorScheme: schema,
    scaffoldBackgroundColor: Couleurs.brume,
    fontFamily: Typo.familleTexte,
    textTheme: textes,
    appBarTheme: AppBarTheme(
      backgroundColor: Couleurs.indigo,
      foregroundColor: Couleurs.blanc,
      elevation: 0,
      titleTextStyle: _titre(Typo.section, 700).copyWith(color: Couleurs.blanc),
    ),
    // Action principale : safran, texte encre.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Couleurs.safran,
        foregroundColor: Couleurs.encre,
        minimumSize: tailleBouton,
        shape: formeBouton,
        textStyle: _texte(Typo.sousTitre, 700),
      ),
    ),
    // Action secondaire : indigo, texte blanc.
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Couleurs.indigo,
        foregroundColor: Couleurs.blanc,
        minimumSize: tailleBouton,
        shape: formeBouton,
        elevation: 0,
        textStyle: _texte(Typo.corps, 600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Couleurs.indigo,
        minimumSize: tailleBouton,
        shape: formeBouton,
        side: const BorderSide(color: Couleurs.ligne),
        textStyle: _texte(Typo.corps, 600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Couleurs.blanc,
      contentPadding: const EdgeInsets.symmetric(horizontal: Espace.e16, vertical: Espace.e14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayons.champ),
        borderSide: const BorderSide(color: Couleurs.ligne),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayons.champ),
        borderSide: const BorderSide(color: Couleurs.ligne),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Rayons.champ),
        borderSide: const BorderSide(color: Couleurs.indigo, width: 2),
      ),
      labelStyle: _texte(Typo.corps, 500, Couleurs.gris),
    ),
    cardTheme: CardThemeData(
      color: Couleurs.blanc,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Rayons.carte),
        side: const BorderSide(color: Couleurs.ligne),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Couleurs.blanc,
      selectedColor: Couleurs.indigo,
      side: const BorderSide(color: Couleurs.ligne),
      shape: const StadiumBorder(),
      labelStyle: _texte(Typo.secondaire, 600),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: Tailles.barreOnglets,
      backgroundColor: Couleurs.blanc,
      indicatorColor: Couleurs.indigoClair,
      labelTextStyle: WidgetStatePropertyAll(_texte(Typo.onglet, 600)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Couleurs.blanc,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Rayons.feuille))),
    ),
    dividerTheme: const DividerThemeData(color: Couleurs.ligne, thickness: 1, space: 1),
  );
}
