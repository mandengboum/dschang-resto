import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/modeles.dart';
import '../api/photos_demo.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/composants.dart';
import '../ui/logo.dart';

/// Version affichée dans « À propos » ; un test vérifie qu'elle suit `pubspec.yaml`.
const versionApp = '0.1.0';

/// Contacts de l'assistance, fournis au build (`--dart-define=SUPPORT_EMAIL=…`).
/// Vides : la rubrique « Nous contacter » n'apparaît pas.
class ContactAssistance {
  const ContactAssistance({
    this.email = const String.fromEnvironment('SUPPORT_EMAIL'),
    this.whatsapp = const String.fromEnvironment('SUPPORT_WHATSAPP'),
  });
  final String email;

  /// Numéro international, par exemple `+237…`.
  final String whatsapp;

  bool get renseigne => email.isNotEmpty || whatsapp.isNotEmpty;
  Uri get lienEmail => Uri(scheme: 'mailto', path: email);
  Uri get lienWhatsapp => Uri.https('wa.me', '/${whatsapp.replaceAll(RegExp('[^0-9]'), '')}');
}

/// Question et réponse de l'aide.
typedef QuestionAide = (String question, String reponse);

/// Questions propres à un espace, puis celles qui concernent tous les comptes.
List<QuestionAide> questionsEspace(AppLocalizations l, Role r) => switch (r) {
  Role.client => [
    (l.aideCommanderQ, l.aideCommanderR),
    (l.aidePayerQ, l.aidePayerR),
    (l.aideSuivreQ, l.aideSuivreR),
    (l.aideCodeQ, l.aideCodeR),
    (l.aideNonRemiseQ, l.aideNonRemiseR),
    (l.aideClientAvisQ, l.aideClientAvisR),
    (l.aideReserverQ, l.aideReserverR),
    (l.aideProchesQ, l.aideProchesR),
  ],
  Role.restaurateur => [
    (l.aideRestoValidationQ, l.aideRestoValidationR),
    (l.aideRestoCarteQ, l.aideRestoCarteR),
    (l.aideRestoPositionQ, l.aideRestoPositionR),
    (l.aideRestoLivreurQ, l.aideRestoLivreurR),
    (l.aideRestoPaieQ, l.aideRestoPaieR),
  ],
  Role.livreur => [
    (l.aideLivreurValidationQ, l.aideLivreurValidationR),
    (l.aideLivreurRestaurantQ, l.aideLivreurRestaurantR),
    (l.aideLivreurPositionQ, l.aideLivreurPositionR),
    (l.aideLivreurGainQ, l.aideLivreurGainR),
    (l.aideLivreurCodeQ, l.aideLivreurCodeR),
    (l.aideLivreurProblemeQ, l.aideLivreurProblemeR),
  ],
  Role.admin => [
    (l.aideAdminValiderQ, l.aideAdminValiderR),
    (l.aideAdminRolesQ, l.aideAdminRolesR),
    (l.aideAdminReclamationQ, l.aideAdminReclamationR),
  ],
};

List<QuestionAide> questionsCompte(AppLocalizations l) => [
  (l.aideConnexionQ, l.aideConnexionR),
  (l.aideLangueQ, l.aideLangueR),
  (l.aidePositionQ, l.aidePositionR),
];

/// Lignes « Aide », « À propos », règles et suppression du compte, dans le profil de chaque espace.
class LiensAide extends StatelessWidget {
  const LiensAide({super.key, required this.espace});
  final Role espace;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Espace.e24),
      child: CadreLiens(
        enfants: [
          LienInfo(
            icone: Icons.help_outline_rounded,
            libelle: l.aideTitre,
            onTap: () => context.push('/${espace.valeur}/aide'),
          ),
          LienInfo(
            icone: Icons.info_outline_rounded,
            libelle: l.aProposTitre,
            onTap: () => context.push('/${espace.valeur}/a-propos'),
          ),
          ...liensRegles(context),
          LienInfo(
            icone: Icons.person_remove_outlined,
            libelle: l.suppressionTitre,
            onTap: () => context.push('/suppression-compte'),
          ),
        ],
      ),
    );
  }
}

/// Liens vers les conditions d'utilisation et la politique de confidentialité.
List<Widget> liensRegles(BuildContext context) {
  final l = AppLocalizations.of(context);
  return [
    LienInfo(icone: Icons.gavel_rounded, libelle: l.reglesConditions, onTap: () => context.push('/conditions')),
    LienInfo(
      icone: Icons.privacy_tip_outlined,
      libelle: l.reglesConfidentialite,
      onTap: () => context.push('/confidentialite'),
    ),
  ];
}

/// Aide : questions fréquentes de l'espace, puis du compte.
class EcranAide extends StatelessWidget {
  const EcranAide({super.key, required this.espace, this.contact = const ContactAssistance()});
  final Role espace;
  final ContactAssistance contact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PageInfo(
      intitule: l.aideTitre,
      enfants: [
        _Questions(questionsEspace(l, espace)),
        const SizedBox(height: Espace.e24),
        Text(l.aideCompte, style: texte(15, graisse: 700)),
        const SizedBox(height: Espace.e8),
        _Questions(questionsCompte(l)),
        _Contact(contact),
      ],
    );
  }
}

/// À propos : présentation, version, crédits et licences.
class EcranAPropos extends StatelessWidget {
  const EcranAPropos({super.key, this.contact = const ContactAssistance()});
  final ContactAssistance contact;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PageInfo(
      intitule: l.aProposTitre,
      enfants: [
        Container(
          padding: const EdgeInsets.all(Espace.e20),
          decoration: BoxDecoration(color: Couleurs.indigo, borderRadius: BorderRadius.circular(Rayons.carte)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const LogoComplet(surIndigo: true, tailleIcone: 44),
              const SizedBox(height: Espace.e12),
              Text(l.aProposVersion(versionApp), style: texte(13, couleur: texteSurIndigo)),
            ],
          ),
        ),
        const SizedBox(height: Espace.e20),
        Text(l.aProposTexte, style: texte(15)),
        const SizedBox(height: Espace.e12),
        Text(l.aProposRoles, style: texte(15)),
        const SizedBox(height: Espace.e24),
        CadreLiens(
          enfants: [
            ...liensRegles(context),
            LienInfo(
              icone: Icons.map_outlined,
              libelle: l.aProposCarte,
              onTap: () => unawaited(launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'))),
            ),
            LienInfo(
              icone: Icons.photo_camera_outlined,
              libelle: l.creditsPhotosTitre,
              onTap: () => unawaited(
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranCreditsPhotos())),
              ),
            ),
            LienInfo(
              icone: Icons.description_outlined,
              libelle: l.aProposLicences,
              onTap: () => showLicensePage(context: context, applicationName: l.nomApp, applicationVersion: versionApp),
            ),
          ],
        ),
        _Contact(contact),
      ],
    );
  }
}

/// Origine et licence des photos d'exemple du mode démo.
class EcranCreditsPhotos extends StatelessWidget {
  const EcranCreditsPhotos({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PageInfo(
      intitule: l.creditsPhotosTitre,
      enfants: [
        Text(l.creditsPhotosTexte, style: texte(15)),
        const SizedBox(height: Espace.e20),
        CadreLiens(
          enfants: [
            for (final p in PhotosDemo.toutes)
              ListTile(
                minTileHeight: 72,
                leading: Visuel(url: p.chemin, largeur: 56, hauteur: 56, rayon: Espace.e12),
                title: Text(p.titre, style: texte(14, graisse: 600)),
                trailing: TextButton(
                  onPressed: () => unawaited(launchUrl(Uri.parse(p.licence.adresse))),
                  child: Text(p.licence.libelle),
                ),
                onTap: () => unawaited(launchUrl(p.page)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Page d'information : en-tête avec retour et contenu défilant, à largeur de lecture.
class PageInfo extends StatelessWidget {
  const PageInfo({super.key, required this.intitule, required this.enfants});
  final String intitule;
  final List<Widget> enfants;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Couleurs.blanc,
    body: Center(
      child: ConstrainedBox(
        // Lignes de texte lisibles sur grand écran.
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            EnTeteSimple(intitule: intitule),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  Espace.e16,
                  Espace.e8,
                  Espace.e16,
                  Espace.e24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: enfants,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Questions extends StatelessWidget {
  const _Questions(this.questions);
  final List<QuestionAide> questions;

  @override
  Widget build(BuildContext context) => CadreLiens(
    enfants: [
      for (final (question, reponse) in questions)
        ExpansionTile(
          title: Text(question, style: texte(15, graisse: 600)),
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: Couleurs.indigo,
          collapsedIconColor: Couleurs.gris,
          childrenPadding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(reponse, style: texte(14, couleur: Couleurs.gris))],
        ),
    ],
  );
}

class _Contact extends StatelessWidget {
  const _Contact(this.contact);
  final ContactAssistance contact;

  @override
  Widget build(BuildContext context) {
    if (!contact.renseigne) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: Espace.e24),
        Text(l.aideContact, style: texte(15, graisse: 700)),
        const SizedBox(height: Espace.e8),
        CadreLiens(
          enfants: [
            if (contact.whatsapp.isNotEmpty)
              LienInfo(
                icone: Icons.chat_outlined,
                libelle: 'WhatsApp · ${contact.whatsapp}',
                onTap: () => unawaited(launchUrl(contact.lienWhatsapp, mode: LaunchMode.externalApplication)),
              ),
            if (contact.email.isNotEmpty)
              LienInfo(
                icone: Icons.mail_outline_rounded,
                libelle: contact.email,
                onTap: () => unawaited(launchUrl(contact.lienEmail)),
              ),
          ],
        ),
      ],
    );
  }
}

class CadreLiens extends StatelessWidget {
  const CadreLiens({super.key, required this.enfants});
  final List<Widget> enfants;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: Couleurs.ligne),
      borderRadius: BorderRadius.circular(Rayons.carte),
    ),
    clipBehavior: Clip.antiAlias,
    child: Material(
      color: Couleurs.blanc,
      child: Column(
        children: [
          for (var i = 0; i < enfants.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: Espace.e16, endIndent: Espace.e16),
            enfants[i],
          ],
        ],
      ),
    ),
  );
}

class LienInfo extends StatelessWidget {
  const LienInfo({super.key, required this.icone, required this.libelle, required this.onTap});
  final IconData icone;
  final String libelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icone, color: Couleurs.indigo),
    title: Text(libelle, style: texte(15, graisse: 600)),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}
