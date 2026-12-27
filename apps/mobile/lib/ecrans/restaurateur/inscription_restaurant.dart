import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/choix_position.dart';
import '../../ui/composants.dart';
import '../../ui/photos.dart';
import '../auth/cadre_auth.dart' show MessageErreurFormulaire, emailPlausible, normaliserTelephone;
import '../livreur/champs_livreur.dart' show ChoixOperateur;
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

/// Durées de créneau acceptées par le serveur, en minutes.
const _dureesCreneau = [30, 60, 90, 120];

class _EtatFormulaireRestaurant extends ConsumerState<FormulaireRestaurant> {
  late final _nom = TextEditingController(text: widget.existant?.nom);
  late final _adresse = TextEditingController(text: widget.existant?.adresse);
  late final _description = TextEditingController(text: widget.existant?.description);
  late final _tel = TextEditingController(
    text: (widget.existant?.telephone ?? ref.read(sessionProvider).utilisateur?.telephone)?.replaceFirst('+237', ''),
  );
  late final _frais = TextEditingController(text: '${widget.existant?.services.fraisLivraison ?? 500}');
  late Position? _position = widget.existant?.position;
  late String? _quartier = widget.existant?.quartier;
  late final Set<String> _cuisines = {...?widget.existant?.cuisines};
  late bool _livraison = widget.existant?.services.livraison ?? true;
  late bool _emporter = widget.existant?.services.emporter ?? true;
  late bool _reservation = widget.existant?.services.reservation ?? false;
  // Un restaurant qui ne prenait pas de réservations a 0 place : on propose alors 20.
  late final _places = TextEditingController(
    text:
        '${switch (widget.existant?.services.placesParCreneau) {
          final n? when n > 0 => n,
          _ => 20,
        }}',
  );
  late int _duree = widget.existant?.services.dureeCreneauMinutes ?? 60;
  late int _ouverture = _heure(widget.existant?.horaires.firstOrNull?.ouverture, 8);
  late int _fermeture = _heure(widget.existant?.horaires.firstOrNull?.fermeture, 22);
  // Photos : la première de la galerie sert de couverture.
  late final List<String> _photos = [...?widget.existant?.photos];
  late String? _logo = widget.existant?.logoUrl;
  bool _envoiPhoto = false;
  // Contact public.
  late final _whatsapp = TextEditingController(text: widget.existant?.whatsapp?.replaceFirst('+237', ''));
  late final _emailResto = TextEditingController(text: widget.existant?.email);
  // Responsable, papiers et encaissement : visibles seulement du restaurateur et de l'équipe.
  late final _respNom = TextEditingController(
    text: widget.existant?.responsable.nom ?? ref.read(sessionProvider).utilisateur?.nom,
  );
  late String _fonction = widget.existant?.responsable.fonction ?? 'proprietaire';
  late final _respCni = TextEditingController(text: widget.existant?.responsable.numeroCni);
  late final _niu = TextEditingController(text: widget.existant?.niu);
  late final _rccm = TextEditingController(text: widget.existant?.rccm);
  late OperateurMobileMoney _operateur = widget.existant?.encaissement?.operateur ?? OperateurMobileMoney.mtn;
  late final _momo = TextEditingController(text: widget.existant?.encaissement?.numero.replaceFirst('+237', ''));
  late final _titulaire = TextEditingController(text: widget.existant?.encaissement?.titulaire);
  bool _tente = false;
  bool _enCours = false;
  String? _erreur;

  static int _heure(String? hhmm, int defaut) => int.tryParse(hhmm?.split(':').first ?? '') ?? defaut;

  @override
  void dispose() {
    for (final c in [
      _nom,
      _adresse,
      _description,
      _tel,
      _frais,
      _places,
      _whatsapp,
      _emailResto,
      _respNom,
      _respCni,
      _niu,
      _rccm,
      _momo,
      _titulaire,
    ]) {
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
    if (_reservation && (int.tryParse(_places.text.trim()) ?? 0) < 1) {
      setState(() => _erreur = l.restoPlacesErreur);
      return;
    }
    if (_erreurWhatsapp(l) != null || _erreurEmailResto(l) != null || _erreurMomo(l) != null) {
      setState(() => _erreur = l.restoFormulaireFormats);
      return;
    }
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final momo = normaliserTelephone(_momo.text);
    String h(int x) => '${x.toString().padLeft(2, '0')}:00';
    final saisie = <String, Object?>{
      'nom': _nom.text.trim(),
      'adresse': _adresse.text.trim(),
      'quartier': _quartier,
      'position': _position?.toJson(),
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
        if (_reservation) ...{'placesParCreneau': int.parse(_places.text.trim()), 'dureeCreneauMinutes': _duree},
      },
      'photos': _photos,
      'logoUrl': _logo,
      'whatsapp': normaliserTelephone(_whatsapp.text),
      'email': t(_emailResto),
      'responsable': {'nom': t(_respNom), 'fonction': _fonction, 'numeroCni': t(_respCni)},
      'infosLegales': {'niu': t(_niu), 'rccm': t(_rccm)},
      'encaissement': momo == null
          ? null
          : {
              'operateur': _operateur.valeur,
              'numero': momo,
              'titulaire': t(_titulaire) ?? t(_respNom) ?? _nom.text.trim(),
            },
    };
    // À la création, un champ vide est simplement omis (rien à effacer).
    if (widget.existant == null) saisie.removeWhere((_, v) => v == null);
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

  String? _erreurWhatsapp(AppLocalizations l) =>
      _whatsapp.text.trim().isEmpty || normaliserTelephone(_whatsapp.text) != null ? null : l.erreurTelephoneFormat;
  String? _erreurEmailResto(AppLocalizations l) =>
      _emailResto.text.trim().isEmpty || emailPlausible(_emailResto.text) ? null : l.erreurEmailFormat;
  String? _erreurMomo(AppLocalizations l) =>
      _momo.text.trim().isEmpty || normaliserTelephone(_momo.text) != null ? null : l.erreurTelephoneFormat;

  /// Choisit une photo puis l'envoie tout de suite ; [placer] reçoit son adresse.
  Future<void> _ajouterPhoto(void Function(String url) placer) async {
    final p = await demanderPhoto(context, ref);
    if (p == null || !mounted) return;
    setState(() => _envoiPhoto = true);
    final ok = await executer(context, () async {
      final url = await ref.read(apiProvider).envoyerImage(p.octets, type: p.type);
      if (mounted) setState(() => placer(url));
    });
    if (mounted) setState(() => _envoiPhoto = false);
    if (!ok) return;
  }

  Widget _section(String t, {String? aide}) => Padding(
    padding: const EdgeInsets.only(top: Espace.e20, bottom: Espace.e8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t, style: texte(15, graisse: 700)),
        if (aide != null) ...[const SizedBox(height: 2), Text(aide, style: texte(12, couleur: Couleurs.gris))],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cat = ref.watch(categoriesProvider);
    final langue = l.localeName;
    String? requis(bool ok) => _tente && !ok ? l.champRequis : null;
    void maj(String _) => _tente ? setState(() {}) : null;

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
        ChampPosition(
          libelle: l.positionResto,
          aide: l.positionRestoAide,
          valeur: _position,
          onChanged: (p) => setState(() => _position = p),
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
        if (_reservation) ...[
          TextField(
            controller: _places,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l.restoPlacesParCreneau,
              helperText: l.restoPlacesParCreneauAide,
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: Espace.e12),
          DropdownButtonFormField<int>(
            initialValue: _duree,
            decoration: InputDecoration(labelText: l.restoDureeCreneau),
            items: [for (final d in _dureesCreneau) DropdownMenuItem(value: d, child: Text(l.restoMinutes(d)))],
            onChanged: (v) => setState(() => _duree = v ?? _duree),
          ),
          const SizedBox(height: Espace.e8),
        ],
        _section(l.restoSectionPhotos, aide: l.restoPhotosAide),
        Wrap(
          spacing: Espace.e12,
          runSpacing: Espace.e12,
          children: [
            CasePhoto(
              libelle: l.restoLogo,
              url: _logo,
              rond: true,
              enCours: _envoiPhoto,
              onChoisir: () => _ajouterPhoto((u) => _logo = u),
              onRetirer: () => setState(() => _logo = null),
            ),
            for (var i = 0; i < _photos.length; i++)
              CasePhoto(
                key: ValueKey(_photos[i]),
                libelle: i == 0 ? l.restoPhotoCouverture : l.restoPhotoNumero(i + 1),
                url: _photos[i],
                onChoisir: () => _ajouterPhoto((u) => _photos[i] = u),
                onRetirer: () => setState(() => _photos.removeAt(i)),
              ),
            if (_photos.length < 10)
              CasePhoto(
                libelle: l.restoAjouterPhoto,
                enCours: _envoiPhoto,
                onChoisir: () => _ajouterPhoto(_photos.add),
              ),
          ],
        ),
        _section(l.restoSectionContact),
        TextField(
          controller: _whatsapp,
          keyboardType: TextInputType.phone,
          onChanged: maj,
          decoration: InputDecoration(
            labelText: l.restoChampWhatsapp,
            prefixText: '+237 ',
            errorText: _tente ? _erreurWhatsapp(l) : null,
          ),
        ),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _emailResto,
          keyboardType: TextInputType.emailAddress,
          onChanged: maj,
          decoration: InputDecoration(labelText: l.restoChampEmail, errorText: _tente ? _erreurEmailResto(l) : null),
        ),
        _section(l.restoSectionResponsable, aide: l.restoPriveAide),
        TextField(
          controller: _respNom,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: l.restoChampResponsable),
        ),
        const SizedBox(height: Espace.e12),
        Wrap(
          spacing: Espace.e8,
          children: [
            for (final f in const ['proprietaire', 'gerant'])
              Puce(
                libelle: f == 'proprietaire' ? l.restoFonctionProprietaire : l.restoFonctionGerant,
                active: _fonction == f,
                onTap: () => setState(() => _fonction = f),
              ),
          ],
        ),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _respCni,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(labelText: l.livreurChampCni),
        ),
        _section(l.restoSectionPapiers, aide: l.restoPapiersAide),
        TextField(
          controller: _niu,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(labelText: l.restoChampNiu, hintText: 'M012345678901A'),
        ),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _rccm,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: l.restoChampRccm,
            hintText: 'RC/DSC/2026/A/123',
            helperText: l.restoAideRccm,
          ),
        ),
        _section(l.restoSectionEncaissement, aide: l.restoEncaissementAide),
        ChoixOperateur(valeur: _operateur, onChanged: (o) => setState(() => _operateur = o)),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _momo,
          keyboardType: TextInputType.phone,
          onChanged: maj,
          decoration: InputDecoration(
            labelText: l.champNumeroMobileMoney,
            prefixText: '+237 ',
            errorText: _tente ? _erreurMomo(l) : null,
          ),
        ),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _titulaire,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: l.restoChampTitulaire),
        ),
        const SizedBox(height: Espace.e16),
        if (_erreur != null) ...[MessageErreurFormulaire(_erreur!), const SizedBox(height: Espace.e16)],
        FilledButton(
          onPressed: _enCours || _envoiPhoto ? null : _enregistrer,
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
