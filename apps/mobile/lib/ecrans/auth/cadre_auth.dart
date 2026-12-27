import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/composants.dart';
import '../../ui/logo.dart';
import '../connexion.dart' show BasculeLangue;

/// Mise en page des écrans de connexion et d'inscription.
/// Téléphone : bandeau indigo en haut puis le formulaire. Grand écran : deux colonnes,
/// la présentation à gauche et le formulaire centré à droite.
class CadreAuth extends StatelessWidget {
  const CadreAuth({super.key, required this.formulaire});
  final Widget formulaire;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (!estLarge(context)) {
      return Scaffold(
        backgroundColor: Couleurs.blanc,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              height: 200,
              color: Couleurs.indigo,
              child: Stack(
                children: [
                  const Positioned.fill(child: MotifNdop(tisse: true)),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Align(alignment: Alignment.centerRight, child: BasculeLangue()),
                          const Spacer(),
                          const LogoComplet(surIndigo: true, tailleIcone: 52),
                          const SizedBox(height: Espace.e12),
                          Text(l.connexionSousTitre, style: texte(15, couleur: texteSurIndigo)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.all(Espace.e16), child: formulaire),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Row(
        children: [
          Expanded(
            flex: 5,
            child: Container(
              color: Couleurs.indigo,
              child: Stack(
                children: [
                  const Positioned.fill(child: MotifNdop(tisse: true)),
                  // Défile si la fenêtre est basse, au lieu de déborder.
                  LayoutBuilder(
                    builder: (context, c) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: c.maxHeight),
                        child: IntrinsicHeight(
                          child: Padding(
                            padding: const EdgeInsets.all(48),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const LogoComplet(surIndigo: true, tailleIcone: 56),
                                const Spacer(),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 460),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(l.authAccroche, style: titre(40, couleur: Couleurs.blanc, espacement: -1)),
                                      const SizedBox(height: Espace.e16),
                                      Text(l.connexionSousTitre, style: texte(17, couleur: texteSurIndigo)),
                                      const SizedBox(height: Espace.e32),
                                      _Atout(icone: Icons.delivery_dining_outlined, texte: l.authAtoutCommander),
                                      _Atout(icone: Icons.event_seat_outlined, texte: l.authAtoutReserver),
                                      _Atout(icone: Icons.phone_iphone_rounded, texte: l.authAtoutPayer),
                                    ],
                                  ),
                                ),
                                const Spacer(flex: 2),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(Espace.e24),
                  child: Align(alignment: Alignment.centerRight, child: BasculeLangue(surFondClair: true)),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(Espace.e24, 0, Espace.e24, Espace.e32),
                      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: formulaire),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Atout extends StatelessWidget {
  const _Atout({required this.icone, required this.texte});
  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Espace.e14),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Couleurs.blanc.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(Rayons.champ),
          ),
          child: Icon(icone, color: Couleurs.safran, size: 22),
        ),
        const SizedBox(width: Espace.e14),
        Expanded(child: Text(texte, style: _style)),
      ],
    ),
  );

  static final _style = texteStyle(15, graisse: 500, couleur: Couleurs.blanc);
}

/// Alias local : `texte` est déjà le nom du champ de [_Atout].
TextStyle texteStyle(double taille, {int graisse = 400, Color couleur = Couleurs.encre}) =>
    texte(taille, graisse: graisse, couleur: couleur);

/// Téléphone camerounais saisi librement (« 6 90 12 34 56 », « +237690123456 ») → « +237690123456 »,
/// ou `null` s'il ne fait pas 9 chiffres.
String? normaliserTelephone(String saisie) {
  var chiffres = saisie.replaceAll(RegExp(r'[^0-9]'), '');
  if (chiffres.length == 12 && chiffres.startsWith('237')) chiffres = chiffres.substring(3);
  return RegExp(r'^[0-9]{9}$').hasMatch(chiffres) ? '+237$chiffres' : null;
}

bool emailPlausible(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e.trim());

/// Message d'erreur en ligne sous un formulaire.
class MessageErreurFormulaire extends StatelessWidget {
  const MessageErreurFormulaire(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Espace.e12),
    decoration: BoxDecoration(color: Couleurs.pimentClair, borderRadius: BorderRadius.circular(Rayons.champ)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline_rounded, size: 20, color: Couleurs.pimentTexte),
        const SizedBox(width: Espace.e8),
        Expanded(
          child: Text(message, style: texte(14, graisse: 500, couleur: Couleurs.pimentTexte)),
        ),
      ],
    ),
  );
}

/// Trait « ou » entre deux façons de se connecter.
class SeparateurOu extends StatelessWidget {
  const SeparateurOu({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Espace.e16),
    child: Row(
      children: [
        const Expanded(child: Divider(height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espace.e12),
          child: Text(AppLocalizations.of(context).ou, style: texte(13, couleur: Couleurs.gris)),
        ),
        const Expanded(child: Divider(height: 1)),
      ],
    ),
  );
}
