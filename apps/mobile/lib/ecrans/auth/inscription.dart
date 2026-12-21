import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../restaurateur/livreurs.dart' show libelleMoyen;
import 'cadre_auth.dart';

/// Création de compte : client, restaurateur ou livreur. Les comptes admin ne se créent pas ici.
class EcranInscription extends ConsumerStatefulWidget {
  const EcranInscription({super.key, this.roleInitial});
  final Role? roleInitial;

  @override
  ConsumerState<EcranInscription> createState() => _EtatInscription();
}

class _EtatInscription extends ConsumerState<EcranInscription> {
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _mdp = TextEditingController();
  final _tel = TextEditingController();
  late Role _role = widget.roleInitial == Role.admin ? Role.client : (widget.roleInitial ?? Role.client);
  MoyenLivreur _moyen = MoyenLivreur.moto;
  bool _enCours = false;
  bool _tente = false;
  bool _voirMdp = false;
  String? _erreur;

  @override
  void dispose() {
    for (final c in [_nom, _email, _mdp, _tel]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _erreurNom(AppLocalizations l) => _nom.text.trim().length < 2 ? l.erreurNomRequis : null;
  String? _erreurEmail(AppLocalizations l) => emailPlausible(_email.text) ? null : l.erreurEmailFormat;
  String? _erreurMdp(AppLocalizations l) => _mdp.text.length < 8 ? l.erreurMotDePasseCourt : null;
  String? _erreurTel(AppLocalizations l) {
    if (_tel.text.trim().isEmpty) return _role == Role.livreur ? l.erreurTelephoneRequis : null;
    return normaliserTelephone(_tel.text) == null ? l.erreurTelephoneFormat : null;
  }

  Future<void> _creer() async {
    final l = AppLocalizations.of(context);
    setState(() => _tente = true);
    if ([_erreurNom(l), _erreurEmail(l), _erreurMdp(l), _erreurTel(l)].any((e) => e != null)) return;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .inscrire(
            role: _role,
            nom: _nom.text.trim(),
            email: _email.text.trim(),
            motDePasse: _mdp.text,
            telephone: _tel.text.trim().isEmpty ? null : normaliserTelephone(_tel.text),
            moyen: _role == Role.livreur ? _moyen : null,
          );
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final types = [
      (Role.client, Icons.restaurant_menu_rounded, l.roleClient, l.inscriptionClientAide),
      (Role.restaurateur, Icons.storefront_outlined, l.roleRestaurateur, l.inscriptionRestaurateurAide),
      (Role.livreur, Icons.two_wheeler_outlined, l.roleLivreur, l.inscriptionLivreurAide),
    ];
    String? si(String? Function(AppLocalizations) f) => _tente ? f(l) : null;

    return CadreAuth(
      formulaire: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.inscriptionTitre, style: titre(Typo.titreEcran, espacement: -0.5)),
            const SizedBox(height: Espace.e4),
            Text(l.inscriptionJeSuis, style: texte(14, couleur: Couleurs.gris)),
            const SizedBox(height: Espace.e16),
            LayoutBuilder(
              builder: (context, c) {
                final enLigne = c.maxWidth >= 360;
                final cartes = [
                  for (final t in types)
                    _CarteType(
                      enLigne: enLigne,
                      icone: t.$2,
                      titre: t.$3,
                      aide: t.$4,
                      choisi: _role == t.$1,
                      onTap: () => setState(() => _role = t.$1),
                    ),
                ];
                return enLigne
                    ? IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < cartes.length; i++) ...[
                              if (i > 0) const SizedBox(width: Espace.e8),
                              Expanded(child: cartes[i]),
                            ],
                          ],
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final carte in cartes)
                            Padding(
                              padding: const EdgeInsets.only(bottom: Espace.e8),
                              child: carte,
                            ),
                        ],
                      );
              },
            ),
            const SizedBox(height: Espace.e20),
            TextField(
              controller: _nom,
              autofillHints: const [AutofillHints.name],
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              onChanged: (_) => _tente ? setState(() {}) : null,
              decoration: InputDecoration(labelText: l.champNom, errorText: si(_erreurNom)),
            ),
            const SizedBox(height: Espace.e12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              onChanged: (_) => _tente ? setState(() {}) : null,
              decoration: InputDecoration(labelText: l.champEmail, errorText: si(_erreurEmail)),
            ),
            const SizedBox(height: Espace.e12),
            TextField(
              controller: _mdp,
              obscureText: !_voirMdp,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              onChanged: (_) => _tente ? setState(() {}) : null,
              decoration: InputDecoration(
                labelText: l.champMotDePasse,
                helperText: l.aideMotDePasse,
                errorText: si(_erreurMdp),
                suffixIcon: IconButton(
                  tooltip: _voirMdp ? l.actionMasquer : l.actionAfficher,
                  icon: Icon(_voirMdp ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _voirMdp = !_voirMdp),
                ),
              ),
            ),
            const SizedBox(height: Espace.e12),
            TextField(
              controller: _tel,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              onChanged: (_) => _tente ? setState(() {}) : null,
              decoration: InputDecoration(
                labelText: _role == Role.livreur ? l.profilTelephone : l.champTelephoneFacultatif,
                prefixText: '+237 ',
                hintText: '6XX XX XX XX',
                errorText: si(_erreurTel),
              ),
            ),
            if (_role == Role.livreur) ...[
              const SizedBox(height: Espace.e16),
              Text(l.livreurMoyen, style: texte(14, graisse: 600)),
              const SizedBox(height: Espace.e8),
              Wrap(
                spacing: Espace.e8,
                runSpacing: Espace.e8,
                children: [
                  for (final m in MoyenLivreur.values)
                    Puce(
                      libelle: libelleMoyen(l, m.valeur),
                      active: m == _moyen,
                      onTap: () => setState(() => _moyen = m),
                    ),
                ],
              ),
            ],
            const SizedBox(height: Espace.e16),
            _NoteEtape(
              texte: switch (_role) {
                Role.restaurateur => l.inscriptionRestaurateurSuite,
                Role.livreur => l.inscriptionLivreurSuite,
                _ => l.inscriptionClientSuite,
              },
            ),
            const SizedBox(height: Espace.e16),
            if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
            FilledButton(
              onPressed: _enCours ? null : _creer,
              child: _enCours
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
                  : Text(l.actionCreerMonCompte),
            ),
            const SizedBox(height: Espace.e20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(l.inscriptionDejaUnCompte, style: texte(14, couleur: Couleurs.gris)),
                ),
                TextButton(
                  onPressed: () => context.go('/connexion'),
                  child: Text(l.actionSeConnecter, style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CarteType extends StatelessWidget {
  const _CarteType({
    required this.enLigne,
    required this.icone,
    required this.titre,
    required this.aide,
    required this.choisi,
    required this.onTap,
  });

  /// Trois cartes côte à côte (icône au-dessus) ; sinon empilées (icône à gauche).
  final bool enLigne;
  final IconData icone;
  final String titre;
  final String aide;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: choisi,
    button: true,
    child: Material(
      color: choisi ? Couleurs.indigoClair : Couleurs.blanc,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Rayons.carte),
        side: BorderSide(color: choisi ? Couleurs.indigo : Couleurs.ligne, width: choisi ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Rayons.carte),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Espace.e12),
          child: Flex(
            direction: enLigne ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: enLigne ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Icon(icone, color: choisi ? Couleurs.indigo : Couleurs.gris),
              const SizedBox(height: Espace.e8, width: Espace.e12),
              Flexible(
                fit: enLigne ? FlexFit.loose : FlexFit.tight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(titre, maxLines: 1, overflow: TextOverflow.ellipsis, style: _titre(choisi)),
                    const SizedBox(height: 2),
                    Text(aide, style: _aide),
                  ],
                ),
              ),
              if (!enLigne && choisi) const Icon(Icons.check_circle_rounded, color: Couleurs.indigo),
            ],
          ),
        ),
      ),
    ),
  );

  static TextStyle _titre(bool choisi) =>
      texteStyle(15, graisse: 700, couleur: choisi ? Couleurs.indigo : Couleurs.encre);
  static final _aide = texteStyle(12, couleur: Couleurs.gris);
}

class _NoteEtape extends StatelessWidget {
  const _NoteEtape({required this.texte});
  final String texte;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(Icons.info_outline_rounded, size: 18, color: Couleurs.gris),
      const SizedBox(width: Espace.e8),
      Expanded(
        child: Text(texte, style: texteStyle(13, couleur: Couleurs.gris)),
      ),
    ],
  );
}

/// Utilisé par le routeur : `?role=livreur` préselectionne le type de compte.
Role? roleDepuisParametre(String? valeur) =>
    Role.values.where((r) => r.valeur == valeur && r != Role.admin).firstOrNull;
