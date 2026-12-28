import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api/modeles.dart';
import '../etat/localisation.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'carte.dart';
import 'composants.dart';

/// Ligne de formulaire pour placer un point sur la carte (adresse de livraison, restaurant).
class ChampPosition extends StatelessWidget {
  const ChampPosition({
    super.key,
    required this.libelle,
    required this.aide,
    required this.valeur,
    required this.onChanged,
    this.obligatoire = false,
    this.erreur,
  });
  final String libelle;
  final String aide;
  final Position? valeur;
  final ValueChanged<Position?> onChanged;

  /// La position ne peut pas être retirée, et le repère doit vraiment être placé dans la ville.
  final bool obligatoire;
  final String? erreur;

  Future<void> _choisir(BuildContext context) async {
    final p = await Navigator.of(context, rootNavigator: true).push<Position>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => EcranChoixPosition(initiale: valeur, obligatoire: obligatoire),
      ),
    );
    if (p != null) onChanged(p);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final placee = valeur != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(Espace.e12, Espace.e4, Espace.e4, Espace.e4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Rayons.champ),
        border: Border.all(color: erreur == null ? Couleurs.ligne : Couleurs.pimentTexte),
      ),
      child: Row(
        children: [
          Icon(
            placee ? Icons.check_circle_rounded : Icons.add_location_alt_outlined,
            color: placee ? Couleurs.feuille : Couleurs.indigo,
          ),
          const SizedBox(width: Espace.e12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(libelle, style: texte(14, graisse: 600)),
                Text(placee ? l.positionChoisie : aide, style: texte(12, couleur: Couleurs.gris)),
                if (erreur != null) Text(erreur!, style: texte(12, couleur: Couleurs.pimentTexte)),
              ],
            ),
          ),
          if (placee && !obligatoire)
            IconButton(
              tooltip: l.actionRetirer,
              onPressed: () => onChanged(null),
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          TextButton(onPressed: () => _choisir(context), child: Text(placee ? l.actionModifier : l.positionPlacer)),
        ],
      ),
    );
  }
}

/// Carte plein écran : le repère reste au centre, on déplace la carte dessous.
class EcranChoixPosition extends ConsumerStatefulWidget {
  const EcranChoixPosition({super.key, this.initiale, this.obligatoire = false});
  final Position? initiale;
  final bool obligatoire;

  @override
  ConsumerState<EcranChoixPosition> createState() => _EtatChoixPosition();
}

class _EtatChoixPosition extends ConsumerState<EcranChoixPosition> {
  final _carte = MapController();
  bool _recherche = false;
  String? _probleme;

  @override
  void dispose() {
    _carte.dispose();
    super.dispose();
  }

  Future<void> _maPosition() async {
    setState(() => _recherche = true);
    final p = await situerDansLaVille(context, ref);
    if (!mounted) return;
    setState(() => _recherche = false);
    if (p != null) _carte.move(versLatLng(p), 17);
  }

  void _confirmer() {
    final c = _carte.camera.center;
    // 6 décimales : environ 10 cm.
    double arrondi(double v) => double.parse(v.toStringAsFixed(6));
    final p = Position(arrondi(c.latitude), arrondi(c.longitude));
    if (widget.obligatoire) {
      final l = AppLocalizations.of(context);
      // Confirmer sans avoir bougé la carte mettrait tous les restaurants au centre-ville.
      final probleme = widget.initiale == null && p == centreDschang
          ? l.positionChoisirAide
          : dansLaVille(p)
          ? null
          : l.positionHorsVille;
      if (probleme != null) {
        // Affiché au-dessus du bouton : un message flottant le cacherait.
        setState(() => _probleme = probleme);
        return;
      }
    }
    Navigator.of(context).pop(p);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final connue = ref.read(maPositionProvider);
    final depart = widget.initiale ?? (connue != null && dansLaVille(connue) ? connue : null);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTeteSimple(
            intitule: l.positionChoisirTitre,
            sousTitre: l.positionChoisirAide,
            onRetour: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                CarteOsm(controleur: _carte, centre: depart ?? centreDschang, zoom: depart == null ? 15 : 17),
                // La pointe de l'icône touche le centre de la carte.
                const IgnorePointer(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 44),
                    child: Icon(Icons.location_on_rounded, size: 48, color: Couleurs.piment),
                  ),
                ),
                Positioned(
                  right: Espace.e16,
                  bottom: Espace.e32,
                  child: BoutonMaPosition(enCours: _recherche, onPressed: _maPosition),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Espace.e16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_probleme != null) ...[
                    Text(_probleme!, style: texte(14, couleur: Couleurs.pimentTexte)),
                    const SizedBox(height: Espace.e8),
                  ],
                  FilledButton(onPressed: _confirmer, child: Text(l.positionConfirmer)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bouton flottant « Ma position ».
class BoutonMaPosition extends StatelessWidget {
  const BoutonMaPosition({super.key, required this.enCours, required this.onPressed});
  final bool enCours;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    heroTag: null,
    backgroundColor: Couleurs.blanc,
    foregroundColor: Couleurs.indigo,
    onPressed: enCours ? null : onPressed,
    icon: enCours
        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
        : const Icon(Icons.my_location_rounded),
    label: Text(AppLocalizations.of(context).carteMaPosition),
  );
}
