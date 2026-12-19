// FICHIER GÉNÉRÉ par tool/generer_tokens.dart depuis design/tokens-charte.json.
// Ne pas modifier à la main : relancer `dart run tool/generer_tokens.dart`.
// ignore_for_file: constant_identifier_names

import 'dart:ui' show Color;

/// Couleurs de la charte.
abstract final class Couleurs {
  static const indigo = Color(0xFF22307A);
  static const indigoNuit = Color(0xFF161F55);
  static const indigoClair = Color(0xFFE9ECFA);
  static const safran = Color(0xFFFFB627);
  static const safranClair = Color(0xFFFFF4DC);
  static const piment = Color(0xFFE4572E);
  static const pimentClair = Color(0xFFFDECE6);
  static const pimentTexte = Color(0xFFA3300F);
  static const feuille = Color(0xFF1F9D5C);
  static const feuilleClair = Color(0xFFE3F5EC);
  static const feuilleTexte = Color(0xFF156B3F);
  static const encre = Color(0xFF14162B);
  static const gris = Color(0xFF5B5F77);
  static const ligne = Color(0xFFE6E8F0);
  static const brume = Color(0xFFF4F5F9);
  static const blanc = Color(0xFFFFFFFF);
  static const mtn = Color(0xFFFFCC00);
  static const orange = Color(0xFFFF7900);
}

/// Couleurs (fond, texte) des pastilles de statut de commande.
abstract final class CouleursStatut {
  static const recueFond = Couleurs.pimentClair;
  static const recueTexte = Couleurs.pimentTexte;
  static const preparationFond = Couleurs.safranClair;
  static const preparationTexte = Color(0xFF7A5200);
  static const enRouteFond = Couleurs.indigoClair;
  static const enRouteTexte = Couleurs.indigo;
  static const livreeFond = Couleurs.feuilleClair;
  static const livreeTexte = Couleurs.feuilleTexte;
}

/// Typographie : familles et échelle (tailles en points logiques).
abstract final class Typo {
  static const familleTitres = 'Outfit';
  static const familleTexte = 'DM Sans';
  static const double display = 28.0;
  static const double titreEcran = 24.0;
  static const double section = 18.0;
  static const double sousTitre = 16.0;
  static const double corps = 15.0;
  static const double secondaire = 13.0;
  static const double legende = 12.0;
  static const double onglet = 11.0;
}

/// Espacements autorisés.
abstract final class Espace {
  static const double e4 = 4.0;
  static const double e8 = 8.0;
  static const double e12 = 12.0;
  static const double e14 = 14.0;
  static const double e16 = 16.0;
  static const double e20 = 20.0;
  static const double e24 = 24.0;
  static const double e32 = 32.0;
}

/// Rayons des coins.
abstract final class Rayons {
  static const double badge = 8.0;
  static const double champ = 14.0;
  static const double bouton = 16.0;
  static const double carte = 18.0;
  static const double feuille = 28.0;
  static const double ecran = 32.0;
  static const double pilule = 999.0;
}

/// Tailles de référence.
abstract final class Tailles {
  static const double zoneTactileMin = 44.0;
  static const double bouton = 52.0;
  static const double boutonPrincipal = 56.0;
  static const double barreOnglets = 76.0;
}
