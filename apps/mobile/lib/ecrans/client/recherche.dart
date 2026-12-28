import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart';
import '../../etat/fournisseurs.dart';
import '../../etat/panier.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/composants.dart';
import '../../ui/mouvement.dart';
import '../../ui/squelettes.dart';
import 'commun_client.dart';
import 'fiche_plat.dart';

/// 02 · Recherche par plat. Sans texte saisi, liste les restaurants (filtre de cuisine possible).
class EcranRecherche extends ConsumerStatefulWidget {
  const EcranRecherche({super.key, this.requeteInitiale, this.cuisine});
  final String? requeteInitiale;
  final String? cuisine;

  @override
  ConsumerState<EcranRecherche> createState() => _EtatRecherche();
}

class _EtatRecherche extends ConsumerState<EcranRecherche> {
  late final _champ = TextEditingController(text: widget.requeteInitiale ?? '');
  Timer? _attente;

  String _requete = '';
  bool _livraison = true;
  String? _quartier;
  int? _prixMax;
  bool _note4 = false;
  late String? _cuisine = widget.cuisine;

  Future<List<ResultatPlat>>? _plats;
  Future<List<RestaurantResume>>? _restaurants;

  static const prixPossibles = [1000, 2000, 3000, 5000];

  @override
  void initState() {
    super.initState();
    _requete = _champ.text.trim();
    _lancer();
  }

  @override
  void didUpdateWidget(EcranRecherche old) {
    super.didUpdateWidget(old);
    final requete = widget.requeteInitiale;
    if (old.cuisine != widget.cuisine || (requete != null && old.requeteInitiale != requete)) {
      _cuisine = widget.cuisine;
      if (requete != null) {
        _attente?.cancel();
        _champ.text = requete;
        _requete = requete.trim();
      }
      _lancer();
    }
  }

  @override
  void dispose() {
    _attente?.cancel();
    _champ.dispose();
    super.dispose();
  }

  void _surSaisie(String v) {
    _attente?.cancel();
    _attente = Timer(const Duration(milliseconds: 350), () {
      setState(() => _requete = v.trim());
      _lancer();
    });
  }

  void _lancer() {
    final api = ref.read(apiProvider);
    setState(() {
      if (_requete.length >= 2) {
        _plats = api
            .rechercherPlats(
              _requete,
              quartier: _quartier,
              livraison: _livraison ? true : null,
              prixMax: _prixMax,
              taillePage: 50,
            )
            .then((p) => p.elements);
        _restaurants = null;
      } else {
        _plats = null;
        _restaurants = api
            .listerRestaurants(
              cuisine: _cuisine,
              quartier: _quartier,
              livraison: _livraison ? true : null,
              prixMax: _prixMax,
              taillePage: 50,
            )
            .then((p) => p.elements);
      }
    });
  }

  Future<void> _choisirQuartier() async {
    final l = AppLocalizations.of(context);
    final cat = await ref.read(categoriesProvider.future);
    if (!mounted) return;
    final choix = await _feuilleChoix<String?>(l.filtreQuartier, [
      (null, l.filtreTous),
      for (final q in cat.quartiers) (q.code, q.libelle(l.localeName)),
    ], _quartier);
    if (choix case (final v,)) {
      _quartier = v;
      _lancer();
    }
  }

  Future<void> _choisirPrix() async {
    final l = AppLocalizations.of(context);
    final choix = await _feuilleChoix<int?>(l.filtrePrix, [
      (null, l.filtreTous),
      for (final p in prixPossibles) (p, l.filtrePrixMax(formaterXaf(context, p))),
    ], _prixMax);
    if (choix case (final v,)) {
      _prixMax = v;
      _lancer();
    }
  }

  /// Renvoie `(valeur,)` si l'utilisateur a choisi, `null` s'il a fermé la feuille.
  Future<(T,)?> _feuilleChoix<T>(String titreFeuille, List<(T, String)> options, T actuel) =>
      showModalBottomSheet<(T,)>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e8),
                child: Text(titreFeuille, style: titre(Typo.section)),
              ),
              for (final o in options)
                ListTile(
                  title: Text(o.$2, style: texte(15, graisse: 600)),
                  trailing: o.$1 == actuel ? const Icon(Icons.check_rounded, color: Couleurs.indigo) : null,
                  onTap: () => Navigator.of(c).pop((o.$1,)),
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cat = ref.watch(categoriesProvider).value;

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              Espace.e16,
              estLarge(context) ? Espace.e24 : Espace.e8,
              Espace.e16,
              Espace.e12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Sur grand écran, la barre du haut suffit pour revenir à l'accueil.
                    if (!estLarge(context)) ...[
                      BoutonIcone(
                        icone: Icons.arrow_back_ios_new_rounded,
                        libelle: l.actionRetour,
                        fond: Couleurs.brume,
                        onPressed: () => context.canPop() ? context.pop() : context.go('/client/accueil'),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: TextField(
                          controller: _champ,
                          autofocus: widget.cuisine == null,
                          textInputAction: TextInputAction.search,
                          onChanged: _surSaisie,
                          onSubmitted: (v) {
                            _attente?.cancel();
                            setState(() => _requete = v.trim());
                            _lancer();
                          },
                          style: texte(15, graisse: 600),
                          decoration: InputDecoration(
                            hintText: l.rechercheIndication,
                            hintStyle: texte(15, couleur: Couleurs.gris),
                            fillColor: Couleurs.brume,
                            contentPadding: const EdgeInsets.symmetric(horizontal: Espace.e14),
                            prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Couleurs.indigo),
                            suffixIcon: _champ.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: l.actionEffacer,
                                    icon: const Icon(Icons.close_rounded, size: 18, color: Couleurs.gris),
                                    onPressed: () {
                                      _champ.clear();
                                      setState(() => _requete = '');
                                      _lancer();
                                    },
                                  ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(Rayons.champ),
                              borderSide: const BorderSide(color: Couleurs.indigo, width: 1.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: Espace.e8),
                    BoutonIcone(
                      icone: Icons.map_outlined,
                      libelle: l.carteVoirCarte,
                      fond: Couleurs.brume,
                      onPressed: () => context.push('/client/carte'),
                    ),
                  ],
                ),
                const SizedBox(height: Espace.e14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Puce(
                        libelle: l.filtreLivraison,
                        active: _livraison,
                        onTap: () {
                          _livraison = !_livraison;
                          _lancer();
                        },
                      ),
                      const SizedBox(width: Espace.e8),
                      Puce(
                        libelle: _quartier == null
                            ? l.filtreQuartier
                            : libelleDe(cat?.quartiers, _quartier!, l.localeName),
                        active: _quartier != null,
                        onTap: _choisirQuartier,
                      ),
                      const SizedBox(width: Espace.e8),
                      Puce(
                        libelle: _prixMax == null ? l.filtrePrix : l.filtrePrixMax(formaterXaf(context, _prixMax!)),
                        active: _prixMax != null,
                        onTap: _choisirPrix,
                      ),
                      const SizedBox(width: Espace.e8),
                      Puce(libelle: l.filtreNote4, active: _note4, onTap: () => setState(() => _note4 = !_note4)),
                      if (_cuisine != null && _requete.length < 2) ...[
                        const SizedBox(width: Espace.e8),
                        Puce(
                          libelle: '${libelleDe(cat?.cuisines, _cuisine!, l.localeName)}  ✕',
                          active: true,
                          onTap: () {
                            _cuisine = null;
                            _lancer();
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _plats != null ? _resultatsPlats(l) : _resultatsRestaurants(l)),
        ],
      ),
    );
  }

  bool _noteOk(RestaurantResume r) => !_note4 || (r.noteMoyenne ?? 0) >= 4;

  /// Pendant une nouvelle recherche, les résultats précédents restent affichés, atténués :
  /// la page ne se vide pas à chaque lettre tapée.
  Widget _resultats<T>(Future<T>? future, Widget squelette, Widget Function(T) construire) => FutureBuilder(
    future: future,
    builder: (context, s) {
      final attend = s.connectionState == ConnectionState.waiting;
      if (s.hasError && !attend) {
        return BlocErreur(message: messageErreur(AppLocalizations.of(context), s.error!), onReessayer: _lancer);
      }
      final donnees = s.data;
      if (donnees == null) return squelette;
      return AnimatedOpacity(
        opacity: attend ? 0.45 : 1,
        duration: duree(context, Mouvement.court),
        child: construire(donnees),
      );
    },
  );

  bool get _filtre => _livraison || _quartier != null || _prixMax != null || _note4 || _cuisine != null;

  void _retirerFiltres() {
    _livraison = false;
    _quartier = null;
    _prixMax = null;
    _note4 = false;
    _cuisine = null;
    _lancer();
  }

  Widget _aucunResultat(AppLocalizations l) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        const Icon(Icons.search_off_rounded, size: 40, color: Couleurs.gris),
        const SizedBox(height: Espace.e12),
        Text(
          l.rechercheAucunResultat,
          textAlign: TextAlign.center,
          style: texte(15, couleur: Couleurs.gris),
        ),
        if (_filtre) ...[
          const SizedBox(height: Espace.e16),
          OutlinedButton(onPressed: _retirerFiltres, child: Text(l.rechercheEffacerFiltres)),
        ],
      ],
    ),
  );

  static const _marges = EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e16);

  Widget _resultatsPlats(AppLocalizations l) => _resultats(_plats, const SqueletteLignes(), (liste) {
    final res = liste.where((r) => _noteOk(r.restaurant)).toList();
    final nbRestos = res.map((r) => r.restaurant.id).toSet().length;
    return ListView(
      padding: _marges,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 6,
          children: [
            Text(_requete.isEmpty ? '' : _requete[0].toUpperCase() + _requete.substring(1), style: titre(20)),
            Text(l.rechercheServiDans(nbRestos), style: texte(14, couleur: Couleurs.gris)),
          ],
        ),
        const SizedBox(height: Espace.e14),
        if (res.isEmpty)
          _aucunResultat(l)
        else
          GrilleAdaptative(
            nombre: res.length,
            largeurMin: 480,
            espacement: estLarge(context) ? Espace.e24 : 0,
            construire: (i, _) => _LigneResultat(resultat: res[i]),
          ),
      ],
    );
  });

  Widget _resultatsRestaurants(AppLocalizations l) => _resultats(_restaurants, const SqueletteGrille(), (liste) {
    final res = liste.where(_noteOk).toList();
    return ListView(
      padding: _marges,
      children: [
        if (res.isEmpty)
          _aucunResultat(l)
        else
          // Une colonne sur téléphone, une grille de cartes sur grand écran.
          GrilleAdaptative(
            nombre: res.length,
            construire: (i, largeur) => CarteRestaurant(restaurant: res[i], largeur: largeur),
          ),
      ],
    );
  });
}

class _LigneResultat extends ConsumerWidget {
  const _LigneResultat({required this.resultat});
  final ResultatPlat resultat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = resultat.plat;
    final r = resultat.restaurant;
    final cat = ref.watch(categoriesProvider).value;
    final dispo = p.disponible && r.ouvertMaintenant;
    final q = ref.watch(panierProvider.select((pa) => pa.quantite(p.id)));

    return InkWell(
      onTap: () => ouvrirPlat(context, r, p, lienRestaurant: true),
      child: Container(
        padding: const EdgeInsets.only(bottom: Espace.e14),
        margin: const EdgeInsets.only(bottom: Espace.e14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Couleurs.ligne)),
        ),
        child: Opacity(
          opacity: dispo ? 1 : 0.5,
          child: Row(
            children: [
              Visuel(
                url: p.photoUrl,
                largeur: 92,
                hauteur: 92,
                rayon: Rayons.bouton,
                graine: p.nom,
                icone: iconePlat(p.categorie),
              ),
              const SizedBox(width: Espace.e12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.nom, style: texte(16, graisse: 700)),
                    const SizedBox(height: Espace.e4),
                    Text(
                      '${r.nom} · ${libelleDe(cat?.quartiers, r.quartier, l.localeName)}',
                      style: texte(13, couleur: Couleurs.gris),
                    ),
                    const SizedBox(height: Espace.e4),
                    Row(
                      children: [
                        if (r.noteMoyenne != null) ...[Note(valeur: r.noteMoyenne!), const SizedBox(width: 10)],
                        Text(
                          !r.ouvertMaintenant
                              ? l.restaurantFerme
                              : !p.disponible
                              ? l.platIndisponible
                              : r.services.livraison
                              ? l.filtreLivraison
                              : l.modeSurPlace,
                          style: texte(13, couleur: Couleurs.gris),
                        ),
                      ],
                    ),
                    const SizedBox(height: Espace.e4),
                    Text(formaterXaf(context, p.prix), style: texte(15, graisse: 700, couleur: Couleurs.indigo)),
                  ],
                ),
              ),
              AjoutPanier(restaurant: r, plat: p, quantite: q),
            ],
          ),
        ),
      ),
    );
  }
}
