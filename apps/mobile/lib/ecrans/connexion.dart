import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/erreur_api.dart';
import '../api/modeles.dart';
import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/composants.dart';
import 'auth/cadre_auth.dart';

/// Connexion : e-mail et mot de passe, ou téléphone et code SMS (qui crée un compte client au
/// premier passage). Lien vers la création de compte, et mode démo sans serveur.
class EcranConnexion extends ConsumerStatefulWidget {
  const EcranConnexion({super.key});

  @override
  ConsumerState<EcranConnexion> createState() => _EtatConnexion();
}

enum _Mode { email, sms }

class _EtatConnexion extends ConsumerState<EcranConnexion> {
  final _email = TextEditingController();
  final _mdp = TextEditingController();
  final _tel = TextEditingController();
  final _code = TextEditingController();
  final _nom = TextEditingController();
  var _mode = _Mode.email;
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

  void _connecterEmail() {
    final l = AppLocalizations.of(context);
    if (!emailPlausible(_email.text) || _mdp.text.isEmpty) {
      setState(() => _erreur = l.erreurIdentifiantsVides);
      return;
    }
    _executer(() => ref.read(sessionProvider.notifier).connecter(_email.text.trim(), _mdp.text));
  }

  void _demanderCode() {
    final l = AppLocalizations.of(context);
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
        _info = modeDemo ? l.connexionCodeDemo : l.connexionCodeEnvoye(tel);
      });
    });
  }

  void _verifierCode() {
    final l = AppLocalizations.of(context);
    final tel = normaliserTelephone(_tel.text);
    final code = _code.text.trim();
    if (tel == null || code.length != 6) {
      setState(() => _erreur = l.erreurCodeInvalide);
      return;
    }
    if (_nomRequis && _nom.text.trim().isEmpty) {
      setState(() => _erreur = l.erreurNomRequis);
      return;
    }
    _executer(
      () => ref.read(sessionProvider.notifier).connecterSms(tel, code, nom: _nomRequis ? _nom.text.trim() : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = ref.read(sessionProvider.notifier);
    return CadreAuth(
      formulaire: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.connexionTitre, style: titre(Typo.titreEcran, espacement: -0.5)),
            const SizedBox(height: Espace.e4),
            Text(l.connexionAide, style: texte(14, couleur: Couleurs.gris)),
            const SizedBox(height: Espace.e20),
            SegmentedButton<_Mode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: _Mode.email,
                  icon: const Icon(Icons.mail_outline_rounded),
                  label: Text(l.champEmail),
                ),
                ButtonSegment(value: _Mode.sms, icon: const Icon(Icons.sms_outlined), label: Text(l.connexionParSms)),
              ],
              selected: {_mode},
              onSelectionChanged: (m) => setState(() {
                _mode = m.first;
                _erreur = null;
                _info = null;
              }),
            ),
            const SizedBox(height: Espace.e20),
            if (_mode == _Mode.email) ...[
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: l.champEmail),
              ),
              const SizedBox(height: Espace.e12),
              TextField(
                controller: _mdp,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(labelText: l.champMotDePasse),
                onSubmitted: (_) => _connecterEmail(),
              ),
              const SizedBox(height: Espace.e16),
              if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
              FilledButton(onPressed: _enCours ? null : _connecterEmail, child: Text(l.actionSeConnecter)),
            ] else ...[
              TextField(
                controller: _tel,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                enabled: !_codeEnvoye,
                decoration: InputDecoration(
                  labelText: l.profilTelephone,
                  prefixText: '+237 ',
                  hintText: '6XX XX XX XX',
                ),
                onSubmitted: (_) => _demanderCode(),
              ),
              if (_codeEnvoye) ...[
                const SizedBox(height: Espace.e12),
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: 6,
                  decoration: InputDecoration(labelText: l.champCodeSms, counterText: ''),
                  onSubmitted: (_) => _verifierCode(),
                ),
                if (_nomRequis) ...[
                  const SizedBox(height: Espace.e12),
                  Text(l.connexionPremiereFois, style: texte(14, couleur: Couleurs.gris)),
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
                FilledButton(onPressed: _enCours ? null : _demanderCode, child: Text(l.actionRecevoirCode))
              else ...[
                FilledButton(
                  onPressed: _enCours ? null : _verifierCode,
                  child: Text(_nomRequis ? l.actionCreerMonCompte : l.actionSeConnecter),
                ),
                const SizedBox(height: Espace.e8),
                TextButton(
                  onPressed: _enCours
                      ? null
                      : () => setState(() {
                          _codeEnvoye = false;
                          _nomRequis = false;
                          _code.clear();
                          _info = null;
                        }),
                  child: Text(l.actionChangerNumero),
                ),
              ],
            ],
            const SizedBox(height: Espace.e24),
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
                    Text(l.modeDemo, style: titre(Typo.sousTitre, graisse: 600)),
                    const SizedBox(height: Espace.e4),
                    Text(l.modeDemoAide, style: texte(13, couleur: Couleurs.encre)),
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
