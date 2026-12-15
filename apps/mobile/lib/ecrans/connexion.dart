import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api/erreur_api.dart';
import '../api/modeles.dart';
import '../etat/fournisseurs.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/composants.dart';

/// Connexion provisoire (e-mail et mot de passe, plus le mode démo).
/// L'écran définitif suivra sa maquette quand elle sera validée.
class EcranConnexion extends ConsumerStatefulWidget {
  const EcranConnexion({super.key});

  @override
  ConsumerState<EcranConnexion> createState() => _EtatConnexion();
}

class _EtatConnexion extends ConsumerState<EcranConnexion> {
  final _email = TextEditingController();
  final _mdp = TextEditingController();
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _email.dispose();
    _mdp.dispose();
    super.dispose();
  }

  Future<void> _executer(Future<void> Function() f) async {
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = ref.read(sessionProvider.notifier);
    final roles = {
      Role.client: l.roleClient,
      Role.restaurateur: l.roleRestaurateur,
      Role.livreur: l.roleLivreur,
      Role.admin: l.roleAdmin,
    };

    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            height: 236,
            color: Couleurs.indigo,
            child: Stack(
              children: [
                const Positioned.fill(child: MotifNdop()),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Align(alignment: Alignment.centerRight, child: BasculeLangue()),
                        const Spacer(),
                        Text(l.nomApp, style: titre(Typo.display, couleur: Couleurs.blanc, espacement: -1)),
                        const SizedBox(height: Espace.e8),
                        Text(l.connexionSousTitre, style: texte(15, couleur: texteSurIndigo)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Espace.e16),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.connexionTitre, style: titre(Typo.section)),
                  const SizedBox(height: Espace.e16),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: InputDecoration(labelText: l.champEmail),
                  ),
                  const SizedBox(height: Espace.e12),
                  TextField(
                    controller: _mdp,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(labelText: l.champMotDePasse),
                    onSubmitted: (_) => _executer(() => session.connecter(_email.text.trim(), _mdp.text)),
                  ),
                  if (_erreur != null) ...[
                    const SizedBox(height: Espace.e12),
                    Text(_erreur!, style: texte(13, graisse: 500, couleur: Couleurs.pimentTexte)),
                  ],
                  const SizedBox(height: Espace.e16),
                  FilledButton(
                    onPressed: _enCours
                        ? null
                        : () => _executer(() => session.connecter(_email.text.trim(), _mdp.text)),
                    child: Text(l.actionSeConnecter),
                  ),
                  if (modeDemo) ...[
                    const SizedBox(height: Espace.e32),
                    Text(l.modeDemo, style: titre(Typo.sousTitre, graisse: 600)),
                    const SizedBox(height: Espace.e4),
                    Text(l.modeDemoAide, style: texte(13, couleur: Couleurs.gris)),
                    const SizedBox(height: Espace.e12),
                    Wrap(
                      spacing: Espace.e8,
                      runSpacing: Espace.e8,
                      children: [
                        for (final e in roles.entries)
                          Puce(
                            libelle: e.value,
                            active: e.key == Role.client,
                            onTap: _enCours ? null : () => _executer(() => session.connecterDemo(e.key)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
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
