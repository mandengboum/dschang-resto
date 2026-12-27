import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/erreur_api.dart';
import '../api/modeles.dart';
import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/composants.dart';
import 'auth/bouton_google.dart';
import 'auth/cadre_auth.dart';
import 'regles.dart';

/// Connexion. Par défaut : « Continuer avec Google » ou un code à 6 chiffres reçu par e-mail
/// (le compte client se crée au premier passage). Autres moyens : code par SMS, ou mot de passe
/// (compte administrateur et anciens comptes). Lien vers la création de compte, et mode démo.
class EcranConnexion extends ConsumerStatefulWidget {
  const EcranConnexion({super.key});

  @override
  ConsumerState<EcranConnexion> createState() => _EtatConnexion();
}

enum _Mode { codeEmail, sms, motDePasse }

class _EtatConnexion extends ConsumerState<EcranConnexion> {
  final _email = TextEditingController();
  final _mdp = TextEditingController();
  final _tel = TextEditingController();
  final _code = TextEditingController();
  final _nom = TextEditingController();
  var _mode = _Mode.codeEmail;
  bool _enCours = false;
  bool _codeEnvoye = false;
  bool _nomRequis = false;
  String? _erreur;
  String? _info;

  @override
  void dispose() {
    for (final c in [_email, _mdp, _tel, _code, _nom]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _executer(Future<void> Function() f) async {
    setState(() {
      _enCours = true;
      _erreur = null;
      _info = null;
    });
    try {
      await f();
    } on ErreurApi catch (e) {
      if (!mounted) return;
      if (e.code == 'NOM_REQUIS') {
        setState(() => _nomRequis = true);
      } else {
        setState(() => _erreur = messageErreur(AppLocalizations.of(context), e));
      }
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// Connexion qui crée le compte au premier passage : si le serveur demande l'accord aux conditions,
  /// le recueille puis relance [connecter] avec la version acceptée.
  Future<void> _connecterAvecAccord(Future<void> Function(String? conditionsVersion) connecter) => _executer(() async {
    try {
      await connecter(null);
    } on ErreurApi catch (e) {
      if (e.code != 'CONDITIONS_REQUISES' || !mounted) rethrow;
      if (await demanderAccord(context)) await connecter(versionConditions);
    }
  });

  void _changerMode(_Mode m) => setState(() {
    _mode = m;
    _codeEnvoye = false;
    _nomRequis = false;
    _code.clear();
    _erreur = null;
    _info = null;
  });

  void _connecterMotDePasse() {
    final l = AppLocalizations.of(context);
    if (!emailPlausible(_email.text) || _mdp.text.isEmpty) {
      setState(() => _erreur = l.erreurIdentifiantsVides);
      return;
    }
    _executer(() => ref.read(sessionProvider.notifier).connecter(_email.text.trim(), _mdp.text));
  }

  /// Sans serveur, aucun message ne part : le code est rempli au lieu d'annoncer un envoi.
  String _annoncerCode(String envoye) {
    if (!modeDemo) return envoye;
    _code.text = codeSansServeur;
    return AppLocalizations.of(context).connexionCodeRempli;
  }

  void _demanderCode() {
    final l = AppLocalizations.of(context);
    if (_mode == _Mode.codeEmail) {
      final email = _email.text.trim();
      if (!emailPlausible(email)) {
        setState(() => _erreur = l.erreurEmailFormat);
        return;
      }
      _executer(() async {
        await ref.read(sessionProvider.notifier).demanderCodeEmail(email);
        if (!mounted) return;
        setState(() {
          _codeEnvoye = true;
          _info = _annoncerCode(l.connexionCodeEmailEnvoye(email));
        });
      });
      return;
    }
    final tel = normaliserTelephone(_tel.text);
    if (tel == null) {
      setState(() => _erreur = l.erreurTelephoneFormat);
      return;
    }
    _executer(() async {
      await ref.read(apiProvider).demanderCodeSms(tel);
      if (!mounted) return;
      setState(() {
        _codeEnvoye = true;
        _info = _annoncerCode(l.connexionCodeEnvoye(tel));
      });
    });
  }

  void _verifierCode() {
    final l = AppLocalizations.of(context);
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _erreur = l.erreurCodeInvalide);
      return;
    }
    if (_nomRequis && _nom.text.trim().isEmpty) {
      setState(() => _erreur = l.erreurNomRequis);
      return;
    }
    final nom = _nomRequis ? _nom.text.trim() : null;
    final session = ref.read(sessionProvider.notifier);
    if (_mode == _Mode.codeEmail) {
      _connecterAvecAccord((v) => session.connecterCodeEmail(_email.text.trim(), code, nom: nom, conditionsVersion: v));
    } else {
      final tel = normaliserTelephone(_tel.text);
      if (tel == null) return;
      _connecterAvecAccord((v) => session.connecterSms(tel, code, nom: nom, conditionsVersion: v));
    }
  }

  Widget _champEmail(AppLocalizations l, {bool actif = true, ValueChanged<String>? valider}) => TextField(
    controller: _email,
    enabled: actif,
    keyboardType: TextInputType.emailAddress,
    autofillHints: const [AutofillHints.email],
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(labelText: l.champEmail, hintText: 'nom@exemple.cm'),
    onSubmitted: valider,
  );

  List<Widget> _formulaireCode(AppLocalizations l) => [
    if (_mode == _Mode.codeEmail)
      _champEmail(l, actif: !_codeEnvoye, valider: (_) => _demanderCode())
    else
      TextField(
        controller: _tel,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        enabled: !_codeEnvoye,
        decoration: InputDecoration(labelText: l.profilTelephone, prefixText: '+237 ', hintText: '6XX XX XX XX'),
        onSubmitted: (_) => _demanderCode(),
      ),
    if (_codeEnvoye) ...[
      const SizedBox(height: Espace.e12),
      TextField(
        controller: _code,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        maxLength: 6,
        decoration: InputDecoration(
          labelText: _mode == _Mode.codeEmail ? l.champCodeEmail : l.champCodeSms,
          counterText: '',
        ),
        onSubmitted: (_) => _verifierCode(),
      ),
      if (_nomRequis) ...[
        const SizedBox(height: Espace.e12),
        Text(
          _mode == _Mode.codeEmail ? l.connexionPremiereFoisEmail : l.connexionPremiereFois,
          style: texte(14, couleur: Couleurs.gris),
        ),
        const SizedBox(height: Espace.e8),
        TextField(
          controller: _nom,
          autofillHints: const [AutofillHints.name],
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: l.champNom),
          onSubmitted: (_) => _verifierCode(),
        ),
      ],
    ],
    const SizedBox(height: Espace.e16),
    if (_info != null) ...[
      Text(_info!, style: texte(14, couleur: Couleurs.feuilleTexte, graisse: 500)),
      const SizedBox(height: Espace.e12),
    ],
    if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
    if (!_codeEnvoye)
      FilledButton(
        onPressed: _enCours ? null : _demanderCode,
        child: Text(_mode == _Mode.codeEmail ? l.actionRecevoirMonCode : l.actionRecevoirCode),
      )
    else ...[
      FilledButton(
        onPressed: _enCours ? null : _verifierCode,
        child: Text(_nomRequis ? l.actionCreerMonCompte : l.actionSeConnecter),
      ),
      const SizedBox(height: Espace.e8),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(onPressed: _enCours ? null : _demanderCode, child: Text(l.actionRenvoyerCode)),
          TextButton(
            onPressed: _enCours ? null : () => _changerMode(_mode),
            child: Text(_mode == _Mode.codeEmail ? l.actionChangerEmail : l.actionChangerNumero),
          ),
        ],
      ),
    ],
  ];

  List<Widget> _formulaireMotDePasse(AppLocalizations l) => [
    Text(l.connexionMotDePasseAide, style: texte(13, couleur: Couleurs.gris)),
    const SizedBox(height: Espace.e12),
    _champEmail(l),
    const SizedBox(height: Espace.e12),
    TextField(
      controller: _mdp,
      obscureText: true,
      autofillHints: const [AutofillHints.password],
      decoration: InputDecoration(labelText: l.champMotDePasse),
      onSubmitted: (_) => _connecterMotDePasse(),
    ),
    const SizedBox(height: Espace.e16),
    if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
    FilledButton(onPressed: _enCours ? null : _connecterMotDePasse, child: Text(l.actionSeConnecter)),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = ref.read(sessionProvider.notifier);
    final autres = [
      if (_mode != _Mode.codeEmail) (_Mode.codeEmail, Icons.mail_outline_rounded, l.connexionParEmail),
      if (_mode != _Mode.sms) (_Mode.sms, Icons.sms_outlined, l.connexionParSms),
      if (_mode != _Mode.motDePasse) (_Mode.motDePasse, Icons.key_outlined, l.connexionParMotDePasse),
    ];
    return CadreAuth(
      formulaire: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.connexionTitre, style: titre(Typo.titreEcran, espacement: -0.5)),
            const SizedBox(height: Espace.e4),
            Text(l.connexionAide, style: texte(14, couleur: Couleurs.gris)),
            const SizedBox(height: Espace.e20),
            BoutonGoogle(
              actif: !_enCours,
              onJeton: (j) => _connecterAvecAccord((v) => session.connecterGoogle(j, conditionsVersion: v)),
              onErreur: (e) => setState(() => _erreur = messageErreur(l, e)),
            ),
            const SeparateurOu(),
            if (_mode == _Mode.motDePasse) ..._formulaireMotDePasse(l) else ..._formulaireCode(l),
            const SizedBox(height: Espace.e12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: Espace.e4,
              children: [
                for (final a in autres)
                  TextButton.icon(
                    onPressed: _enCours ? null : () => _changerMode(a.$1),
                    icon: Icon(a.$2, size: 18),
                    label: Text(a.$3),
                  ),
              ],
            ),
            const SizedBox(height: Espace.e12),
            const Divider(height: 1),
            const SizedBox(height: Espace.e20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(l.connexionPasDeCompte, style: texte(14, couleur: Couleurs.gris)),
                ),
                TextButton(
                  onPressed: () => context.go('/inscription'),
                  child: Text(l.actionCreerUnCompte, style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(onPressed: () => context.push('/aide'), child: Text(l.aideTitre)),
                TextButton(onPressed: () => context.push('/a-propos'), child: Text(l.aProposTitre)),
                TextButton(onPressed: () => context.push('/conditions'), child: Text(l.reglesConditions)),
                TextButton(onPressed: () => context.push('/confidentialite'), child: Text(l.reglesConfidentialite)),
              ],
            ),
            if (modeDemo) ...[
              const SizedBox(height: Espace.e24),
              Container(
                padding: const EdgeInsets.all(Espace.e16),
                decoration: BoxDecoration(
                  color: Couleurs.safranClair,
                  borderRadius: BorderRadius.circular(Rayons.carte),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.accesRapide, style: titre(Typo.sousTitre, graisse: 600)),
                    const SizedBox(height: Espace.e4),
                    Text(l.accesRapideAide, style: texte(13, couleur: Couleurs.encre)),
                    const SizedBox(height: Espace.e12),
                    Wrap(
                      spacing: Espace.e8,
                      runSpacing: Espace.e8,
                      children: [
                        for (final r in Role.values)
                          Puce(
                            libelle: switch (r) {
                              Role.client => l.roleClient,
                              Role.restaurateur => l.roleRestaurateur,
                              Role.livreur => l.roleLivreur,
                              Role.admin => l.roleAdmin,
                            },
                            active: r == Role.client,
                            onTap: _enCours ? null : () => _executer(() => session.connecterDemo(r)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pilule « FR » / « EN » qui bascule la langue de l'interface.
class BasculeLangue extends ConsumerWidget {
  const BasculeLangue({super.key, this.surFondClair = false});
  final bool surFondClair;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(langueProvider).languageCode;
    final l = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l.langue,
      child: Material(
        color: surFondClair ? Couleurs.brume : Couleurs.blanc.withValues(alpha: 0.14),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => ref.read(langueProvider.notifier).basculer(),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
            child: Text(
              code.toUpperCase(),
              style: texte(12, graisse: 700, couleur: surFondClair ? Couleurs.indigo : Couleurs.blanc),
            ),
          ),
        ),
      ),
    );
  }
}
