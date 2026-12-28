import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/squelettes.dart';
import '../auth/cadre_auth.dart' show MessageErreurFormulaire, emailPlausible, normaliserTelephone;
import '../pro/commun_pro.dart';

String libelleRole(AppLocalizations l, Role r) => switch (r) {
  Role.client => l.roleClient,
  Role.restaurateur => l.roleRestaurateur,
  Role.livreur => l.roleLivreur,
  Role.admin => l.roleAdmin,
};

/// 32 · Comptes > Utilisateurs : tous les comptes, recherche, filtre par rôle, création, modification,
/// suspension et suppression.
class ListeUtilisateursAdmin extends ConsumerStatefulWidget {
  const ListeUtilisateursAdmin({super.key});

  @override
  ConsumerState<ListeUtilisateursAdmin> createState() => _EtatListeUtilisateurs();
}

class _EtatListeUtilisateurs extends ConsumerState<ListeUtilisateursAdmin> {
  static const _taillePage = 20;
  final _recherche = TextEditingController();
  Timer? _attente;
  Role? _role;
  final _comptes = <UtilisateurAdmin>[];
  int _total = 0;
  int _page = 0;
  bool _charge = false;
  Object? _erreur;

  @override
  void initState() {
    super.initState();
    _recharger();
  }

  @override
  void dispose() {
    _attente?.cancel();
    _recherche.dispose();
    super.dispose();
  }

  Future<void> _recharger() async {
    setState(() {
      _comptes.clear();
      _page = 0;
      _total = 0;
    });
    await _suite();
  }

  Future<void> _suite() async {
    if (_charge) return;
    setState(() {
      _charge = true;
      _erreur = null;
    });
    final demande = (_role, _recherche.text);
    try {
      final p = await ref
          .read(apiProvider)
          .listerUtilisateursAdmin(role: _role, q: _recherche.text, page: _page + 1, taillePage: _taillePage);
      // Un filtre a changé pendant la requête : la réponse ne correspond plus.
      if (!mounted || demande != (_role, _recherche.text)) return;
      setState(() {
        _comptes.addAll(p.elements);
        _total = p.total;
        _page = p.page;
      });
    } catch (e) {
      if (mounted) setState(() => _erreur = e);
    } finally {
      if (mounted) setState(() => _charge = false);
    }
  }

  void _rechercher(String _) {
    _attente?.cancel();
    _attente = Timer(const Duration(milliseconds: 300), () {
      _charge = false;
      _recharger();
    });
  }

  Future<void> _changerStatut(UtilisateurAdmin c) async {
    final l = AppLocalizations.of(context);
    final suspendre = c.statut == StatutCompte.actif;
    String? motif;
    if (suspendre) {
      motif = await demanderMotif(
        context,
        intitule: l.adminSuspendreCompte(c.utilisateur.nom),
        rapides: [l.adminMotifImpayes, l.adminMotifComportement, l.adminMotifFauxCompte],
      );
      if (motif == null || !mounted) return;
    }
    await executer(context, () async {
      final n = await ref
          .read(apiProvider)
          .changerStatutUtilisateur(c.id, suspendre ? StatutCompte.suspendu : StatutCompte.actif, motif: motif);
      if (!mounted) return;
      setState(() {
        final i = _comptes.indexWhere((x) => x.id == n.id);
        if (i >= 0) _comptes[i] = n;
      });
    }, succes: l.adminDecisionEnregistree);
  }

  Future<void> _changerRoles(UtilisateurAdmin c, {required bool estMoi}) async {
    final l = AppLocalizations.of(context);
    final roles = await showDialog<List<Role>>(
      context: context,
      builder: (_) => _DialogueRoles(compte: c, estMoi: estMoi),
    );
    if (roles == null || !mounted) return;
    await executer(context, () async {
      final n = await ref.read(apiProvider).changerRolesUtilisateur(c.id, roles);
      if (!mounted) return;
      setState(() {
        final i = _comptes.indexWhere((x) => x.id == n.id);
        if (i >= 0) _comptes[i] = n;
      });
    }, succes: l.adminRolesEnregistres);
  }

  void _remplacer(UtilisateurAdmin n) {
    final i = _comptes.indexWhere((x) => x.id == n.id);
    if (i >= 0) setState(() => _comptes[i] = n);
  }

  void _annoncer(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _creer() async {
    final l = AppLocalizations.of(context);
    final n = await showDialog<UtilisateurAdmin>(context: context, builder: (_) => const _DialogueCompte());
    if (n == null || !mounted) return;
    _annoncer(l.adminCompteCree(n.utilisateur.nom));
    _charge = false;
    await _recharger();
  }

  Future<void> _modifier(UtilisateurAdmin c) async {
    final l = AppLocalizations.of(context);
    final n = await showDialog<UtilisateurAdmin>(
      context: context,
      builder: (_) => _DialogueCompte(compte: c),
    );
    if (n == null || !mounted) return;
    _remplacer(n);
    _annoncer(l.adminCompteModifie);
  }

  Future<void> _supprimer(UtilisateurAdmin c) async {
    final l = AppLocalizations.of(context);
    if (c.utilisateur.roles.contains(Role.admin)) return _annoncer(l.adminSupprimerAdmin);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(l.adminSupprimerTitre(c.utilisateur.nom)),
        content: SizedBox(
          width: 420,
          child: Text(
            [
              l.adminSupprimerTexte,
              if (c.utilisateur.roles.contains(Role.restaurateur)) l.adminSupprimerResto,
            ].join('\n\n'),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(l.actionAnnuler)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Couleurs.pimentTexte, foregroundColor: Couleurs.blanc),
            onPressed: () => Navigator.of(d).pop(true),
            child: Text(l.suppressionAction),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await executer(context, () async {
      await ref.read(apiProvider).supprimerUtilisateurAdmin(c.id);
      if (!mounted) return;
      setState(() {
        _comptes.removeWhere((x) => x.id == c.id);
        _total--;
      });
    }, succes: l.adminCompteSupprime);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final moi = ref.watch(sessionProvider).utilisateur?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
          child: TextField(
            controller: _recherche,
            onChanged: _rechercher,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: l.adminRechercherCompte,
              hintText: l.adminRechercherCompteAide,
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
        ),
        const SizedBox(height: Espace.e8),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
            children: [
              // Pas de filtre « Client » : tout compte est client, ce serait la même liste que « Tous ».
              for (final r in [null, Role.restaurateur, Role.livreur, Role.admin]) ...[
                Puce(
                  libelle: r == null ? l.adminTousRoles : libelleRole(l, r),
                  active: r == _role,
                  onTap: () {
                    if (r == _role) return;
                    _role = r;
                    _charge = false;
                    _recharger();
                  },
                ),
                const SizedBox(width: Espace.e8),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _comptes.isEmpty ? '' : l.adminNombreComptes(_total),
                  style: texte(13, couleur: Couleurs.gris),
                ),
              ),
              FilledButton.icon(
                onPressed: _creer,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: Text(l.adminCreerCompte),
              ),
            ],
          ),
        ),
        Expanded(child: _liste(l, moi)),
      ],
    );
  }

  Widget _liste(AppLocalizations l, String? moi) {
    if (_comptes.isEmpty && _charge) return const SqueletteListe(nombre: 6, hauteur: 84);
    if (_comptes.isEmpty && _erreur != null) {
      return BlocErreur(message: messageErreur(l, _erreur!), onReessayer: _recharger);
    }
    if (_comptes.isEmpty) {
      return ListView(
        children: [VidePro(icone: Icons.group_outlined, titreVide: l.adminComptesVide, aide: l.adminComptesVideAide)],
      );
    }
    return RefreshIndicator(
      onRefresh: _recharger,
      child: ListView(
        padding: const EdgeInsets.all(Espace.e16),
        children: [
          for (final c in _comptes)
            _CarteCompte(
              compte: c,
              estMoi: c.id == moi,
              onStatut: () => _changerStatut(c),
              onRoles: () => _changerRoles(c, estMoi: c.id == moi),
              onModifier: () => _modifier(c),
              onSupprimer: () => _supprimer(c),
            ),
          if (_comptes.length < _total)
            Center(
              child: _charge
                  ? const Padding(padding: EdgeInsets.all(Espace.e8), child: CircularProgressIndicator())
                  : OutlinedButton(onPressed: _suite, child: Text(l.adminVoirPlus)),
            ),
        ],
      ),
    );
  }
}

class _CarteCompte extends StatelessWidget {
  const _CarteCompte({
    required this.compte,
    required this.estMoi,
    required this.onStatut,
    required this.onRoles,
    required this.onModifier,
    required this.onSupprimer,
  });
  final UtilisateurAdmin compte;
  final bool estMoi;
  final VoidCallback onStatut;
  final VoidCallback onRoles;
  final VoidCallback onModifier;
  final VoidCallback onSupprimer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final u = compte.utilisateur;
    final suspendu = compte.statut == StatutCompte.suspendu;
    return CartePro(
      fond: suspendu ? Couleurs.brume : Couleurs.blanc,
      enfant: Row(
        children: [
          Avatar(nom: u.nom),
          const SizedBox(width: Espace.e12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        estMoi ? '${u.nom} (${l.adminVous})' : u.nom,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texte(15, graisse: 700),
                      ),
                    ),
                    if (suspendu) ...[
                      const SizedBox(width: Espace.e8),
                      Etiquette(
                        libelle: l.adminCompteSuspendu,
                        fond: Couleurs.pimentClair,
                        couleur: Couleurs.pimentTexte,
                      ),
                    ],
                  ],
                ),
                Meta([for (final r in u.roles) libelleRole(l, r), ?u.telephone]),
                if (u.email != null) Text(u.email!, style: texte(13, couleur: Couleurs.gris)),
                Text(
                  l.adminInscritLe(DateFormat.yMMMd(l.localeName).format(compte.creeLe.toLocal())),
                  style: texte(12, couleur: Couleurs.gris),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: onRoles,
                icon: const Icon(Icons.badge_outlined, size: 18),
                label: Text(l.adminModifierRoles),
              ),
              if (!estMoi)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: suspendu ? Couleurs.indigo : Couleurs.pimentTexte),
                  onPressed: onStatut,
                  child: Text(suspendu ? l.adminReactiver : l.adminSuspendre),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l.adminModifierCompte,
                    onPressed: onModifier,
                    icon: const Icon(Icons.edit_outlined, size: 20, color: Couleurs.indigo),
                  ),
                  if (!estMoi)
                    IconButton(
                      tooltip: l.adminSupprimerCompte,
                      onPressed: onSupprimer,
                      icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Couleurs.pimentTexte),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Cases à cocher des rôles d'un compte. Le rôle client ne se retire jamais, et un admin ne peut pas
/// se retirer son propre rôle admin.
class _DialogueRoles extends StatefulWidget {
  const _DialogueRoles({required this.compte, required this.estMoi});
  final UtilisateurAdmin compte;
  final bool estMoi;

  @override
  State<_DialogueRoles> createState() => _EtatDialogueRoles();
}

class _EtatDialogueRoles extends State<_DialogueRoles> {
  late final Set<Role> _roles = {Role.client, ...widget.compte.utilisateur.roles};

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final aides = {
      Role.client: l.adminRoleAideClient,
      Role.restaurateur: l.adminRoleAideRestaurateur,
      Role.livreur: l.adminRoleAideLivreur,
      Role.admin: l.adminRoleAideAdmin,
    };
    return AlertDialog(
      title: Text(l.adminRolesDe(widget.compte.utilisateur.nom)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final r in Role.values)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _roles.contains(r),
                title: Text(libelleRole(l, r), style: texte(15, graisse: 600)),
                subtitle: Text(
                  widget.estMoi && r == Role.admin ? l.adminRoleAdminSoiMeme : aides[r]!,
                  style: texte(13, couleur: Couleurs.gris),
                ),
                onChanged: r == Role.client || (widget.estMoi && r == Role.admin)
                    ? null
                    : (v) => setState(() => v == true ? _roles.add(r) : _roles.remove(r)),
              ),
            const SizedBox(height: Espace.e8),
            Text(l.adminRolesEffet, style: texte(12, couleur: Couleurs.gris)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.actionAnnuler)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(Role.values.where(_roles.contains).toList()),
          child: Text(l.actionEnregistrer),
        ),
      ],
    );
  }
}

/// Création d'un compte, ou modification du nom, des contacts et de la langue de [compte].
/// Le dialogue enregistre lui-même : une erreur (numéro déjà pris) s'affiche sans perdre la saisie.
class _DialogueCompte extends ConsumerStatefulWidget {
  const _DialogueCompte({this.compte});
  final UtilisateurAdmin? compte;

  @override
  ConsumerState<_DialogueCompte> createState() => _EtatDialogueCompte();
}

class _EtatDialogueCompte extends ConsumerState<_DialogueCompte> {
  late final _nom = TextEditingController(text: widget.compte?.utilisateur.nom);
  late final _tel = TextEditingController(text: widget.compte?.utilisateur.telephone?.replaceFirst('+237', ''));
  late final _email = TextEditingController(text: widget.compte?.utilisateur.email);
  final _motDePasse = TextEditingController();
  late Langue _langue = widget.compte?.utilisateur.langue ?? Langue.fr;
  final _roles = {Role.client};
  bool _envoi = false;
  String? _erreur;

  bool get _creation => widget.compte == null;
  bool get _admin => (widget.compte?.utilisateur.roles ?? _roles).contains(Role.admin);

  @override
  void dispose() {
    for (final c in [_nom, _tel, _email, _motDePasse]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Premier problème de la saisie, ou `null`.
  String? _probleme(AppLocalizations l) {
    final tel = _tel.text.trim();
    final email = _email.text.trim();
    if (_nom.text.trim().isEmpty) return l.adminCompteNomRequis;
    if (tel.isNotEmpty && normaliserTelephone(tel) == null) return l.erreurTelephoneFormat;
    if (email.isNotEmpty && !emailPlausible(email)) return l.erreurEmailFormat;
    if (_admin && email.isEmpty) return l.adminCompteAdminEmail;
    if (tel.isEmpty && email.isEmpty) return l.adminCompteContactRequis;
    if (_creation && _admin && _motDePasse.text.length < 8) return l.erreurMotDePasseCourt;
    return null;
  }

  Future<void> _enregistrer() async {
    final l = AppLocalizations.of(context);
    final probleme = _probleme(l);
    setState(() => _erreur = probleme);
    if (probleme != null) return;
    final api = ref.read(apiProvider);
    final telephone = normaliserTelephone(_tel.text);
    final email = _email.text.trim().isEmpty ? null : _email.text.trim().toLowerCase();
    setState(() => _envoi = true);
    try {
      final n = _creation
          ? await api.creerUtilisateurAdmin(
              nom: _nom.text.trim(),
              roles: Role.values.where(_roles.contains).toList(),
              langue: _langue,
              telephone: telephone,
              email: email,
              motDePasse: _admin ? _motDePasse.text : null,
            )
          : await api.modifierUtilisateurAdmin(
              widget.compte!.id,
              nom: _nom.text.trim(),
              langue: _langue,
              telephone: telephone,
              email: email,
            );
      if (mounted) Navigator.of(context).pop(n);
    } catch (e) {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = messageErreur(l, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const ecart = SizedBox(height: Espace.e12);
    return AlertDialog(
      title: Text(_creation ? l.adminCreerCompte : l.adminModifierCompte),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Espace.e4),
              TextField(
                controller: _nom,
                textCapitalization: TextCapitalization.words,
                maxLength: 100,
                decoration: InputDecoration(labelText: l.champNom, counterText: ''),
              ),
              ecart,
              TextField(
                controller: _tel,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: l.profilTelephone,
                  prefixText: '+237 ',
                  hintText: '6XX XX XX XX',
                ),
              ),
              ecart,
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(labelText: l.champEmail),
              ),
              ecart,
              Text(l.langue, style: texte(13, couleur: Couleurs.gris)),
              const SizedBox(height: Espace.e4),
              Wrap(
                spacing: Espace.e8,
                children: [
                  for (final (v, nom) in const [(Langue.fr, 'Français'), (Langue.en, 'English')])
                    Puce(libelle: nom, active: _langue == v, onTap: () => setState(() => _langue = v)),
                ],
              ),
              if (_creation) ...[
                ecart,
                Text(l.adminModifierRoles, style: texte(13, couleur: Couleurs.gris)),
                const SizedBox(height: Espace.e4),
                Wrap(
                  spacing: Espace.e8,
                  runSpacing: Espace.e8,
                  children: [
                    for (final r in Role.values)
                      Puce(
                        libelle: libelleRole(l, r),
                        active: _roles.contains(r),
                        // Tout compte est client : ce rôle reste coché.
                        onTap: r == Role.client
                            ? null
                            : () => setState(() => _roles.contains(r) ? _roles.remove(r) : _roles.add(r)),
                      ),
                  ],
                ),
                if (_admin) ...[
                  ecart,
                  TextField(
                    controller: _motDePasse,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l.champMotDePasse),
                  ),
                ],
              ],
              ecart,
              Text(
                !_creation
                    ? l.adminCompteModifierAide
                    : _admin
                    ? l.adminCompteAideAdmin
                    : l.adminCompteAide,
                style: texte(12, couleur: Couleurs.gris),
              ),
              if (_erreur != null) ...[ecart, MessageErreurFormulaire(_erreur!)],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _envoi ? null : () => Navigator.of(context).pop(), child: Text(l.actionAnnuler)),
        FilledButton(
          onPressed: _envoi ? null : _enregistrer,
          child: Text(_creation ? l.adminCreerCompte : l.actionEnregistrer),
        ),
      ],
    );
  }
}
