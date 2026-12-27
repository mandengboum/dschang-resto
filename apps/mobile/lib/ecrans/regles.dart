import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/erreur_api.dart';
import '../api/modeles.dart';
import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/composants.dart';
import 'aide.dart';
import 'auth/cadre_auth.dart' show MessageErreurFormulaire;
import 'connexion.dart' show BasculeLangue;
import 'regles_textes.dart';

/// Conditions d'utilisation, lisibles sans compte.
class EcranConditions extends StatelessWidget {
  const EcranConditions({super.key, this.exploitant = const Exploitant()});
  final Exploitant exploitant;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _PageRegle(intitule: l.reglesConditions, sections: conditionsUtilisation(l.localeName, exploitant));
  }
}

/// Politique de confidentialité, lisible sans compte (adresse à donner aux magasins d'applications).
class EcranConfidentialite extends StatelessWidget {
  const EcranConfidentialite({super.key, this.exploitant = const Exploitant()});
  final Exploitant exploitant;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _PageRegle(intitule: l.reglesConfidentialite, sections: politiqueConfidentialite(l.localeName, exploitant));
  }
}

class _PageRegle extends StatelessWidget {
  const _PageRegle({required this.intitule, required this.sections});
  final String intitule;
  final List<SectionRegle> sections;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final date = DateFormat.yMMMMd(l.localeName).format(DateTime.parse(versionConditions));
    return PageInfo(
      intitule: intitule,
      enfants: [
        Row(
          children: [
            Expanded(
              child: Text(l.reglesVersion(date), style: texte(13, couleur: Couleurs.gris)),
            ),
            const BasculeLangue(surFondClair: true),
          ],
        ),
        for (final (i, (titreSection, paragraphes)) in sections.indexed) ...[
          const SizedBox(height: Espace.e20),
          Text('${i + 1}. $titreSection', style: titre(Typo.sousTitre, graisse: 600)),
          for (final p in paragraphes)
            Padding(
              padding: const EdgeInsets.only(top: Espace.e8),
              child: Text(p, style: texte(15)),
            ),
        ],
      ],
    );
  }
}

/// Les deux accords exigés pour ouvrir un compte, jamais cochés d'avance, avec les textes à portée.
/// [onChange] reçoit `true` quand les deux cases sont cochées.
class CasesAccord extends StatefulWidget {
  const CasesAccord({super.key, required this.onChange, this.actif = true});
  final ValueChanged<bool> onChange;
  final bool actif;

  @override
  State<CasesAccord> createState() => _EtatCasesAccord();
}

class _EtatCasesAccord extends State<CasesAccord> {
  bool _conditions = false;
  bool _age = false;

  void _maj(VoidCallback f) {
    setState(f);
    widget.onChange(_conditions && _age);
  }

  Widget _case(String libelle, bool valeur, ValueChanged<bool> onChange) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    enabled: widget.actif,
    value: valeur,
    onChanged: (v) => _maj(() => onChange(v ?? false)),
    title: Text(libelle, style: texte(14)),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _case(l.accordConditions, _conditions, (v) => _conditions = v),
        Wrap(
          spacing: Espace.e8,
          children: [
            TextButton(onPressed: () => context.push('/conditions'), child: Text(l.reglesConditions)),
            TextButton(onPressed: () => context.push('/confidentialite'), child: Text(l.reglesConfidentialite)),
          ],
        ),
        _case(l.accordAge, _age, (v) => _age = v),
      ],
    );
  }
}

/// Recueille l'accord avant de créer un compte depuis la connexion (code ou Google).
Future<bool> demanderAccord(BuildContext context) async {
  final l = AppLocalizations.of(context);
  var accord = false;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
        child: StatefulBuilder(
          builder: (c, maj) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.accordTitreCreation, style: titre(Typo.section)),
              const SizedBox(height: Espace.e8),
              CasesAccord(onChange: (v) => maj(() => accord = v)),
              const SizedBox(height: Espace.e16),
              FilledButton(onPressed: accord ? () => Navigator.of(c).pop(true) : null, child: Text(l.accordAction)),
              const SizedBox(height: Espace.e8),
              TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l.actionAnnuler)),
            ],
          ),
        ),
      ),
    ),
  );
  return ok ?? false;
}

/// Page bloquante : le compte est ouvert mais n'a pas accepté les conditions en vigueur
/// (compte créé par un restaurant, compte ancien, ou nouvelle version des textes).
class EcranAccepterConditions extends ConsumerStatefulWidget {
  const EcranAccepterConditions({super.key});

  @override
  ConsumerState<EcranAccepterConditions> createState() => _EtatAccepterConditions();
}

class _EtatAccepterConditions extends ConsumerState<EcranAccepterConditions> {
  bool _accord = false;
  bool _enCours = false;
  String? _erreur;

  Future<void> _accepter() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      // Le routeur quitte la page dès que la session porte la version acceptée.
      await ref.read(sessionProvider.notifier).accepterConditions();
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(Espace.e16),
              children: [
                const Align(alignment: Alignment.centerRight, child: BasculeLangue(surFondClair: true)),
                const SizedBox(height: Espace.e16),
                Text(l.accordTitre, style: titre(Typo.titreEcran, espacement: -0.5)),
                const SizedBox(height: Espace.e8),
                Text(l.accordTexte, style: texte(15, couleur: Couleurs.gris)),
                const SizedBox(height: Espace.e16),
                CasesAccord(actif: !_enCours, onChange: (v) => setState(() => _accord = v)),
                const SizedBox(height: Espace.e16),
                if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
                FilledButton(onPressed: _accord && !_enCours ? _accepter : null, child: Text(l.accordAction)),
                const SizedBox(height: Espace.e8),
                TextButton(
                  onPressed: _enCours ? null : () => ref.read(sessionProvider.notifier).deconnecter(),
                  child: Text(l.actionSeDeconnecter),
                ),
                TextButton(
                  onPressed: _enCours ? null : () => context.push('/suppression-compte'),
                  child: Text(l.suppressionTitre),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Suppression du compte : ce qui est effacé, ce qui reste, et le bouton pour un compte connecté.
/// La page est publique : Google Play demande une adresse web où l'expliquer.
class EcranSuppressionCompte extends ConsumerStatefulWidget {
  const EcranSuppressionCompte({super.key});

  @override
  ConsumerState<EcranSuppressionCompte> createState() => _EtatSuppressionCompte();
}

class _EtatSuppressionCompte extends ConsumerState<EcranSuppressionCompte> {
  bool _enCours = false;
  String? _erreur;

  Future<void> _supprimer() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.suppressionConfirmer),
        content: Text(l.suppressionTexte),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l.actionAnnuler)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Couleurs.pimentTexte, foregroundColor: Couleurs.blanc),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(l.suppressionAction),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    final messager = ScaffoldMessenger.of(context);
    final routeur = GoRouter.of(context);
    try {
      await ref.read(sessionProvider.notifier).supprimerCompte();
      routeur.go('/connexion');
      messager.showSnackBar(SnackBar(content: Text(l.suppressionFaite)));
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  List<Widget> _bloc(String intitule, String contenu) => [
    const SizedBox(height: Espace.e20),
    Text(intitule, style: texte(15, graisse: 700)),
    const SizedBox(height: Espace.e4),
    Text(contenu, style: texte(15)),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final u = ref.watch(sessionProvider).utilisateur;
    return PageInfo(
      intitule: l.suppressionTitre,
      enfants: [
        Text(l.suppressionTexte, style: texte(15)),
        ..._bloc(l.suppressionEfface, l.suppressionEffaceTexte),
        ..._bloc(l.suppressionGarde, l.suppressionGardeTexte),
        const SizedBox(height: Espace.e24),
        if (u == null) ...[
          Text(l.suppressionConnexion, style: texte(15, graisse: 600)),
          const SizedBox(height: Espace.e12),
          FilledButton(onPressed: () => context.go('/connexion'), child: Text(l.actionSeConnecter)),
        ] else if (u.roles.contains(Role.admin))
          Text(l.suppressionAdmin, style: texte(15, graisse: 600))
        else ...[
          if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Couleurs.pimentTexte, foregroundColor: Couleurs.blanc),
            onPressed: _enCours ? null : _supprimer,
            child: Text(l.suppressionAction),
          ),
        ],
      ],
    );
  }
}
