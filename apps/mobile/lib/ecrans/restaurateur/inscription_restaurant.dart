import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../auth/cadre_auth.dart' show MessageErreurFormulaire, normaliserTelephone;
import '../pro/commun_pro.dart';
import 'etat_restaurateur.dart';

/// Porte de l'espace restaurateur : sans restaurant, on l'inscrit d'abord ; sinon l'espace s'ouvre,
/// avec un bandeau tant que le restaurant n'est pas validé.
class PorteRestaurateur extends ConsumerWidget {
  const PorteRestaurateur({super.key, required this.construire});

  /// Construit l'espace, avec le bandeau de statut à afficher (ou `null`).
  final Widget Function(Widget? bandeau) construire;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final mes = ref.watch(mesRestaurantsProvider);
    return mes.when(
      loading: () => const Scaffold(
        backgroundColor: Couleurs.blanc,
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: Couleurs.blanc,
        body: SafeArea(
          child: BlocErreur(message: messageErreur(l, e), onReessayer: () => ref.invalidate(mesRestaurantsProvider)),
        ),
      ),
      data: (liste) {
        if (liste.isEmpty) return const EcranInscriptionRestaurant();
        final r = restaurantPrincipal(liste);
        final bandeau = switch (r.statut) {
          StatutRestaurant.enAttente => BandeauStatut(
            message: l.restoBandeauEnAttente(r.nom),
            couleur: Couleurs.safranClair,
          ),
          StatutRestaurant.refuse => BandeauStatut(message: l.restoBandeauRefuse(r.nom), couleur: Couleurs.pimentClair),
          StatutRestaurant.suspendu => BandeauStatut(
            message: l.restoBandeauSuspendu(r.nom),
            couleur: Couleurs.pimentClair,
          ),
          _ => null,
        };
        return construire(bandeau);
      },
    );
  }
}

class BandeauStatut extends StatelessWidget {
  const BandeauStatut({super.key, required this.message, required this.couleur});
  final String message;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Material(
    color: couleur,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Espace.e16, vertical: Espace.e12),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded, size: 20),
            const SizedBox(width: Espace.e12),
            Expanded(child: Text(message, style: texte(14, graisse: 500))),
          ],
        ),
      ),
    ),
  );
}

/// Première étape d'un restaurateur : inscrire son restaurant.
class EcranInscriptionRestaurant extends ConsumerWidget {
  const EcranInscriptionRestaurant({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final u = ref.watch(sessionProvider).utilisateur;
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTetePro(
            surtitre: l.restoEspace,
            intitule: l.restoInscrireTitre,
            action: (u?.roles.length ?? 0) > 1
                ? TextButton(
                    onPressed: () => context.go('/client/accueil'),
                    child: Text(l.espaceRetourClient, style: texte(14, graisse: 600, couleur: Couleurs.blanc)),
                  )
                : IconButton(
                    tooltip: l.actionSeDeconnecter,
                    onPressed: () => ref.read(sessionProvider.notifier).deconnecter(),
                    icon: const Icon(Icons.logout_rounded, color: Couleurs.blanc),
                  ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Espace.e16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.restoInscrireAide, style: texte(15, couleur: Couleurs.gris)),
                      const SizedBox(height: Espace.e20),
                      FormulaireRestaurant(onEnregistre: (_) => ref.invalidate(mesRestaurantsProvider)),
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

/// Fiche du restaurant : création (statut en attente) ou modification par son propriétaire.
class FormulaireRestaurant extends ConsumerStatefulWidget {
  const FormulaireRestaurant({super.key, this.existant, required this.onEnregistre});
  final Restaurant? existant;
  final ValueChanged<Restaurant> onEnregistre;

  @override
  ConsumerState<FormulaireRestaurant> createState() => _EtatFormulaireRestaurant();
}

class _EtatFormulaireRestaurant extends ConsumerState<FormulaireRestaurant> {
  late final _nom = TextEditingController(text: widget.existant?.nom);
  late final _adresse = TextEditingController(text: widget.existant?.adresse);
  late final _description = TextEditingController(text: widget.existant?.description);
  late final _tel = TextEditingController(
    text: (widget.existant?.telephone ?? ref.read(sessionProvider).utilisateur?.telephone)?.replaceFirst('+237', ''),
  );
  late final _frais = TextEditingController(text: '${widget.existant?.services.fraisLivraison ?? 500}');
  late String? _quartier = widget.existant?.quartier;
  late final Set<String> _cuisines = {...?widget.existant?.cuisines};
  late bool _livraison = widget.existant?.services.livraison ?? true;
  late bool _emporter = widget.existant?.services.emporter ?? true;
  late bool _reservation = widget.existant?.services.reservation ?? false;
  late int _ouverture = _heure(widget.existant?.horaires.firstOrNull?.ouverture, 8);
  late int _fermeture = _heure(widget.existant?.horaires.firstOrNull?.fermeture, 22);
  bool _tente = false;
  bool _enCours = false;
  String? _erreur;

  static int _heure(String? hhmm, int defaut) => int.tryParse(hhmm?.split(':').first ?? '') ?? defaut;

  @override
  void dispose() {
    for (final c in [_nom, _adresse, _description, _tel, _frais]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enregistrer() async {
    final l = AppLocalizations.of(context);
    setState(() => _tente = true);
    final tel = normaliserTelephone(_tel.text);
    if (_nom.text.trim().isEmpty ||
        _adresse.text.trim().isEmpty ||
        _quartier == null ||
        _cuisines.isEmpty ||
        tel == null ||
        _fermeture <= _ouverture) {
      setState(() => _erreur = l.restoFormulaireIncomplet);
      return;
    }
    String h(int x) => '${x.toString().padLeft(2, '0')}:00';
    final saisie = <String, Object?>{
      'nom': _nom.text.trim(),
      'adresse': _adresse.text.trim(),
      'quartier': _quartier,
      'telephone': tel,
      'cuisines': _cuisines.toList(),
      if (_description.text.trim().isNotEmpty) 'description': _description.text.trim(),
      'horaires': [
        for (var j = 1; j <= 7; j++) {'jour': j, 'ouverture': h(_ouverture), 'fermeture': h(_fermeture)},
      ],
      'services': {
        'livraison': _livraison,
        'emporter': _emporter,
        'reservation': _reservation,
        'fraisLivraison': _livraison ? (int.tryParse(_frais.text.trim()) ?? 0) : 0,
        if (_livraison) 'zoneLivraison': [_quartier],
        if (_reservation) 'placesParCreneau': widget.existant?.services.placesParCreneau ?? 20,
      },
    };
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final api = ref.read(apiProvider);
      final r = widget.existant == null
          ? await api.inscrireRestaurant(saisie)
          : await api.modifierRestaurant(widget.existant!.id, saisie);
      widget.onEnregistre(r);
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cat = ref.watch(categoriesProvider);
    final langue = l.localeName;
    String? requis(bool ok) => _tente && !ok ? l.champRequis : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nom,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: l.restoChampNom, errorText: requis(_nom.text.trim().isNotEmpty)),
        ),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _adresse,
          decoration: InputDecoration(
            labelText: l.restoChampAdresse,
            hintText: l.restoChampAdresseExemple,
            errorText: requis(_adresse.text.trim().isNotEmpty),
          ),
        ),
        const SizedBox(height: Espace.e12),
        cat.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) =>
              BlocErreur(message: messageErreur(l, e), onReessayer: () => ref.invalidate(categoriesProvider)),
          data: (c) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _quartier,
                decoration: InputDecoration(labelText: l.restoChampQuartier, errorText: requis(_quartier != null)),
                items: [for (final q in c.quartiers) DropdownMenuItem(value: q.code, child: Text(q.libelle(langue)))],
                onChanged: (v) => setState(() => _quartier = v),
              ),
              const SizedBox(height: Espace.e16),
              Text(l.restoChampCuisines, style: texte(14, graisse: 600)),
              if (requis(_cuisines.isNotEmpty) != null)
                Text(l.champRequis, style: texte(12, couleur: Couleurs.pimentTexte)),
              const SizedBox(height: Espace.e8),
              Wrap(
                spacing: Espace.e8,
                runSpacing: Espace.e8,
                children: [
                  for (final k in c.cuisines)
                    FilterChip(
                      label: Text(k.libelle(langue)),
                      selected: _cuisines.contains(k.code),
                      onSelected: (v) => setState(() => v ? _cuisines.add(k.code) : _cuisines.remove(k.code)),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: Espace.e16),
        TextField(
          controller: _tel,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: l.profilTelephone,
            prefixText: '+237 ',
            errorText: _tente && normaliserTelephone(_tel.text) == null ? l.erreurTelephoneFormat : null,
          ),
        ),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _description,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(labelText: l.restoChampDescription),
        ),
        const SizedBox(height: Espace.e8),
        Text(l.restoChampHoraires, style: texte(14, graisse: 600)),
        const SizedBox(height: Espace.e8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: _ouverture,
                decoration: InputDecoration(labelText: l.restoOuverture),
                items: [for (var h = 5; h <= 14; h++) DropdownMenuItem(value: h, child: Text('${h}h00'))],
                onChanged: (v) => setState(() => _ouverture = v ?? _ouverture),
              ),
            ),
            const SizedBox(width: Espace.e12),
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: _fermeture,
                decoration: InputDecoration(labelText: l.restoFermeture),
                items: [for (var h = 12; h <= 23; h++) DropdownMenuItem(value: h, child: Text('${h}h00'))],
                onChanged: (v) => setState(() => _fermeture = v ?? _fermeture),
              ),
            ),
          ],
        ),
        const SizedBox(height: Espace.e16),
        Text(l.restoChampServices, style: texte(14, graisse: 600)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.modeLivraison),
          value: _livraison,
          onChanged: (v) => setState(() => _livraison = v),
        ),
        if (_livraison)
          TextField(
            controller: _frais,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l.restoChampFraisLivraison, suffixText: 'FCFA'),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.modeEmporter),
          value: _emporter,
          onChanged: (v) => setState(() => _emporter = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.ongletReservations),
          value: _reservation,
          onChanged: (v) => setState(() => _reservation = v),
        ),
        const SizedBox(height: Espace.e16),
        if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
        FilledButton(
          onPressed: _enCours ? null : _enregistrer,
          child: Text(widget.existant == null ? l.restoActionSoumettre : l.actionEnregistrer),
        ),
      ],
    );
  }
}

/// Modifier la fiche de son restaurant (depuis le profil).
class EcranMonRestaurant extends ConsumerWidget {
  const EcranMonRestaurant({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final r = ref.watch(monRestaurantProvider);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTeteSimple(intitule: l.restoMonRestaurant, onRetour: () => _retour(context)),
          Expanded(
            child: r.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  BlocErreur(message: messageErreur(l, e), onReessayer: () => ref.invalidate(monRestaurantProvider)),
              data: (resto) => SingleChildScrollView(
                padding: const EdgeInsets.all(Espace.e16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: FormulaireRestaurant(
                      existant: resto,
                      onEnregistre: (_) {
                        ref.invalidate(mesRestaurantsProvider);
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.restoEnregistre)));
                        _retour(context);
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static void _retour(BuildContext context) => context.canPop() ? context.pop() : context.go('/restaurateur/profil');
}
