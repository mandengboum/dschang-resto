import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/api_dschang.dart';
import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/champ_quartier.dart';
import '../../ui/composants.dart';
import '../livreur/champs_livreur.dart';
import '../regles.dart';
import 'bouton_google.dart';
import 'cadre_auth.dart';

/// Création de compte : client, restaurateur ou livreur, par code reçu par e-mail ou avec Google.
/// Les champs demandés dépendent du rôle. Les comptes admin ne se créent pas ici.
class EcranInscription extends ConsumerStatefulWidget {
  const EcranInscription({super.key, this.roleInitial});
  final Role? roleInitial;

  @override
  ConsumerState<EcranInscription> createState() => _EtatInscription();
}

class _EtatInscription extends ConsumerState<EcranInscription> {
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _tel = TextEditingController();
  final _code = TextEditingController();
  final _adresse = TextEditingController();
  final _livreur = DonneesLivreur();
  late Role _role = widget.roleInitial == Role.admin ? Role.client : (widget.roleInitial ?? Role.client);
  String? _quartier;
  bool _enCours = false;
  bool _tente = false;
  bool _codeEnvoye = false;
  bool _accord = false;
  String? _erreur;
  String? _info;

  @override
  void dispose() {
    for (final c in [_nom, _email, _tel, _code, _adresse]) {
      c.dispose();
    }
    _livreur.dispose();
    super.dispose();
  }

  String? _erreurNom(AppLocalizations l) => _nom.text.trim().length < 2 ? l.erreurNomRequis : null;
  String? _erreurEmail(AppLocalizations l) => emailPlausible(_email.text) ? null : l.erreurEmailFormat;
  String? _erreurTel(AppLocalizations l) {
    if (_tel.text.trim().isEmpty) return _role == Role.livreur ? l.erreurTelephoneRequis : null;
    return normaliserTelephone(_tel.text) == null ? l.erreurTelephoneFormat : null;
  }

  /// Champs propres au rôle, vérifiés avant l'envoi du code comme avant Google.
  bool _roleValide(AppLocalizations l) => switch (_role) {
    Role.livreur => _livreur.valide(l),
    Role.client => _quartier == null || quartierValide(_quartier),
    _ => true,
  };

  String? get _telephone => _tel.text.trim().isEmpty ? null : normaliserTelephone(_tel.text);

  Future<void> _executer(Future<void> Function() f) async {
    final l = AppLocalizations.of(context);
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// Étape 1 : vérifie le formulaire et envoie le code à l'adresse e-mail.
  void _envoyerCode() {
    final l = AppLocalizations.of(context);
    setState(() => _tente = true);
    if ([_erreurNom(l), _erreurEmail(l), _erreurTel(l)].any((e) => e != null) || !_roleValide(l)) {
      setState(() => _erreur = l.inscriptionFormulaireIncomplet);
      return;
    }
    if (!_accord) {
      setState(() => _erreur = l.accordManquant);
      return;
    }
    _executer(() async {
      await ref.read(sessionProvider.notifier).demanderCodeEmail(_email.text.trim());
      if (!mounted) return;
      setState(() {
        _codeEnvoye = true;
        // Sans serveur, aucun message ne part : le code est rempli au lieu d'annoncer un envoi.
        if (modeDemo) _code.text = codeSansServeur;
        _info = modeDemo ? l.connexionCodeRempli : l.connexionCodeEmailEnvoye(_email.text.trim());
      });
    });
  }

  /// Ce qui se fait une fois le compte ouvert : quartier du client, profil du livreur.
  Future<void> Function(ApiDschang api)? _completer({required String nom}) {
    switch (_role) {
      case Role.client:
        if (_quartier == null && _adresse.text.trim().isEmpty) return null;
        return (api) async {
          await api.modifierProfil(
            quartier: _quartier,
            adresse: _adresse.text.trim().isEmpty ? null : _adresse.text.trim(),
          );
        };
      case Role.livreur:
        return (api) async {
          final n = nom.isNotEmpty ? nom : (await api.lireProfil()).nom;
          final saisie = await _livreur.construire(api, nom: n, telephone: _telephone!);
          await api.inscrireLivreur(saisie);
        };
      case Role.restaurateur || Role.admin:
        return null;
    }
  }

  /// Étape 2 : le code reçu crée le compte.
  void _creer() {
    final l = AppLocalizations.of(context);
    if (_code.text.trim().length != 6) {
      setState(() => _erreur = l.erreurCodeInvalide);
      return;
    }
    final nom = _nom.text.trim();
    _executer(
      () => ref
          .read(sessionProvider.notifier)
          .creerCompte(
            role: _role,
            email: _email.text.trim(),
            code: _code.text.trim(),
            nom: nom,
            telephone: _telephone,
            completer: _completer(nom: nom),
          ),
    );
  }

  /// Google : le nom et l'e-mail viennent du compte Google ; les champs du rôle restent à remplir.
  Future<void> _google(String jeton) async {
    final l = AppLocalizations.of(context);
    setState(() => _tente = true);
    final telOk = _erreurTel(l) == null;
    if (!telOk || !_roleValide(l)) {
      setState(() => _erreur = l.inscriptionGoogleCompleter);
      return;
    }
    if (!_accord) {
      setState(() => _erreur = l.accordManquant);
      return;
    }
    final nom = _nom.text.trim();
    await _executer(
      () => ref
          .read(sessionProvider.notifier)
          .creerCompte(
            role: _role,
            jetonGoogle: jeton,
            telephone: _telephone,
            completer: _completer(nom: nom),
          ),
    );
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
    void maj(String _) => _tente ? setState(() {}) : null;
    final cat = ref.watch(categoriesProvider);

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
                      onTap: _codeEnvoye ? null : () => setState(() => _role = t.$1),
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
              enabled: !_codeEnvoye,
              autofillHints: const [AutofillHints.name],
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              onChanged: maj,
              decoration: InputDecoration(labelText: l.champNom, errorText: si(_erreurNom)),
            ),
            const SizedBox(height: Espace.e12),
            TextField(
              controller: _email,
              enabled: !_codeEnvoye,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              onChanged: maj,
              decoration: InputDecoration(
                labelText: l.champEmail,
                helperText: l.inscriptionEmailAide,
                errorText: si(_erreurEmail),
              ),
            ),
            const SizedBox(height: Espace.e12),
            TextField(
              controller: _tel,
              enabled: !_codeEnvoye,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              onChanged: maj,
              decoration: InputDecoration(
                labelText: _role == Role.livreur ? l.profilTelephone : l.champTelephoneFacultatif,
                prefixText: '+237 ',
                hintText: '6XX XX XX XX',
                errorText: si(_erreurTel),
              ),
            ),
            if (_role == Role.client) ...[
              const SizedBox(height: Espace.e12),
              cat.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const SizedBox.shrink(),
                data: (c) => ChampQuartier(
                  quartiers: c.quartiers,
                  valeur: _quartier,
                  libelle: l.inscriptionQuartierFacultatif,
                  tente: _tente,
                  obligatoire: false,
                  actif: !_codeEnvoye,
                  onChanged: (v) => setState(() => _quartier = v),
                ),
              ),
              const SizedBox(height: Espace.e12),
              TextField(
                controller: _adresse,
                enabled: !_codeEnvoye,
                decoration: InputDecoration(
                  labelText: l.inscriptionAdresseFacultative,
                  hintText: l.restoChampAdresseExemple,
                ),
              ),
            ],
            if (_role == Role.livreur)
              IgnorePointer(
                ignoring: _codeEnvoye,
                child: ChampsLivreur(donnees: _livreur, tente: _tente),
              ),
            const SizedBox(height: Espace.e16),
            _NoteEtape(
              texte: switch (_role) {
                Role.restaurateur => l.inscriptionRestaurateurSuite,
                Role.livreur => l.inscriptionLivreurSuite,
                _ => l.inscriptionClientSuite,
              },
            ),
            const SizedBox(height: Espace.e8),
            CasesAccord(actif: !_codeEnvoye, onChange: (v) => setState(() => _accord = v)),
            const SizedBox(height: Espace.e16),
            if (_codeEnvoye) ...[
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: 6,
                decoration: InputDecoration(labelText: l.champCodeEmail, counterText: ''),
                onSubmitted: (_) => _creer(),
              ),
              const SizedBox(height: Espace.e8),
            ],
            if (_info != null && _codeEnvoye) ...[
              Text(_info!, style: texte(14, couleur: Couleurs.feuilleTexte, graisse: 500)),
              const SizedBox(height: Espace.e12),
            ],
            if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
            FilledButton(
              onPressed: _enCours ? null : (_codeEnvoye ? _creer : _envoyerCode),
              child: _enCours
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
                  : Text(_codeEnvoye ? l.actionCreerMonCompte : l.actionRecevoirMonCode),
            ),
            if (_codeEnvoye)
              TextButton(
                onPressed: _enCours
                    ? null
                    : () => setState(() {
                        _codeEnvoye = false;
                        _code.clear();
                        _info = null;
                      }),
                child: Text(l.actionModifierInformations),
              )
            else ...[
              const SeparateurOu(),
              BoutonGoogle(
                actif: !_enCours,
                onJeton: _google,
                onErreur: (e) => setState(() => _erreur = messageErreur(l, e)),
              ),
            ],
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
  final VoidCallback? onTap;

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
