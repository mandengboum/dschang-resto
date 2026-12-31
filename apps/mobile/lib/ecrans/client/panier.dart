import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../api/modeles_retard.dart';
import '../../etat/donnees_client.dart';
import '../../etat/fournisseurs.dart';
import '../../etat/panier.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/choix_position.dart';
import '../../ui/champ_quartier.dart';
import '../../ui/composants.dart';
import 'bons.dart';
import 'commun_client.dart';
import 'fiche_plat.dart';
import 'fiche_restaurant.dart';
import 'onglets_a_venir.dart' show mesCommandesProvider;

const _uuid = Uuid();

/// Normalise un numéro camerounais saisi (« 690 12 34 41 », « +237690123441 ») en E.164, ou `null`.
String? normaliserTelephone(String saisie) {
  var c = saisie.replaceAll(RegExp(r'[^0-9+]'), '');
  if (c.startsWith('00237')) c = '+${c.substring(2)}';
  if (c.startsWith('237') && c.length == 12) c = '+$c';
  if (RegExp(r'^[0-9]{9}$').hasMatch(c)) c = '+237$c';
  return RegExp(r'^\+237[0-9]{9}$').hasMatch(c) ? c : null;
}

/// « +237 6•• •• •• 41 »
String masquerTelephone(String e164) =>
    e164.length < 13 ? e164 : '+237 ${e164[4]}•• •• •• ${e164.substring(e164.length - 2)}';

/// Refus définitifs d'une commande : rien n'a été créé, un nouvel essai est une nouvelle demande.
const _refusCommande = {
  'RESTAURANT_FERME',
  'RESTAURANT_INTROUVABLE',
  'MODE_NON_PROPOSE',
  'HORS_ZONE_LIVRAISON',
  'PLAT_INDISPONIBLE',
  'ESPECES_REFUSEES',
  'ESPECES_APRES_ACHATS',
  'CLIENT_BLOQUE',
  'BON_INVALIDE',
  'VALIDATION',
};

/// Relu à chaque ouverture du panier : le droit aux espèces change après chaque achat.
final etatEspecesProvider = FutureProvider.autoDispose<EtatEspeces>((ref) => ref.watch(apiProvider).lireEtatEspeces());

enum ChoixPaiement { mtn, orange, especes }

/// 04 · Panier et paiement.
class EcranPanier extends ConsumerStatefulWidget {
  const EcranPanier({super.key});

  @override
  ConsumerState<EcranPanier> createState() => _EtatPanier();
}

class _EtatPanier extends ConsumerState<EcranPanier> {
  ChoixPaiement _paiement = ChoixPaiement.mtn;
  AdresseLivraison? _adresse;
  String? _telephoneMomo;
  bool _enCours = false;

  /// Commandes déjà créées dont le paiement n'a pas pu être lancé, par clé d'idempotence du groupe :
  /// un nouvel essai ne relance que le paiement.
  final _commandes = <String, Commande>{};

  /// Clé d'idempotence du paiement, une par commande.
  final _clesPaiement = <String, String>{};

  /// Bon joint à chaque part déjà envoyée au moins une fois : un renvoi doit être identique.
  final _bonsEnvoyes = <String, Bon?>{};

  /// Un bon par commande, le premier à finir d'abord. Mobile Money seulement.
  Map<String, Bon?> _repartirBons(List<PanierRestaurant> groupes, List<Bon> disponibles) {
    final libres = disponibles.where((b) => _bonsEnvoyes.values.every((x) => x?.id != b.id)).toList();
    return {
      for (final g in groupes)
        g.cleIdempotence: _bonsEnvoyes.containsKey(g.cleIdempotence)
            ? _bonsEnvoyes[g.cleIdempotence]
            : libres.isNotEmpty && libres.first.reductionSur(g.total) > 0
            ? libres.removeAt(0)
            : null,
    };
  }

  /// Ce qui a empêché l'envoi à un restaurant, par clé d'idempotence du groupe.
  final _erreurs = <String, String>{};

  @override
  void initState() {
    super.initState();
    final u = ref.read(sessionProvider).utilisateur;
    _telephoneMomo = u?.telephone;
  }

  Future<void> _modifierAdresse() async {
    final cat = await ref.read(categoriesProvider.future);
    if (!mounted) return;
    final r = await showModalBottomSheet<AdresseLivraison>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FeuilleAdresse(
        quartiers: cat.quartiers,
        initiale: _adresse,
        quartierParDefaut: ref.read(quartierLivraisonProvider),
        telephoneParDefaut: ref.read(sessionProvider).utilisateur?.telephone,
      ),
    );
    if (r != null) {
      setState(() {
        _adresse = r;
        _telephoneMomo ??= r.telephone;
      });
      ref.read(quartierLivraisonProvider.notifier).choisir(r.quartier);
    }
  }

  Future<void> _modifierTelephoneMomo() async {
    final l = AppLocalizations.of(context);
    final ctrl = TextEditingController(text: _telephoneMomo?.substring(4) ?? '');
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.paiementNumeroMomo),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]'))],
          decoration: InputDecoration(prefixText: '+237 ', hintText: '6XX XX XX XX'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(l.actionAnnuler)),
          FilledButton(onPressed: () => Navigator.of(c).pop(ctrl.text), child: Text(l.actionValider)),
        ],
      ),
    );
    if (r == null) return;
    final n = normaliserTelephone(r);
    if (n == null) {
      _signaler(l.erreurTelephone);
    } else {
      setState(() => _telephoneMomo = n);
    }
  }

  void _signaler(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  /// Envoie la part d'un restaurant : sa commande, puis sa demande de paiement Mobile Money.
  Future<Commande> _envoyer(PanierRestaurant g, {required bool momo, Bon? bon}) async {
    final api = ref.read(apiProvider);
    final cle = g.cleIdempotence;
    // Même clé à chaque essai tant que cette part du panier ne change pas : un renvoi après
    // coupure réseau renvoie la commande déjà créée au lieu d'en créer une autre.
    final c = _commandes[cle] ??= await api.passerCommande(
      CommandeSaisie(
        restaurantId: g.restaurant.id,
        mode: g.mode,
        modePaiement: momo ? ModePaiement.mobileMoney : ModePaiement.especes,
        lignes: [for (final li in g.lignes) LigneSaisie(platId: li.plat.id, quantite: li.quantite)],
        livraison: g.mode == ModeCommande.livraison ? _adresse : null,
        bonId: bon?.id,
      ),
      cleIdempotence: cle,
    );
    if (momo) {
      await api.initierPaiement(
        commandeId: c.id,
        operateur: _paiement == ChoixPaiement.mtn ? Operateur.mtn : Operateur.orange,
        telephone: _telephoneMomo!,
        cleIdempotence: _clesPaiement[c.id] ??= _uuid.v4(),
      );
    }
    return c;
  }

  /// `null` si le client peut payer ce panier en espèces, sinon la raison.
  String? _refusEspeces(AppLocalizations l, Panier panier) {
    final lu = ref.read(etatEspecesProvider);
    final e = lu.value;
    // Droit illisible : le serveur décide à l'envoi.
    if (e == null) return lu.hasError ? null : '';
    if (e.nonRemises) return l.erreurEspecesRefusees;
    if (!e.disponible) return l.especesManquants(e.achatsManquants);
    if (e.achatsRequis > 0 && panier.groupes.length > 1) return l.especesUnRestaurant;
    return null;
  }

  bool _enEspeces(Panier panier) =>
      _paiement == ChoixPaiement.especes && _refusEspeces(AppLocalizations.of(context), panier) == null;

  Future<void> _valider(Panier panier) async {
    final l = AppLocalizations.of(context);
    final momo = !_enEspeces(panier);
    final controleur = ref.read(panierProvider.notifier);

    if (panier.avecLivraison && _adresse == null) {
      await _modifierAdresse();
      if (_adresse == null) return;
    }
    if (momo && _telephoneMomo == null) {
      await _modifierTelephoneMomo();
      if (_telephoneMomo == null) return;
    }

    final bons = momo
        ? _repartirBons(panier.groupes, ref.read(bonsProvider).value ?? const [])
        : const <String, Bon?>{};
    setState(() {
      _enCours = true;
      _erreurs.clear();
      _bonsEnvoyes.addAll(bons);
    });
    // Une commande par restaurant : l'échec de l'une ne bloque pas les autres, et reste au panier.
    final envoyees = <Commande>[];
    final echecs = <(PanierRestaurant, Object)>[];
    await Future.wait([
      for (final g in panier.groupes)
        _envoyer(g, momo: momo, bon: bons[g.cleIdempotence]).then<void>(
          (c) {
            envoyees.add(c);
            _commandes.remove(g.cleIdempotence);
            _bonsEnvoyes.remove(g.cleIdempotence);
            controleur.retirerEnvoyee(g.cleIdempotence);
          },
          onError: (Object e) {
            echecs.add((g, e));
            final creee = _commandes.containsKey(g.cleIdempotence);
            if (!creee && e is ErreurApi && _refusCommande.contains(e.code)) {
              _bonsEnvoyes.remove(g.cleIdempotence);
              controleur.renouvelerCle(g.cleIdempotence);
            }
          },
        ),
    ]);
    if (!mounted) return;
    setState(() {
      _enCours = false;
      for (final (g, e) in echecs) {
        final cle = ref.read(panierProvider).groupe(g.restaurant.id)?.cleIdempotence;
        if (cle != null) _erreurs[cle] = messageErreur(l, e);
      }
    });
    if (envoyees.isNotEmpty) ref.invalidate(mesCommandesProvider);
    if (!momo) ref.invalidate(etatEspecesProvider);
    ref.invalidate(bonsProvider);

    if (echecs.isNotEmpty) {
      _signaler(
        envoyees.isEmpty
            ? messageErreur(l, echecs.first.$2)
            : l.panierEnvoiPartiel(
                envoyees.map((c) => c.restaurantNom ?? c.numero).join(', '),
                echecs.map((e) => e.$1.restaurant.nom).join(', '),
              ),
      );
    } else if (envoyees.length == 1) {
      context.pushReplacement('/client/commandes/${envoyees.single.id}/suivi');
    } else {
      _signaler(l.panierEnvoyees(envoyees.length));
      context.go('/client/commandes');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final panier = ref.watch(panierProvider);

    // Pendant l'envoi, les parts envoyées quittent le panier une à une : l'écran vide attend la fin.
    if (panier.vide && !_enCours) {
      return Scaffold(
        backgroundColor: Couleurs.blanc,
        body: Column(
          children: [
            EnTeteSimple(intitule: l.panierTitre),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shopping_basket_outlined, size: 40, color: Couleurs.gris),
                    const SizedBox(height: Espace.e12),
                    Text(l.panierVide, style: texte(16, graisse: 700)),
                    const SizedBox(height: Espace.e16),
                    FilledButton(onPressed: () => context.go('/client/accueil'), child: Text(l.commandesExplorer)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final especes = ref.watch(etatEspecesProvider).value;
    final refusEspeces = _refusEspeces(l, panier);
    // Espèces devenues impossibles (deuxième restaurant ajouté…) : retour à Mobile Money.
    final choix = _paiement == ChoixPaiement.especes && refusEspeces != null ? ChoixPaiement.mtn : _paiement;
    final momo = choix != ChoixPaiement.especes;
    final groupes = panier.groupes;
    final reparties = _repartirBons(groupes, ref.watch(bonsProvider).value ?? const []);
    final reduction = groupes.fold(0, (s, g) => s + (reparties[g.cleIdempotence]?.reductionSur(g.total) ?? 0));
    final total = panier.total - (momo ? reduction : 0);
    final modes = {for (final g in groupes) g.mode};
    final libelleEspeces = modes.length != 1
        ? l.paiementEspecesRemise
        : switch (modes.single) {
            ModeCommande.livraison => l.paiementEspecesLivraison,
            ModeCommande.emporter => l.paiementEspecesRetrait,
            ModeCommande.surPlace => l.paiementEspecesSurPlace,
          };
    // Une commande déjà créée attend son paiement : son contenu et le moyen de paiement ne changent plus.
    bool creee(PanierRestaurant g) => _commandes.containsKey(g.cleIdempotence);
    final paiementFige = _enCours || groupes.any(creee);

    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTeteSimple(
            intitule: l.panierTitre,
            sousTitre: groupes.length == 1
                ? '${groupes.single.restaurant.nom} · ${libelleMode(l, groupes.single.mode)}'
                : l.panierPlusieurs(groupes.length),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e4, Espace.e16, Espace.e16),
              children: [
                for (final g in groupes) ...[
                  _CarteRestaurant(
                    groupe: g,
                    fige: _enCours || creee(g),
                    erreur: _erreurs[g.cleIdempotence],
                    detailMontants: groupes.length > 1,
                  ),
                  const SizedBox(height: Espace.e14),
                ],
                if (!paiementFige)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => context.go('/client/accueil'),
                      icon: const Icon(Icons.storefront_outlined, size: 18, color: Couleurs.indigo),
                      label: Text(l.panierAutreRestaurant, style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
                    ),
                  ),
                if (panier.avecLivraison) ...[
                  const SizedBox(height: Espace.e14),
                  _CarteAdresse(
                    adresse: _adresse,
                    onModifier: _enCours || groupes.every(creee) ? null : _modifierAdresse,
                  ),
                ],
                const SizedBox(height: Espace.e14),
                Text(l.paiementTitre, style: titre(18)),
                const SizedBox(height: Espace.e14),
                _OptionPaiement(
                  logo: const _Logo('MTN', fond: Couleurs.mtn, couleur: Couleurs.encre),
                  libelle: l.paiementMtn,
                  detail: choix == ChoixPaiement.mtn ? _detailMomo(l, paiementFige) : null,
                  choisi: choix == ChoixPaiement.mtn,
                  onTap: !paiementFige ? () => setState(() => _paiement = ChoixPaiement.mtn) : null,
                ),
                const SizedBox(height: Espace.e14),
                _OptionPaiement(
                  logo: const _Logo('OM', fond: Couleurs.encre, couleur: Couleurs.orange),
                  libelle: l.paiementOrange,
                  detail: choix == ChoixPaiement.orange ? _detailMomo(l, paiementFige) : null,
                  choisi: choix == ChoixPaiement.orange,
                  onTap: !paiementFige ? () => setState(() => _paiement = ChoixPaiement.orange) : null,
                ),
                const SizedBox(height: Espace.e14),
                _OptionPaiement(
                  logo: const _Logo('FCFA', fond: Couleurs.brume, couleur: Couleurs.encre),
                  libelle: libelleEspeces,
                  detail: switch (refusEspeces ??
                      ((especes?.achatsRequis ?? 0) > 0 ? l.especesRegle(especes!.achatsRequis) : '')) {
                    '' => null,
                    final t => Text(t, style: texte(13, couleur: Couleurs.gris)),
                  },
                  choisi: choix == ChoixPaiement.especes,
                  onTap: !paiementFige && refusEspeces == null
                      ? () => setState(() => _paiement = ChoixPaiement.especes)
                      : null,
                ),
                const SizedBox(height: Espace.e14),
                Container(
                  padding: const EdgeInsets.all(Espace.e16),
                  decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.carte)),
                  child: Column(
                    children: [
                      _LigneMontant(l.panierSousTotal, formaterXaf(context, panier.sousTotal)),
                      if (panier.avecLivraison) ...[
                        const SizedBox(height: Espace.e8),
                        _LigneMontant(l.panierLivraison, formaterXaf(context, panier.fraisLivraison)),
                      ],
                      if (momo && reduction > 0) ...[
                        const SizedBox(height: Espace.e8),
                        _LigneMontant(
                          l.panierBon,
                          '− ${formaterXaf(context, reduction)}',
                          couleur: Couleurs.feuilleTexte,
                        ),
                      ],
                      const SizedBox(height: Espace.e8),
                      _LigneMontant(l.panierTotal, formaterXaf(context, total), gras: true),
                    ],
                  ),
                ),
                if (!momo && reduction > 0) ...[
                  const SizedBox(height: Espace.e8),
                  Text(
                    l.panierBonMomo(formaterXaf(context, reduction)),
                    style: texte(13, graisse: 600, couleur: Couleurs.feuilleTexte),
                  ),
                ],
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: Couleurs.blanc,
              border: Border(top: BorderSide(color: Couleurs.ligne)),
            ),
            padding: EdgeInsets.fromLTRB(
              Espace.e16,
              Espace.e12,
              Espace.e16,
              Espace.e12 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Tailles.boutonPrincipal)),
                  onPressed: _enCours ? null : () => _valider(panier),
                  child: _enCours
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Couleurs.encre),
                        )
                      : Text(momo ? l.actionPayer(formaterXaf(context, total)) : l.actionCommander),
                ),
                if (momo) ...[
                  const SizedBox(height: Espace.e8),
                  Text(
                    groupes.length > 1 ? l.paiementConfirmerPlusieurs(groupes.length) : l.paiementConfirmerTelephone,
                    textAlign: TextAlign.center,
                    style: texte(12, couleur: Couleurs.gris),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailMomo(AppLocalizations l, bool fige) => InkWell(
    onTap: fige ? null : _modifierTelephoneMomo,
    child: Text(
      _telephoneMomo == null ? l.paiementAjouterNumero : l.paiementDebitSur(masquerTelephone(_telephoneMomo!)),
      style: texte(13, graisse: 500, couleur: Couleurs.indigo),
    ),
  );
}

/// Part du panier d'un restaurant : ses plats, son mode de commande et ses frais.
class _CarteRestaurant extends ConsumerWidget {
  const _CarteRestaurant({required this.groupe, required this.fige, required this.detailMontants, this.erreur});
  final PanierRestaurant groupe;

  /// Commande en cours d'envoi ou déjà créée : plus rien ne change.
  final bool fige;
  final bool detailMontants;
  final String? erreur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final r = groupe.restaurant;
    final modes = modesProposes(r);
    final panier = ref.read(panierProvider.notifier);

    return _Carte(
      children: [
        Row(
          children: [
            const Icon(Icons.storefront_outlined, size: 20, color: Couleurs.indigo),
            const SizedBox(width: Espace.e8),
            Expanded(child: Text(r.nom, style: texte(16, graisse: 700))),
          ],
        ),
        if (erreur != null) Text(erreur!, style: texte(13, graisse: 600, couleur: Couleurs.pimentTexte)),
        if (modes.length > 1 && !fige)
          SelecteurMode(modes: modes, actif: groupe.mode, onChoisir: (m) => panier.choisirMode(r, m)),
        Text(aideMode(context, r, groupe.mode), style: texte(13, couleur: Couleurs.gris)),
        for (final li in groupe.lignes)
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: fige ? null : () => ouvrirPlat(context, r, li.plat),
                  child: Row(
                    children: [
                      Visuel(url: li.plat.photoUrl, largeur: 56, hauteur: 56, rayon: Espace.e12, graine: li.plat.nom),
                      const SizedBox(width: Espace.e12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(li.plat.nom, style: texte(15, graisse: 700)),
                            const SizedBox(height: 2),
                            Text(
                              formaterXaf(context, li.total),
                              style: texte(14, graisse: 700, couleur: Couleurs.indigo),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: Espace.e8),
              if (fige)
                Text('× ${li.quantite}', style: texte(15, graisse: 700))
              else
                Compteur(
                  valeur: li.quantite,
                  onMoins: () => panier.retirer(li.plat.id),
                  onPlus: li.quantite < quantiteMax ? () => panier.ajouter(r, li.plat) : null,
                ),
            ],
          ),
        if (!fige)
          InkWell(
            onTap: () => context.push('/client/restaurants/${r.id}'),
            child: Row(
              children: [
                const Icon(Icons.add_rounded, size: 18, color: Couleurs.indigo),
                const SizedBox(width: Espace.e8),
                Text(l.panierAjouterPlat, style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
              ],
            ),
          ),
        if (detailMontants) _LigneMontant(l.panierTotalRestaurant, formaterXaf(context, groupe.total)),
      ],
    );
  }
}

class _Carte extends StatelessWidget {
  const _Carte({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Espace.e16),
    decoration: BoxDecoration(
      color: Couleurs.blanc,
      borderRadius: BorderRadius.circular(Rayons.carte),
      border: Border.all(color: Couleurs.ligne),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: Espace.e12), children[i]],
      ],
    ),
  );
}

class _CarteAdresse extends ConsumerWidget {
  const _CarteAdresse({required this.adresse, required this.onModifier});
  final AdresseLivraison? adresse;
  final VoidCallback? onModifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cat = ref.watch(categoriesProvider).value;
    final a = adresse;
    return _Carte(
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Couleurs.indigoClair, borderRadius: BorderRadius.circular(Espace.e12)),
              child: const Icon(Icons.location_on_outlined, size: 20, color: Couleurs.indigo),
            ),
            const SizedBox(width: Espace.e12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a == null
                        ? l.adresseAjouter
                        : '${libelleDe(cat?.quartiers, a.quartier, l.localeName)}, ${a.adresse}',
                    style: texte(15, graisse: 700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    a == null
                        ? l.adresseAide
                        : [
                            if (a.indications?.isNotEmpty ?? false) a.indications!,
                            masquerTelephone(a.telephone),
                          ].join(' · '),
                    style: texte(13, couleur: Couleurs.gris),
                  ),
                ],
              ),
            ),
            if (onModifier != null)
              TextButton(
                onPressed: onModifier,
                child: Text(
                  a == null ? l.actionAjouter : l.actionModifier,
                  style: texte(13, graisse: 700, couleur: Couleurs.indigo),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _FeuilleAdresse extends StatefulWidget {
  const _FeuilleAdresse({
    required this.quartiers,
    required this.quartierParDefaut,
    this.initiale,
    this.telephoneParDefaut,
  });

  final List<Categorie> quartiers;
  final AdresseLivraison? initiale;
  final String quartierParDefaut;
  final String? telephoneParDefaut;

  @override
  State<_FeuilleAdresse> createState() => _EtatFeuilleAdresse();
}

class _EtatFeuilleAdresse extends State<_FeuilleAdresse> {
  late String? _quartier = widget.initiale?.quartier ?? _parDefaut;
  bool _tente = false;

  /// Le quartier affiché avant tout choix peut manquer dans la liste : il faut alors choisir.
  String? get _parDefaut {
    final q = widget.quartierParDefaut;
    return q == quartierInitial && !widget.quartiers.any((x) => x.code == q) ? null : q;
  }

  late final _adresse = TextEditingController(text: widget.initiale?.adresse);
  late final _indications = TextEditingController(text: widget.initiale?.indications);
  late final _tel = TextEditingController(
    text: (widget.initiale?.telephone ?? widget.telephoneParDefaut)?.replaceFirst('+237', ''),
  );
  late Position? _position = widget.initiale?.position;
  String? _erreurAdresse;
  String? _erreurTel;

  @override
  void dispose() {
    _adresse.dispose();
    _indications.dispose();
    _tel.dispose();
    super.dispose();
  }

  void _enregistrer() {
    final l = AppLocalizations.of(context);
    final tel = normaliserTelephone(_tel.text);
    setState(() {
      _tente = true;
      _erreurAdresse = _adresse.text.trim().isEmpty ? l.adresseRequise : null;
      _erreurTel = tel == null ? l.erreurTelephone : null;
    });
    if (_erreurAdresse != null || tel == null || !quartierValide(_quartier)) return;
    Navigator.of(context).pop(
      AdresseLivraison(
        quartier: _quartier!,
        adresse: _adresse.text.trim(),
        indications: _indications.text.trim().isEmpty ? null : _indications.text.trim(),
        telephone: tel,
        position: _position,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // Défile quand le clavier ne laisse plus assez de place.
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.adresseTitre, style: titre(Typo.section)),
          const SizedBox(height: Espace.e16),
          ChampQuartier(
            quartiers: widget.quartiers,
            valeur: _quartier,
            libelle: l.filtreQuartier,
            tente: _tente,
            onChanged: (v) => setState(() => _quartier = v),
          ),
          const SizedBox(height: Espace.e12),
          TextField(
            controller: _adresse,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: l.adresseRepere, errorText: _erreurAdresse),
          ),
          const SizedBox(height: Espace.e12),
          TextField(
            controller: _indications,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: l.adresseIndications),
          ),
          const SizedBox(height: Espace.e12),
          ChampPosition(
            libelle: l.positionLivraison,
            aide: l.positionLivraisonAide,
            valeur: _position,
            onChanged: (p) => setState(() => _position = p),
          ),
          const SizedBox(height: Espace.e12),
          TextField(
            controller: _tel,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]'))],
            decoration: InputDecoration(labelText: l.adresseTelephone, prefixText: '+237 ', errorText: _erreurTel),
          ),
          const SizedBox(height: Espace.e16),
          ElevatedButton(onPressed: _enregistrer, child: Text(l.actionEnregistrer)),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo(this.texteLogo, {required this.fond, required this.couleur});
  final String texteLogo;
  final Color fond;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(Rayons.badge)),
    child: Text(texteLogo, style: texte(11, graisse: 700, couleur: couleur)),
  );
}

class _OptionPaiement extends StatelessWidget {
  const _OptionPaiement({required this.logo, required this.libelle, required this.choisi, this.onTap, this.detail});
  final Widget logo;
  final String libelle;
  final bool choisi;
  final VoidCallback? onTap;
  final Widget? detail;

  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: choisi,
    child: Material(
      color: choisi ? Couleurs.indigoClair : Couleurs.blanc,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Rayons.bouton),
        side: BorderSide(color: choisi ? Couleurs.indigo : Couleurs.ligne, width: choisi ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Rayons.bouton),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Espace.e12, horizontal: Espace.e14),
          child: Row(
            children: [
              logo,
              const SizedBox(width: Espace.e12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(libelle, style: texte(15, graisse: 600)),
                    if (detail != null) ...[const SizedBox(height: 2), detail!],
                  ],
                ),
              ),
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: choisi ? Couleurs.indigo : const Color(0xFFB8BCCC), width: 2),
                ),
                child: choisi
                    ? Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(color: Couleurs.indigo, shape: BoxShape.circle),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _LigneMontant extends StatelessWidget {
  const _LigneMontant(this.libelle, this.montant, {this.gras = false, this.couleur = Couleurs.encre});
  final String libelle;
  final String montant;
  final bool gras;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          libelle,
          style: texte(gras ? 16 : 14, graisse: gras ? 700 : 400, couleur: couleur),
        ),
      ),
      Text(
        montant,
        style: texte(gras ? 16 : 14, graisse: gras ? 700 : 500, couleur: couleur),
      ),
    ],
  );
}
