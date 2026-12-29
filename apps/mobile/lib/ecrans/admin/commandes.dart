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
import '../client/onglets_a_venir.dart' show couleursStatutCommande;
import '../pro/commun_pro.dart';
import '../pro/deblocage_code.dart';
import 'tableau.dart';

/// Regroupement des statuts proposé en filtre.
enum FiltreCommandes { toutes, enCours, terminees, echouees }

extension on FiltreCommandes {
  List<StatutCommande>? get statuts => switch (this) {
    FiltreCommandes.toutes => null,
    FiltreCommandes.enCours => const [
      StatutCommande.recue,
      StatutCommande.acceptee,
      StatutCommande.enPreparation,
      StatutCommande.prete,
      StatutCommande.enRoute,
    ],
    FiltreCommandes.terminees => const [StatutCommande.livree, StatutCommande.servie],
    FiltreCommandes.echouees => const [StatutCommande.refusee, StatutCommande.annulee, StatutCommande.nonRemise],
  };

  String libelle(AppLocalizations l) => switch (this) {
    FiltreCommandes.toutes => l.adminFiltreToutes,
    FiltreCommandes.enCours => l.commandesEnCours,
    FiltreCommandes.terminees => l.commandesTerminees,
    FiltreCommandes.echouees => l.adminFiltreEchouees,
  };
}

/// 34 · Toutes les commandes de la plateforme, par période, statut et restaurant.
class EcranCommandesAdmin extends ConsumerStatefulWidget {
  const EcranCommandesAdmin({super.key});

  @override
  ConsumerState<EcranCommandesAdmin> createState() => _EtatCommandesAdmin();
}

class _EtatCommandesAdmin extends ConsumerState<EcranCommandesAdmin> {
  static const _taillePage = 20;
  Periode _periode = Periode.semaine;
  FiltreCommandes _filtre = FiltreCommandes.toutes;
  String? _restaurantId;
  final _commandes = <Commande>[];
  int _total = 0;
  int _page = 0;
  bool _charge = false;
  Object? _erreur;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _recharger();
  }

  Future<void> _recharger() async {
    _generation++;
    setState(() {
      _commandes.clear();
      _page = 0;
      _total = 0;
      _charge = false;
    });
    await _suite();
  }

  Future<void> _suite() async {
    if (_charge) return;
    final g = _generation;
    setState(() {
      _charge = true;
      _erreur = null;
    });
    final b = _periode.bornes();
    try {
      final p = await ref
          .read(apiProvider)
          .listerCommandesAdmin(
            statuts: _filtre.statuts,
            restaurantId: _restaurantId,
            du: b.du,
            au: b.au,
            page: _page + 1,
            taillePage: _taillePage,
          );
      if (!mounted || g != _generation) return;
      setState(() {
        _commandes.addAll(p.elements);
        _total = p.total;
        _page = p.page;
      });
    } catch (e) {
      if (mounted && g == _generation) setState(() => _erreur = e);
    } finally {
      if (mounted && g == _generation) setState(() => _charge = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final restos = ref.watch(restaurantsAdminProvider(null)).value ?? const <Restaurant>[];
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnTeteSimple(intitule: l.adminCommandesTitre),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
            child: SelecteurPeriode(
              valeur: _periode,
              onChanged: (p) {
                _periode = p;
                _recharger();
              },
            ),
          ),
          const SizedBox(height: Espace.e8),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
              children: [
                for (final f in FiltreCommandes.values) ...[
                  Puce(
                    libelle: f.libelle(l),
                    active: f == _filtre,
                    onTap: () {
                      _filtre = f;
                      _recharger();
                    },
                  ),
                  const SizedBox(width: Espace.e8),
                ],
              ],
            ),
          ),
          if (restos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, 0),
              child: DropdownButtonFormField<String?>(
                initialValue: _restaurantId,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.adminRestaurant),
                items: [
                  DropdownMenuItem(value: null, child: Text(l.adminTousRestaurants)),
                  for (final r in restos) DropdownMenuItem(value: r.id, child: Text(r.nom)),
                ],
                onChanged: (v) {
                  _restaurantId = v;
                  _recharger();
                },
              ),
            ),
          Expanded(child: _liste(l)),
        ],
      ),
    );
  }

  Widget _liste(AppLocalizations l) {
    if (_commandes.isEmpty && _charge) return const SqueletteListe(nombre: 6, hauteur: 84);
    if (_commandes.isEmpty && _erreur != null) {
      return BlocErreur(message: messageErreur(l, _erreur!), onReessayer: _recharger);
    }
    if (_commandes.isEmpty) {
      return ListView(
        children: [
          VidePro(icone: Icons.receipt_long_outlined, titreVide: l.adminCommandesVide, aide: l.adminCommandesVideAide),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: _recharger,
      child: ListView(
        padding: const EdgeInsets.all(Espace.e16),
        children: [
          Text(l.adminNombreCommandes(_total), style: texte(13, couleur: Couleurs.gris)),
          const SizedBox(height: Espace.e8),
          for (final c in _commandes) _CarteCommandeAdmin(commande: c),
          if (_commandes.length < _total)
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

class _CarteCommandeAdmin extends StatelessWidget {
  const _CarteCommandeAdmin({required this.commande});
  final Commande commande;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = commande;
    final (fond, encre) = couleursStatutCommande(c.statut);
    final quand = DateFormat('d MMM · HH:mm', l.localeName).format(c.creeLe.toLocal());
    return CartePro(
      onTap: () => _detail(context),
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${c.numero} · ${c.restaurantNom ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: texte(15, graisse: 700),
                ),
              ),
              Etiquette(libelle: libelleStatutCommandeCourt(l, c.statut), fond: fond, couleur: encre),
            ],
          ),
          const SizedBox(height: Espace.e4),
          Row(
            children: [
              Expanded(child: Meta([quand, libelleMode(l, c.mode)])),
              Text(formaterXaf(context, c.total), style: texte(15, graisse: 700)),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _detail(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = commande;
    Widget ligne(String g, String d, {bool gras = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(g, style: texte(14, graisse: gras ? 700 : 400)),
          ),
          Text(d, style: texte(14, graisse: gras ? 700 : 600)),
        ],
      ),
    );
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (s) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(s).height * 0.75),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
            children: [
              Text(l.suiviNumero(c.numero), style: titre(Typo.section)),
              Meta([
                ?c.restaurantNom,
                DateFormat('d MMM y · HH:mm', l.localeName).format(c.creeLe.toLocal()),
                libelleMode(l, c.mode),
              ]),
              const SizedBox(height: Espace.e12),
              for (final x in c.lignes) ligne('${x.quantite} × ${x.nom}', formaterXaf(context, x.total)),
              const Divider(height: Espace.e24),
              ligne(l.panierSousTotal, formaterXaf(context, c.sousTotal)),
              if (c.fraisLivraison > 0) ligne(l.infoFraisLivraison, formaterXaf(context, c.fraisLivraison)),
              ligne(l.panierTotal, formaterXaf(context, c.total), gras: true),
              const SizedBox(height: Espace.e12),
              Text(
                '${l.paiementTitre} : ${c.modePaiement == ModePaiement.mobileMoney ? l.adminPaiementMomo : l.adminPaiementEspeces}'
                '${c.statutPaiement == null ? '' : ' · ${libelleStatutPaiement(l, c.statutPaiement!)}'}',
                style: texte(14),
              ),
              if (c.livraison != null) ...[
                const SizedBox(height: Espace.e8),
                Text(
                  [c.livraison!.adresse, c.livraison!.telephone, ?c.livraison!.indications].join(' · '),
                  style: texte(14, couleur: Couleurs.gris),
                ),
              ],
              if (c.retard case final r?) ...[
                const SizedBox(height: Espace.e8),
                ligne(l.adminRetard, l.adminRetardDetail(r.minutes, r.restaurant, r.livreur)),
              ],
              if (c.mode == ModeCommande.livraison && c.statut == StatutCommande.enRoute)
                DeblocageCode(commandeId: c.id),
              if (c.historique.isNotEmpty) ...[
                titreSection(l.adminHistorique),
                for (final e in c.historique)
                  ligne(
                    [libelleStatutCommandeCourt(l, e.statut), ?e.motif].join(' · '),
                    DateFormat('d MMM · HH:mm', l.localeName).format(e.le.toLocal()),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String libelleStatutPaiement(AppLocalizations l, StatutPaiementCommande s) => switch (s) {
  StatutPaiementCommande.enAttente => l.adminPaiementEnAttente,
  StatutPaiementCommande.reussi => l.adminPaiementReussi,
  StatutPaiementCommande.echoue => l.adminPaiementEchoue,
  StatutPaiementCommande.rembourse => l.adminPaiementRembourse,
  StatutPaiementCommande.aEncaisser => l.adminPaiementAEncaisser,
};
