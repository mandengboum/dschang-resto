import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/erreur_api.dart';
import '../api/modeles.dart';
import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/adaptatif.dart';
import '../ui/composants.dart';
import 'auth/cadre_auth.dart' show MessageErreurFormulaire;

/// Bloc « Mon compte » commun à tous les profils : identité (nom modifiable), espaces du compte,
/// et rejoindre la plateforme comme restaurateur ou livreur.
class SectionCompte extends ConsumerWidget {
  const SectionCompte({super.key, required this.espace});

  /// Espace dans lequel le profil est affiché.
  final Role espace;

  Future<void> _modifierNom(BuildContext context, WidgetRef ref, Utilisateur u) async {
    final l = AppLocalizations.of(context);
    final ctrl = TextEditingController(text: u.nom);
    final nom = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.compteModifierNom),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: l.champNom),
          onSubmitted: (v) => Navigator.of(c).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(l.actionAnnuler)),
          FilledButton(onPressed: () => Navigator.of(c).pop(ctrl.text), child: Text(l.actionEnregistrer)),
        ],
      ),
    );
    ctrl.dispose();
    if (nom == null || nom.trim().length < 2 || nom.trim() == u.nom) return;
    try {
      final maj = await ref.read(apiProvider).modifierProfil(nom: nom.trim());
      await ref.read(sessionProvider.notifier).majUtilisateur(maj);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageErreur(l, e))));
      }
    }
  }

  Future<void> _devenirRestaurateur(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.compteDevenirRestaurateur),
        content: Text(l.compteDevenirRestaurateurTexte),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l.actionAnnuler)),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(l.compteActionInscrireRestaurant)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(sessionProvider.notifier).devenirRestaurateur();
      if (context.mounted) context.go(accueilDuRole(Role.restaurateur));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageErreur(l, e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final u = ref.watch(sessionProvider).utilisateur;
    if (u == null) return const SizedBox.shrink();
    final autres = Role.values.where((r) => u.roles.contains(r) && r != espace).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Carte(
          enfants: [
            _Ligne(
              icone: Icons.person_outline_rounded,
              titre: l.champNom,
              valeur: u.nom,
              action: IconButton(
                tooltip: l.compteModifierNom,
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () => _modifierNom(context, ref, u),
              ),
            ),
            if (u.email != null) _Ligne(icone: Icons.mail_outline_rounded, titre: l.champEmail, valeur: u.email!),
            if (u.telephone != null)
              _Ligne(icone: Icons.phone_outlined, titre: l.profilTelephone, valeur: u.telephone!),
            // Seul l'administrateur se connecte avec un mot de passe ; les autres reçoivent un code.
            if (u.roles.contains(Role.admin))
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded, color: Couleurs.gris, size: 20),
                title: Text(l.motDePasseChanger, style: texte(15, graisse: 600)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showDialog<void>(context: context, builder: (_) => const DialogueMotDePasse()),
              ),
          ],
        ),
        if (autres.isNotEmpty) ...[
          const SizedBox(height: Espace.e20),
          Text(l.espacesTitre, style: texte(15, graisse: 700)),
          const SizedBox(height: Espace.e4),
          Text(l.espacesAide, style: texte(13, couleur: Couleurs.gris)),
          const SizedBox(height: Espace.e8),
          _Carte(
            enfants: [
              for (final r in autres)
                ListTile(
                  leading: Icon(iconeRole(r), color: Couleurs.indigo),
                  title: Text(l.espaceAller(libelleRoleCourt(l, r)), style: texte(15, graisse: 600)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.go(accueilDuRole(r)),
                ),
            ],
          ),
        ],
        if (!u.roles.contains(Role.restaurateur) || !u.roles.contains(Role.livreur)) ...[
          const SizedBox(height: Espace.e20),
          Text(l.compteRejoindre, style: texte(15, graisse: 700)),
          const SizedBox(height: Espace.e8),
          _Carte(
            enfants: [
              if (!u.roles.contains(Role.restaurateur))
                ListTile(
                  leading: const Icon(Icons.storefront_outlined, color: Couleurs.indigo),
                  title: Text(l.compteDevenirRestaurateur, style: texte(15, graisse: 600)),
                  subtitle: Text(l.inscriptionRestaurateurAide, style: texte(13, couleur: Couleurs.gris)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _devenirRestaurateur(context, ref),
                ),
              if (!u.roles.contains(Role.livreur))
                ListTile(
                  leading: const Icon(Icons.two_wheeler_outlined, color: Couleurs.indigo),
                  title: Text(l.livreurDevenirTitre, style: texte(15, graisse: 600)),
                  subtitle: Text(l.inscriptionLivreurAide, style: texte(13, couleur: Couleurs.gris)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/devenir-livreur'),
                ),
            ],
          ),
        ],
        const SizedBox(height: Espace.e24),
      ],
    );
  }
}

/// Changement du mot de passe administrateur : l'actuel, puis le nouveau deux fois.
class DialogueMotDePasse extends ConsumerStatefulWidget {
  const DialogueMotDePasse({super.key});

  @override
  ConsumerState<DialogueMotDePasse> createState() => _EtatMotDePasse();
}

class _EtatMotDePasse extends ConsumerState<DialogueMotDePasse> {
  static const _longueurMin = 12;
  final _actuel = TextEditingController();
  final _nouveau = TextEditingController();
  final _confirmation = TextEditingController();
  bool _visible = false;
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _actuel.dispose();
    _nouveau.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (_enCours) return;
    final l = AppLocalizations.of(context);
    final erreur = _actuel.text.isEmpty
        ? l.motDePasseActuelRequis
        : _nouveau.text.length < _longueurMin
        ? l.motDePasseTropCourt(_longueurMin)
        : _nouveau.text != _confirmation.text
        ? l.motDePasseDifferents
        : null;
    setState(() {
      _erreur = erreur;
      _enCours = erreur == null;
    });
    if (erreur != null) return;
    final messager = ScaffoldMessenger.of(context);
    try {
      await ref.read(sessionProvider.notifier).changerMotDePasse(actuel: _actuel.text, nouveau: _nouveau.text);
      if (mounted) Navigator.of(context).pop();
      messager.showSnackBar(SnackBar(content: Text(l.motDePasseChange)));
    } catch (e) {
      if (mounted) {
        setState(() {
          _erreur = messageErreur(l, e);
          _enCours = false;
        });
      }
    }
  }

  Widget _champ(TextEditingController c, String libelle, String indice, {bool dernier = false, String? aide}) =>
      TextField(
        controller: c,
        obscureText: !_visible,
        autofillHints: [indice],
        textInputAction: dernier ? TextInputAction.done : TextInputAction.next,
        decoration: InputDecoration(labelText: libelle, helperText: aide),
        onSubmitted: dernier ? (_) => _enregistrer() : null,
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.motDePasseChanger),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Espace.e8),
                _champ(_actuel, l.motDePasseActuel, AutofillHints.password),
                const SizedBox(height: Espace.e12),
                _champ(
                  _nouveau,
                  l.motDePasseNouveau,
                  AutofillHints.newPassword,
                  aide: l.motDePasseLongueur(_longueurMin),
                ),
                const SizedBox(height: Espace.e12),
                _champ(_confirmation, l.motDePasseConfirmation, AutofillHints.newPassword, dernier: true),
                CheckboxListTile(
                  value: _visible,
                  onChanged: (v) => setState(() => _visible = v ?? false),
                  title: Text(l.motDePasseAfficher, style: texte(14)),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                if (_erreur != null) MessageErreurFormulaire(_erreur!),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _enCours ? null : () => Navigator.of(context).pop(), child: Text(l.actionAnnuler)),
        FilledButton(onPressed: _enCours ? null : _enregistrer, child: Text(l.actionEnregistrer)),
      ],
    );
  }
}

class _Carte extends StatelessWidget {
  const _Carte({required this.enfants});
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

class _Ligne extends StatelessWidget {
  const _Ligne({required this.icone, required this.titre, required this.valeur, this.action});
  final IconData icone;
  final String titre;
  final String valeur;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e12, Espace.e8, Espace.e12),
    child: Row(
      children: [
        Icon(icone, size: 20, color: Couleurs.gris),
        const SizedBox(width: Espace.e12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titre, style: _petit),
              Text(valeur, style: _fort),
            ],
          ),
        ),
        ?action,
      ],
    ),
  );

  static final _petit = texte(12, couleur: Couleurs.gris);
  static final _fort = texte(15, graisse: 600);
}

/// Espace d'après la page courante (pour les profils partagés entre espaces).
Role espaceCourant(BuildContext context, Utilisateur? u) {
  try {
    return espaceDuChemin(GoRouterState.of(context).uri.path) ?? u?.rolePrincipal ?? Role.client;
  } catch (_) {
    return u?.rolePrincipal ?? Role.client;
  }
}
