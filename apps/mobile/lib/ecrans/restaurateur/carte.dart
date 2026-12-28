import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/photos.dart';
import '../pro/commun_pro.dart';
import 'etat_restaurateur.dart';

const categoriesPlat = ['entree', 'plat', 'grillades', 'boisson', 'dessert'];

String libelleCategorie(AppLocalizations l, String? c) => switch (c) {
  'entree' => l.restoCategorieEntrees,
  'plat' => l.restoCategoriePlats,
  'grillades' => l.restoCategorieGrillades,
  'boisson' => l.restoCategorieBoissons,
  'dessert' => l.restoCategorieDesserts,
  _ => l.restoCategorieAutres,
};

/// 11 · Gestion de la carte.
class EcranCarteResto extends ConsumerWidget {
  const EcranCarteResto({super.key});

  Future<void> _basculer(BuildContext context, WidgetRef ref, Plat p, bool dispo) => executer(context, () async {
    await ref.read(apiProvider).modifierPlat(p.restaurantId, p.id, {'disponible': dispo});
    ref.invalidate(monRestaurantProvider);
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final resto = ref.watch(monRestaurantProvider);
    return Column(
      children: [
        TitreEcranPro(
          intitule: l.restoCarteTitre,
          sousTitre: resto.value?.nom,
          action: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(44, 44), textStyle: texte(14, graisse: 700)),
            onPressed: resto.value == null ? null : () => editerPlat(context, ref, resto.value!.id),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(l.restoAjouterPlat),
          ),
        ),
        Expanded(
          child: asynchrone(context, resto, () => ref.invalidate(monRestaurantProvider), (r) {
            if (r.carte.isEmpty) {
              return ListView(
                children: [
                  const _LienFiche(),
                  VidePro(icone: Icons.menu_book_outlined, titreVide: l.restoCarteVide, aide: l.restoCarteVideAide),
                ],
              );
            }
            final parCat = <String, List<Plat>>{};
            for (final p in r.carte) {
              (parCat[categoriesPlat.contains(p.categorie) ? p.categorie! : ''] ??= []).add(p);
            }
            final ordre = [...categoriesPlat, ''].where(parCat.containsKey);
            return ListView(
              padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e24),
              children: [
                const _LienFiche(),
                for (final cat in ordre) ...[
                  titreSection(libelleCategorie(l, cat)),
                  for (final p in parCat[cat]!)
                    _LignePlat(
                      plat: p,
                      onTap: () => editerPlat(context, ref, r.id, plat: p),
                      onDispo: (v) => _basculer(context, ref, p, v),
                    ),
                ],
              ],
            );
          }),
        ),
      ],
    );
  }
}

/// Raccourci vers la fiche : photos, vidéo et types de cuisine sont vus à côté de la carte.
class _LienFiche extends StatelessWidget {
  const _LienFiche();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Material(
      color: Couleurs.indigoClair,
      borderRadius: BorderRadius.circular(Rayons.champ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.storefront_outlined, color: Couleurs.indigo),
        title: Text(l.restoMaFiche, style: texte(15, graisse: 700)),
        subtitle: Text(l.restoMaFicheAide, style: texte(13, couleur: Couleurs.gris)),
        trailing: const Icon(Icons.chevron_right_rounded, color: Couleurs.indigo),
        onTap: () => context.push('/restaurateur/mon-restaurant'),
      ),
    );
  }
}

class _LignePlat extends StatelessWidget {
  const _LignePlat({required this.plat, required this.onTap, required this.onDispo});
  final Plat plat;
  final VoidCallback onTap;
  final ValueChanged<bool> onDispo;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = plat;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: Espace.e12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Couleurs.ligne)),
        ),
        child: Opacity(
          opacity: p.disponible ? 1 : 0.55,
          child: Row(
            children: [
              Visuel(url: p.photoUrl, largeur: 56, hauteur: 56, rayon: 12, graine: p.nom),
              const SizedBox(width: Espace.e12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.nom, style: texte(15, graisse: 700)),
                    const SizedBox(height: 2),
                    Text(formaterXaf(context, p.prix), style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
                    if (!p.disponible) Text(l.restoPlatIndisponible, style: texte(12, couleur: Couleurs.gris)),
                  ],
                ),
              ),
              Semantics(
                label: l.restoDisponibiliteDe(p.nom),
                child: Switch(
                  value: p.disponible,
                  onChanged: onDispo,
                  activeTrackColor: Couleurs.feuille,
                  activeThumbColor: Couleurs.blanc,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Feuille de création ou de modification d'un plat.
Future<void> editerPlat(BuildContext context, WidgetRef ref, String restaurantId, {Plat? plat}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FeuillePlat(restaurantId: restaurantId, plat: plat),
  );
}

class _FeuillePlat extends ConsumerStatefulWidget {
  const _FeuillePlat({required this.restaurantId, this.plat});
  final String restaurantId;
  final Plat? plat;

  @override
  ConsumerState<_FeuillePlat> createState() => _EtatFeuillePlat();
}

class _EtatFeuillePlat extends ConsumerState<_FeuillePlat> {
  late final _nom = TextEditingController(text: widget.plat?.nom);
  late final _prix = TextEditingController(text: widget.plat?.prix.toString());
  late final _desc = TextEditingController(text: widget.plat?.description);
  late String _categorie = widget.plat?.categorie ?? 'plat';
  late String? _photo = widget.plat?.photoUrl;
  bool _envoiPhoto = false;
  bool _enCours = false;

  @override
  void dispose() {
    _nom.dispose();
    _prix.dispose();
    _desc.dispose();
    super.dispose();
  }

  bool get _valide => _nom.text.trim().isNotEmpty && (int.tryParse(_prix.text) ?? 0) > 0;

  Future<void> _enregistrer() async {
    setState(() => _enCours = true);
    final api = ref.read(apiProvider);
    final saisie = <String, dynamic>{
      'nom': _nom.text.trim(),
      'prix': int.parse(_prix.text),
      'categorie': _categorie,
      if (_desc.text.trim().isNotEmpty)
        'description': _desc.text.trim()
      else if (widget.plat != null)
        'description': null,
      if (_photo != null) 'photoUrl': _photo else if (widget.plat?.photoUrl != null) 'photoUrl': null,
    };
    final ok = await executer(context, () async {
      if (widget.plat == null) {
        await api.creerPlat(widget.restaurantId, saisie);
      } else {
        await api.modifierPlat(widget.restaurantId, widget.plat!.id, saisie);
      }
      ref.invalidate(monRestaurantProvider);
    });
    if (!mounted) return;
    setState(() => _enCours = false);
    if (ok) Navigator.of(context).pop();
  }

  Future<void> _choisirPhoto() async {
    final p = await demanderPhoto(context, ref);
    if (p == null || !mounted) return;
    setState(() => _envoiPhoto = true);
    await executer(context, () async {
      final url = await ref.read(apiProvider).envoyerImage(p.octets, type: p.type);
      if (mounted) setState(() => _photo = url);
    });
    if (mounted) setState(() => _envoiPhoto = false);
  }

  Future<void> _supprimer() async {
    final l = AppLocalizations.of(context);
    final p = widget.plat!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.restoSupprimerPlatTitre(p.nom)),
        content: Text(l.restoSupprimerPlatTexte),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l.actionAnnuler)),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Couleurs.pimentTexte),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(l.restoSupprimerPlat),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final fait = await executer(context, () async {
      await ref.read(apiProvider).supprimerPlat(widget.restaurantId, p.id);
      ref.invalidate(monRestaurantProvider);
    });
    if (fait && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, MediaQuery.viewInsetsOf(context).bottom + Espace.e16),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.plat == null ? l.restoNouveauPlat : l.restoModifierPlat, style: titre(Typo.section)),
              const SizedBox(height: Espace.e16),
              Align(
                alignment: Alignment.centerLeft,
                child: CasePhoto(
                  libelle: l.restoPhotoPlat,
                  url: _photo,
                  taille: 112,
                  enCours: _envoiPhoto,
                  onChoisir: _choisirPhoto,
                  onRetirer: () => setState(() => _photo = null),
                ),
              ),
              const SizedBox(height: Espace.e12),
              TextField(
                controller: _nom,
                onChanged: (_) => setState(() {}),
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: l.restoChampNomPlat),
              ),
              const SizedBox(height: Espace.e12),
              TextField(
                controller: _prix,
                onChanged: (_) => setState(() {}),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: l.restoChampPrix, suffixText: 'FCFA'),
              ),
              const SizedBox(height: Espace.e12),
              Wrap(
                spacing: Espace.e8,
                runSpacing: Espace.e8,
                children: [
                  for (final c in categoriesPlat)
                    Puce(
                      libelle: libelleCategorie(l, c),
                      active: c == _categorie,
                      onTap: () => setState(() => _categorie = c),
                    ),
                ],
              ),
              const SizedBox(height: Espace.e12),
              TextField(
                controller: _desc,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: l.restoChampDescription),
              ),
              const SizedBox(height: Espace.e16),
              ElevatedButton(
                onPressed: _valide && !_enCours && !_envoiPhoto ? _enregistrer : null,
                child: Text(l.actionEnregistrer),
              ),
              if (widget.plat != null)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Couleurs.pimentTexte),
                  onPressed: _enCours ? null : _supprimer,
                  child: Text(l.restoSupprimerPlat),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
