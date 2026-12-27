import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart';
import '../../etat/fournisseurs.dart';
import '../../etat/panier.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/choix_position.dart';
import '../../ui/composants.dart';
import 'commun_client.dart';
import 'fiche_restaurant.dart';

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

  /// Commande déjà créée : un nouvel essai ne relance que le paiement.
  Commande? _commande;

  /// Clé d'idempotence du paiement, une par commande.
  String? _clePaiement;

  @override
  void initState() {
    super.initState();
    final u = ref.read(sessionProvider).utilisateur;
    _telephoneMomo = u?.telephone;
  }

  Future<void> _modifierAdresse() async {
    final l = AppLocalizations.of(context);
    final cat = await ref.read(categoriesProvider.future);
    if (!mounted) return;
    final r = await showModalBottomSheet<AdresseLivraison>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FeuilleAdresse(
        quartiers: cat.quartiers,
        langue: l.localeName,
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

  Future<void> _valider(Panier panier) async {
    final l = AppLocalizations.of(context);
    final api = ref.read(apiProvider);
    final momo = _paiement != ChoixPaiement.especes;

    if (panier.mode == ModeCommande.livraison && _adresse == null) {
      await _modifierAdresse();
      if (_adresse == null) return;
    }
    if (momo && _telephoneMomo == null) {
      await _modifierTelephoneMomo();
      if (_telephoneMomo == null) return;
    }

    setState(() => _enCours = true);
    try {
      // Même clé à chaque essai tant que le panier ne change pas : un renvoi après
      // coupure réseau renvoie la commande déjà créée au lieu d'en créer une autre.
      _commande ??= await api.passerCommande(
        CommandeSaisie(
          restaurantId: panier.restaurant!.id,
          mode: panier.mode,
          modePaiement: momo ? ModePaiement.mobileMoney : ModePaiement.especes,
          lignes: [for (final li in panier.lignes) LigneSaisie(platId: li.plat.id, quantite: li.quantite)],
          livraison: panier.mode == ModeCommande.livraison ? _adresse : null,
        ),
        cleIdempotence: panier.cleIdempotence,
      );
      final c = _commande!;
      if (momo) {
        _clePaiement ??= _uuid.v4();
        await api.initierPaiement(
          commandeId: c.id,
          operateur: _paiement == ChoixPaiement.mtn ? Operateur.mtn : Operateur.orange,
          telephone: _telephoneMomo!,
          cleIdempotence: _clePaiement!,
        );
      }
      ref.read(panierProvider.notifier).vider();
      if (mounted) context.pushReplacement('/client/commandes/${c.id}/suivi');
    } catch (e) {
      if (mounted) _signaler(messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final panier = ref.watch(panierProvider);
    final r = panier.restaurant;

    if (r == null) {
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

    final momo = _paiement != ChoixPaiement.especes;
    final libelleEspeces = switch (panier.mode) {
      ModeCommande.livraison => l.paiementEspecesLivraison,
      ModeCommande.emporter => l.paiementEspecesRetrait,
      ModeCommande.surPlace => l.paiementEspecesSurPlace,
    };

    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTeteSimple(intitule: l.panierTitre, sousTitre: '${r.nom} · ${libelleMode(l, panier.mode)}'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e4, Espace.e16, Espace.e16),
              children: [
                _Carte(
                  children: [
                    for (final li in panier.lignes)
                      Row(
                        children: [
                          Visuel(
                            url: li.plat.photoUrl,
                            largeur: 56,
                            hauteur: 56,
                            rayon: Espace.e12,
                            graine: li.plat.nom,
                          ),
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
                          Compteur(
                            valeur: li.quantite,
                            onMoins: _commande == null
                                ? () => ref.read(panierProvider.notifier).retirer(li.plat.id)
                                : () {},
                            onPlus: _commande == null && li.quantite < quantiteMax
                                ? () => ref.read(panierProvider.notifier).ajouter(r, li.plat)
                                : null,
                          ),
                        ],
                      ),
                    if (_commande == null)
                      InkWell(
                        onTap: () => context.canPop() ? context.pop() : context.go('/client/restaurants/${r.id}'),
                        child: Row(
                          children: [
                            const Icon(Icons.add_rounded, size: 18, color: Couleurs.indigo),
                            const SizedBox(width: Espace.e8),
                            Text(l.panierAjouterPlat, style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
                          ],
                        ),
                      ),
                  ],
                ),
                if (panier.mode == ModeCommande.livraison) ...[
                  const SizedBox(height: Espace.e14),
                  _CarteAdresse(adresse: _adresse, onModifier: _commande == null ? _modifierAdresse : null),
                ],
                const SizedBox(height: Espace.e14),
                Text(l.paiementTitre, style: titre(18)),
                const SizedBox(height: Espace.e14),
                _OptionPaiement(
                  logo: const _Logo('MTN', fond: Couleurs.mtn, couleur: Couleurs.encre),
                  libelle: l.paiementMtn,
                  detail: _paiement == ChoixPaiement.mtn ? _detailMomo(l) : null,
                  choisi: _paiement == ChoixPaiement.mtn,
                  onTap: _commande == null ? () => setState(() => _paiement = ChoixPaiement.mtn) : null,
                ),
                const SizedBox(height: Espace.e14),
                _OptionPaiement(
                  logo: const _Logo('OM', fond: Couleurs.encre, couleur: Couleurs.orange),
                  libelle: l.paiementOrange,
                  detail: _paiement == ChoixPaiement.orange ? _detailMomo(l) : null,
                  choisi: _paiement == ChoixPaiement.orange,
                  onTap: _commande == null ? () => setState(() => _paiement = ChoixPaiement.orange) : null,
                ),
                const SizedBox(height: Espace.e14),
                _OptionPaiement(
                  logo: const _Logo('FCFA', fond: Couleurs.brume, couleur: Couleurs.encre),
                  libelle: libelleEspeces,
                  choisi: _paiement == ChoixPaiement.especes,
                  onTap: _commande == null ? () => setState(() => _paiement = ChoixPaiement.especes) : null,
                ),
                const SizedBox(height: Espace.e14),
                Container(
                  padding: const EdgeInsets.all(Espace.e16),
                  decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.carte)),
                  child: Column(
                    children: [
                      _LigneMontant(l.panierSousTotal, formaterXaf(context, panier.sousTotal)),
                      if (panier.mode == ModeCommande.livraison) ...[
                        const SizedBox(height: Espace.e8),
                        _LigneMontant(l.panierLivraison, formaterXaf(context, panier.fraisLivraison)),
                      ],
                      const SizedBox(height: Espace.e8),
                      _LigneMontant(l.panierTotal, formaterXaf(context, panier.total), gras: true),
                    ],
                  ),
                ),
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
                      : Text(momo ? l.actionPayer(formaterXaf(context, panier.total)) : l.actionCommander),
                ),
                if (momo) ...[
                  const SizedBox(height: Espace.e8),
                  Text(
                    l.paiementConfirmerTelephone,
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

  Widget _detailMomo(AppLocalizations l) => InkWell(
    onTap: _commande == null ? _modifierTelephoneMomo : null,
    child: Text(
      _telephoneMomo == null ? l.paiementAjouterNumero : l.paiementDebitSur(masquerTelephone(_telephoneMomo!)),
      style: texte(13, graisse: 500, couleur: Couleurs.indigo),
    ),
  );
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
    required this.langue,
    required this.quartierParDefaut,
    this.initiale,
    this.telephoneParDefaut,
  });

  final List<Categorie> quartiers;
  final String langue;
  final AdresseLivraison? initiale;
  final String quartierParDefaut;
  final String? telephoneParDefaut;

  @override
  State<_FeuilleAdresse> createState() => _EtatFeuilleAdresse();
}

class _EtatFeuilleAdresse extends State<_FeuilleAdresse> {
  late String _quartier = widget.initiale?.quartier ?? widget.quartierParDefaut;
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
      _erreurAdresse = _adresse.text.trim().isEmpty ? l.adresseRequise : null;
      _erreurTel = tel == null ? l.erreurTelephone : null;
    });
    if (_erreurAdresse != null || tel == null) return;
    Navigator.of(context).pop(
      AdresseLivraison(
        quartier: _quartier,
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
          DropdownButtonFormField<String>(
            initialValue: widget.quartiers.any((q) => q.code == _quartier) ? _quartier : null,
            decoration: InputDecoration(labelText: l.filtreQuartier),
            items: [
              for (final q in widget.quartiers) DropdownMenuItem(value: q.code, child: Text(q.libelle(widget.langue))),
            ],
            onChanged: (v) => setState(() => _quartier = v ?? _quartier),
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
  const _LigneMontant(this.libelle, this.montant, {this.gras = false});
  final String libelle;
  final String montant;
  final bool gras;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(libelle, style: texte(gras ? 16 : 14, graisse: gras ? 700 : 400)),
      ),
      Text(montant, style: texte(gras ? 16 : 14, graisse: gras ? 700 : 500)),
    ],
  );
}
