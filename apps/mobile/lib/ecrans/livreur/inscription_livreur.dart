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
import '../auth/cadre_auth.dart' show MessageErreurFormulaire, normaliserTelephone;
import '../restaurateur/inscription_restaurant.dart' show BandeauStatut;
import '../restaurateur/livreurs.dart' show libelleMoyen;
import 'courses.dart' show monProfilLivreurProvider;

/// Porte de l'espace livreur : sans profil livreur, on le complète d'abord ; sinon l'espace s'ouvre,
/// avec un bandeau tant que le profil n'est pas validé par l'équipe.
class PorteLivreur extends ConsumerWidget {
  const PorteLivreur({super.key, required this.construire});
  final Widget Function(Widget? bandeau) construire;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final profil = ref.watch(monProfilLivreurProvider);
    if (profil.hasError && profil.error is ErreurApi && (profil.error as ErreurApi).code == 'LIVREUR_INTROUVABLE') {
      return const EcranDevenirLivreur(dansEspace: true);
    }
    if (profil.isLoading && !profil.hasValue) {
      return const Scaffold(
        backgroundColor: Couleurs.blanc,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final p = profil.value;
    final bandeau = switch (p?.statut) {
      StatutLivreur.enAttente => BandeauStatut(message: l.livreurBandeauEnAttente, couleur: Couleurs.safranClair),
      StatutLivreur.refuse => BandeauStatut(message: l.livreurBandeauRefuse, couleur: Couleurs.pimentClair),
      StatutLivreur.suspendu => BandeauStatut(message: l.livreurBandeauSuspendu, couleur: Couleurs.pimentClair),
      _ => null,
    };
    return construire(bandeau);
  }
}

/// Devenir livreur : profil en attente de validation par l'équipe.
/// [dansEspace] : le compte a déjà le rôle livreur (donné par l'admin) mais pas encore de profil.
class EcranDevenirLivreur extends ConsumerStatefulWidget {
  const EcranDevenirLivreur({super.key, this.dansEspace = false});
  final bool dansEspace;

  @override
  ConsumerState<EcranDevenirLivreur> createState() => _EtatDevenirLivreur();
}

class _EtatDevenirLivreur extends ConsumerState<EcranDevenirLivreur> {
  late final _nom = TextEditingController(text: ref.read(sessionProvider).utilisateur?.nom);
  late final _tel = TextEditingController(
    text: ref.read(sessionProvider).utilisateur?.telephone?.replaceFirst('+237', ''),
  );
  var _moyen = MoyenLivreur.moto;
  bool _enCours = false;
  bool _tente = false;
  String? _erreur;

  @override
  void dispose() {
    _nom.dispose();
    _tel.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    final l = AppLocalizations.of(context);
    setState(() => _tente = true);
    final tel = normaliserTelephone(_tel.text);
    if (_nom.text.trim().length < 2 || tel == null) return;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    final saisie = InscriptionLivreur(nom: _nom.text.trim(), telephone: tel, moyen: _moyen);
    try {
      if (widget.dansEspace) {
        await ref.read(apiProvider).inscrireLivreur(saisie);
        ref.invalidate(monProfilLivreurProvider);
      } else {
        await ref.read(sessionProvider.notifier).devenirLivreur(saisie);
        if (mounted) context.go('/livreur/courses');
      }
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
      body: Column(
        children: [
          EnTeteSimple(
            intitule: l.livreurDevenirTitre,
            onRetour: () {
              final u = ref.read(sessionProvider).utilisateur;
              if (context.canPop()) {
                context.pop();
              } else if (widget.dansEspace && (u?.roles.length ?? 0) <= 1) {
                ref.read(sessionProvider.notifier).deconnecter();
              } else {
                context.go(widget.dansEspace ? '/client/accueil' : '/client/profil');
              }
            },
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Espace.e16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.livreurDevenirAide, style: texte(15, couleur: Couleurs.gris)),
                      const SizedBox(height: Espace.e20),
                      TextField(
                        controller: _nom,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: l.champNom,
                          errorText: _tente && _nom.text.trim().length < 2 ? l.erreurNomRequis : null,
                        ),
                      ),
                      const SizedBox(height: Espace.e12),
                      TextField(
                        controller: _tel,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: l.profilTelephone,
                          prefixText: '+237 ',
                          errorText: _tente && normaliserTelephone(_tel.text) == null ? l.erreurTelephoneFormat : null,
                        ),
                      ),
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
                      const SizedBox(height: Espace.e20),
                      if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
                      FilledButton(onPressed: _enCours ? null : _valider, child: Text(l.livreurActionEnvoyer)),
                    ],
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

/// Un compte a-t-il déjà un rôle donné ?
bool aLeRole(Utilisateur? u, Role r) => u?.roles.contains(r) ?? false;
