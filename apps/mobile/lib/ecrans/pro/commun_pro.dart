import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/fichiers.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/composants.dart';
import '../../ui/mouvement.dart';
import '../../ui/squelettes.dart';
import '../compte.dart';
import '../connexion.dart';

/// Onglet d'un espace pro : icône, libellé et chemin.
typedef OngletPro = ({IconData icone, String libelle});

/// Coquille commune des espaces restaurateur, livreur et admin : contenu + barre d'onglets
/// (en bas sur téléphone ; sur grand écran la barre du haut du cadre web la remplace).
class CoquillePro extends StatelessWidget {
  const CoquillePro({super.key, required this.coquille, required this.onglets, this.onChoisir, this.bandeau});
  final StatefulNavigationShell coquille;
  final List<OngletPro> onglets;

  /// Appelé avant le changement d'onglet (pour relire une liste, par exemple).
  final ValueChanged<int>? onChoisir;

  /// Bandeau d'information au-dessus du contenu (restaurant en attente de validation, par exemple).
  final Widget? bandeau;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Couleurs.blanc,
    body: bandeau == null
        ? FonduChangement(cle: coquille.currentIndex, child: coquille)
        : Column(
            children: [
              bandeau!,
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: FonduChangement(cle: coquille.currentIndex, child: coquille),
                ),
              ),
            ],
          ),
    bottomNavigationBar: estLarge(context)
        ? null
        : BarreOnglets(
            onglets: onglets,
            actif: coquille.currentIndex,
            onChoisir: (i) {
              onChoisir?.call(i);
              coquille.goBranch(i, initialLocation: i == coquille.currentIndex);
            },
          ),
  );
}

/// Barre d'onglets de la charte (même dessin que celle du client).
class BarreOnglets extends StatelessWidget {
  const BarreOnglets({super.key, required this.onglets, required this.actif, required this.onChoisir});
  final List<OngletPro> onglets;
  final int actif;
  final ValueChanged<int> onChoisir;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Couleurs.blanc,
      border: Border(top: BorderSide(color: Couleurs.ligne)),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: Tailles.barreOnglets - 14,
        child: Row(
          children: [
            for (var i = 0; i < onglets.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == actif,
                  button: true,
                  child: InkWell(
                    onTap: () => onChoisir(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                          decoration: BoxDecoration(
                            color: i == actif ? Couleurs.indigoClair : null,
                            borderRadius: BorderRadius.circular(Rayons.pilule),
                          ),
                          child: Icon(onglets[i].icone, size: 22, color: i == actif ? Couleurs.indigo : Couleurs.gris),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          onglets[i].libelle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: texte(
                            Typo.onglet,
                            graisse: i == actif ? 700 : 500,
                            couleur: i == actif ? Couleurs.indigo : Couleurs.gris,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// En-tête indigo avec motif ndop : surtitre, titre et action à droite.
class EnTetePro extends StatelessWidget {
  const EnTetePro({
    super.key,
    required this.surtitre,
    required this.intitule,
    this.action,
    this.bas,
    this.fond = Couleurs.indigo,
  });
  final String surtitre;
  final String intitule;
  final Widget? action;

  /// Contenu facultatif sous le titre (puces de période, par exemple).
  final Widget? bas;
  final Color fond;

  @override
  Widget build(BuildContext context) => Container(
    color: fond,
    child: Stack(
      children: [
        const Positioned.fill(child: MotifNdop()),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e16, Espace.e16, Espace.e20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(surtitre, style: texte(12, graisse: 500, couleur: texteSurIndigo)),
                          const SizedBox(height: Espace.e4),
                          Text(
                            intitule,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: titre(Typo.titreEcran, couleur: Couleurs.blanc, espacement: -0.5),
                          ),
                        ],
                      ),
                    ),
                    ?action,
                  ],
                ),
                if (bas != null) ...[const SizedBox(height: Espace.e16), bas!],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Pilule translucide de l'en-tête avec un interrupteur (« Disponible »).
class InterrupteurEnTete extends StatelessWidget {
  const InterrupteurEnTete({super.key, required this.libelle, required this.valeur, required this.onChanged});
  final String libelle;
  final bool valeur;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.only(left: Espace.e12, right: Espace.e4),
    decoration: BoxDecoration(
      color: Couleurs.blanc.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(Rayons.pilule),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(libelle, style: texte(13, graisse: 600, couleur: Couleurs.blanc)),
        Switch(
          value: valeur,
          onChanged: onChanged,
          activeTrackColor: Couleurs.feuille,
          activeThumbColor: Couleurs.blanc,
        ),
      ],
    ),
  );
}

/// Titre d'écran simple (Outfit 24) avec sous-titre et action facultatifs.
class TitreEcranPro extends StatelessWidget {
  const TitreEcranPro({super.key, required this.intitule, this.sousTitre, this.action});
  final String intitule;
  final String? sousTitre;
  final Widget? action;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e16, Espace.e16, Espace.e8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(intitule, style: titre(Typo.titreEcran, espacement: -0.5)),
                if (sousTitre != null) Text(sousTitre!, style: texte(13, couleur: Couleurs.gris)),
              ],
            ),
          ),
          ?action,
        ],
      ),
    ),
  );
}

/// Tuile chiffre (fond brume) : valeur Outfit 22 et libellé.
class TuileChiffre extends StatelessWidget {
  const TuileChiffre({super.key, required this.valeur, required this.libelle, this.couleur = Couleurs.encre});
  final String valeur;
  final String libelle;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Espace.e12),
    decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.carte)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(valeur, style: titre(22, couleur: couleur)),
        ),
        const SizedBox(height: Espace.e4),
        Text(libelle, maxLines: 2, style: texte(12, couleur: Couleurs.gris)),
      ],
    ),
  );
}

/// Carte blanche bordée (safran si [miseEnAvant]).
class CartePro extends StatelessWidget {
  const CartePro({super.key, required this.enfant, this.miseEnAvant = false, this.fond = Couleurs.blanc, this.onTap});
  final Widget enfant;
  final bool miseEnAvant;
  final Color fond;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Espace.e12),
    child: Material(
      color: fond,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Rayons.carte),
        side: BorderSide(color: miseEnAvant ? Couleurs.safran : Couleurs.ligne, width: miseEnAvant ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Rayons.carte),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(Espace.e14), child: enfant),
      ),
    ),
  );
}

/// Deux boutons côte à côte : secondaire (contour) et principal (indigo par défaut).
class PaireBoutons extends StatelessWidget {
  const PaireBoutons({
    super.key,
    this.secondaire,
    this.onSecondaire,
    required this.principal,
    required this.onPrincipal,
    this.principalSafran = false,
    this.secondaireDanger = false,
  });
  final String? secondaire;
  final VoidCallback? onSecondaire;
  final String principal;
  final VoidCallback? onPrincipal;
  final bool principalSafran;
  final bool secondaireDanger;

  @override
  Widget build(BuildContext context) {
    const taille = Size(Tailles.zoneTactileMin, 48);
    final p = principalSafran
        ? FilledButton(
            style: FilledButton.styleFrom(minimumSize: taille),
            onPressed: onPrincipal,
            child: Text(principal),
          )
        : ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: taille),
            onPressed: onPrincipal,
            child: Text(principal),
          );
    return Row(
      children: [
        if (secondaire != null) ...[
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: taille,
                foregroundColor: secondaireDanger ? Couleurs.pimentTexte : Couleurs.indigo,
                side: BorderSide(color: secondaireDanger ? Couleurs.piment : Couleurs.indigo, width: 1.5),
              ),
              onPressed: onSecondaire,
              child: Text(secondaire!),
            ),
          ),
          const SizedBox(width: Espace.e8),
        ],
        Expanded(child: p),
      ],
    );
  }
}

/// État vide : icône, titre et aide.
class VidePro extends StatelessWidget {
  const VidePro({super.key, required this.icone, required this.titreVide, required this.aide});
  final IconData icone;
  final String titreVide;
  final String aide;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Espace.e32, horizontal: Espace.e24),
    child: Column(
      children: [
        Icon(icone, size: 40, color: Couleurs.gris),
        const SizedBox(height: Espace.e12),
        Text(titreVide, textAlign: TextAlign.center, style: texte(16, graisse: 700)),
        const SizedBox(height: Espace.e4),
        Text(
          aide,
          textAlign: TextAlign.center,
          style: texte(14, couleur: Couleurs.gris),
        ),
      ],
    ),
  );
}

Widget titreSection(String t, {Widget? action}) => Padding(
  padding: const EdgeInsets.fromLTRB(0, Espace.e16, 0, Espace.e8),
  child: Row(
    children: [
      Expanded(child: Text(t, style: titre(Typo.section))),
      ?action,
    ],
  ),
);

/// Contenu asynchrone : chargement, erreur avec « Réessayer », ou données.
Widget asynchrone<T>(BuildContext context, AsyncValue<T> valeur, VoidCallback reessayer, Widget Function(T) donnees) =>
    valeur.when(
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: true,
      loading: () => const SqueletteListe(),
      error: (e, _) => BlocErreur(message: messageErreur(AppLocalizations.of(context), e), onReessayer: reessayer),
      data: donnees,
    );

/// Lance une action, affiche l'erreur éventuelle dans une barre en bas de l'écran.
/// Renvoie vrai si l'action a réussi.
Future<bool> executer(BuildContext context, Future<void> Function() action, {String? succes}) async {
  final messager = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  try {
    await action();
    // Le nouveau message remplace l'ancien au lieu d'attendre derrière lui.
    if (succes != null) {
      messager
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(succes)));
    }
    return true;
  } catch (e) {
    messager
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(messageErreur(l, e)), backgroundColor: Couleurs.pimentTexte));
    return false;
  }
}

/// Demande un motif (refus, suspension) dans une feuille, avec des motifs rapides.
Future<String?> demanderMotif(BuildContext context, {required String intitule, List<String> rapides = const []}) {
  final l = AppLocalizations.of(context);
  // Une barre de message encore affichée masquerait le bouton de la feuille.
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final saisie = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, MediaQuery.viewInsetsOf(c).bottom + Espace.e16),
      child: SafeArea(
        child: StatefulBuilder(
          builder: (c, maj) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(intitule, style: titre(Typo.section)),
              const SizedBox(height: Espace.e12),
              if (rapides.isNotEmpty)
                Wrap(
                  spacing: Espace.e8,
                  runSpacing: Espace.e8,
                  children: [
                    for (final m in rapides)
                      Puce(libelle: m, active: saisie.text == m, onTap: () => maj(() => saisie.text = m)),
                  ],
                ),
              const SizedBox(height: Espace.e12),
              TextField(
                controller: saisie,
                onChanged: (_) => maj(() {}),
                decoration: InputDecoration(labelText: l.proMotif),
              ),
              const SizedBox(height: Espace.e16),
              ElevatedButton(
                onPressed: saisie.text.trim().isEmpty ? null : () => Navigator.of(c).pop(saisie.text.trim()),
                child: Text(l.actionConfirmer),
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(saisie.dispose);
}

/// Initiales d'un nom (« Paul T. » → « PT »).
String initiales(String nom) {
  final mots = nom.split(RegExp(r'\s+')).where((m) => m.isNotEmpty).toList();
  return mots.take(2).map((m) => m[0].toUpperCase()).join();
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.nom, this.taille = 44});
  final String nom;
  final double taille;

  @override
  Widget build(BuildContext context) => Container(
    width: taille,
    height: taille,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: Couleurs.indigoClair, shape: BoxShape.circle),
    child: Text(initiales(nom), style: texte(taille * 0.32, graisse: 700, couleur: Couleurs.indigo)),
  );
}

/// Période de statistiques choisie dans les puces.
enum Periode { jour, semaine, mois }

extension PeriodeDates on Periode {
  /// Bornes AAAA-MM-JJ incluses, se terminant aujourd'hui.
  ({String du, String au}) bornes([DateTime? maintenant]) {
    final m = maintenant ?? DateTime.now();
    final jours = switch (this) {
      Periode.jour => 0,
      Periode.semaine => 6,
      Periode.mois => 29,
    };
    String f(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
    return (du: f(m.subtract(Duration(days: jours))), au: f(m));
  }

  String libelle(AppLocalizations l) => switch (this) {
    Periode.jour => l.proPeriodeJour,
    Periode.semaine => l.proPeriodeSemaine,
    Periode.mois => l.proPeriodeMois,
  };
}

/// Sélecteur segmenté de période (fond brume, segment actif blanc).
class SelecteurPeriode extends StatelessWidget {
  const SelecteurPeriode({super.key, required this.valeur, required this.onChanged});
  final Periode valeur;
  final ValueChanged<Periode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(Espace.e4),
      decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.champ)),
      child: Row(
        children: [
          for (final p in Periode.values)
            Expanded(
              child: Semantics(
                selected: p == valeur,
                button: true,
                child: GestureDetector(
                  onTap: () => onChanged(p),
                  child: Container(
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p == valeur ? Couleurs.blanc : null,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      p.libelle(l),
                      style: texte(14, graisse: p == valeur ? 700 : 500, couleur: Couleurs.encre),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// « il y a 30 s », « il y a 2 min », « il y a 3 h ».
String ilYA(AppLocalizations l, DateTime le, [DateTime? maintenant]) {
  final d = (maintenant ?? DateTime.now()).toUtc().difference(le.toUtc());
  if (d.inMinutes < 1) return l.proIlYASecondes(d.inSeconds.clamp(1, 59));
  if (d.inHours < 1) return l.proIlYAMinutes(d.inMinutes);
  if (d.inDays < 1) return l.proIlYAHeures(d.inHours);
  return DateFormat.MMMd(l.localeName).format(le.toLocal());
}

String libelleMode(AppLocalizations l, ModeCommande m) => switch (m) {
  ModeCommande.livraison => l.modeLivraison,
  ModeCommande.emporter => l.modeEmporter,
  ModeCommande.surPlace => l.modeSurPlace,
};

/// Télécharge un rapport PDF, l'enregistre sur l'appareil (Téléchargements sur le web) et propose de le partager.
Future<void> rapportTelecharge(
  BuildContext context,
  String nomFichier,
  Future<List<int>> Function() telecharger,
) async {
  final l = AppLocalizations.of(context);
  final enregistreur = ProviderScope.containerOf(context, listen: false).read(enregistreurFichiersProvider);
  String? chemin;
  final ok = await executer(context, () async {
    final octets = await telecharger();
    chemin = await enregistreur.enregistrer(Uint8List.fromList(octets), nomFichier);
  });
  if (!ok || !context.mounted || chemin == null) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l.proRapportEnregistre(nomFichier)),
        duration: const Duration(seconds: 6),
        action: enregistreur.partagePossible
            ? SnackBarAction(label: l.proPartager, onPressed: () => enregistreur.partager(chemin!))
            : null,
      ),
    );
}

/// Nom de fichier d'un rapport : `rapport-SUJET-DU_AU.pdf`, sans caractère gênant.
String nomRapport(String sujet, ({String du, String au}) b) {
  final propre = sujet
      .toLowerCase()
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return 'rapport-${propre.isEmpty ? 'dschang' : propre}-${b.du}_${b.au}.pdf';
}

/// Profil commun des pros : nom, téléphone, mode démo, langue, déconnexion, et des lignes propres au rôle.
class ProfilPro extends ConsumerWidget {
  const ProfilPro({super.key, this.lignes = const [], this.sansTitre = false});
  final List<Widget> lignes;
  final bool sansTitre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final u = ref.watch(sessionProvider).utilisateur;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!sansTitre) TitreEcranPro(intitule: u?.nom ?? l.ongletProfil),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Espace.e16),
            children: [
              SectionCompte(espace: espaceCourant(context, u)),
              ...lignes,
              if (modeDemo) ...[
                Container(
                  padding: const EdgeInsets.all(Espace.e14),
                  decoration: BoxDecoration(
                    color: Couleurs.safranClair,
                    borderRadius: BorderRadius.circular(Rayons.carte),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.modeDemo, style: texte(15, graisse: 700)),
                      const SizedBox(height: Espace.e4),
                      Text(l.proModeDemoAide, style: texte(14)),
                    ],
                  ),
                ),
                const SizedBox(height: Espace.e24),
              ],
              Row(
                children: [
                  Expanded(child: Text(l.langue, style: texte(15, graisse: 600))),
                  const BasculeLangue(surFondClair: true),
                ],
              ),
              const SizedBox(height: Espace.e24),
              OutlinedButton(
                onPressed: () => ref.read(sessionProvider.notifier).deconnecter(),
                child: Text(l.actionSeDeconnecter),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
