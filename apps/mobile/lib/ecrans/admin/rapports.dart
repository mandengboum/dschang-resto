import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../connexion.dart';
import '../pro/commun_pro.dart';
import '../restaurateur/ventes.dart' show libelleBornes;
import 'tableau.dart';

/// 33 · Rapport global PDF et annonces.
class EcranRapportsAdmin extends ConsumerStatefulWidget {
  const EcranRapportsAdmin({super.key});

  @override
  ConsumerState<EcranRapportsAdmin> createState() => _EtatRapportsAdmin();
}

class _EtatRapportsAdmin extends ConsumerState<EcranRapportsAdmin> {
  Periode _periode = Periode.mois;
  CibleAnnonce _cible = CibleAnnonce.tous;
  final _titreFr = TextEditingController();
  final _titreEn = TextEditingController();
  final _texteFr = TextEditingController();
  final _texteEn = TextEditingController();
  bool _envoi = false;

  @override
  void dispose() {
    for (final c in [_titreFr, _titreEn, _texteFr, _texteEn]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _annonceValide => [_titreFr, _titreEn, _texteFr, _texteEn].every((c) => c.text.trim().isNotEmpty);

  Future<void> _publier() async {
    final l = AppLocalizations.of(context);
    setState(() => _envoi = true);
    final ok = await executer(
      context,
      () => ref
          .read(apiProvider)
          .publierAnnonce(
            _cible,
            titre: TexteBilingue(fr: _titreFr.text.trim(), en: _titreEn.text.trim()),
            texte: TexteBilingue(fr: _texteFr.text.trim(), en: _texteEn.text.trim()),
          ),
      succes: l.adminAnnoncePubliee,
    );
    if (!mounted) return;
    setState(() => _envoi = false);
    if (ok) {
      for (final c in [_titreFr, _titreEn, _texteFr, _texteEn]) {
        c.clear();
      }
    }
  }

  String _libelleCible(AppLocalizations l, CibleAnnonce c) => switch (c) {
    CibleAnnonce.tous => l.adminCibleTous,
    CibleAnnonce.client => l.adminCibleClients,
    CibleAnnonce.restaurateur => l.adminCibleRestaurateurs,
    CibleAnnonce.livreur => l.adminCibleLivreurs,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final stats = ref.watch(statsGlobalesProvider(_periode));
    InputDecoration champ(String libelle) => InputDecoration(labelText: libelle);
    return Column(
      children: [
        TitreEcranPro(intitule: l.adminRapportsTitre, action: const BasculeLangue(surFondClair: true)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e32),
            children: [
              Text(l.adminRapportGlobal, style: titre(Typo.section)),
              const SizedBox(height: Espace.e12),
              SelecteurPeriode(valeur: _periode, onChanged: (p) => setState(() => _periode = p)),
              const SizedBox(height: Espace.e12),
              asynchrone(
                context,
                stats,
                () => ref.invalidate(statsGlobalesProvider(_periode)),
                (s) => Container(
                  padding: const EdgeInsets.all(Espace.e14),
                  decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.carte)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(libelleBornes(l, _periode), style: texte(13, couleur: Couleurs.gris)),
                      const SizedBox(height: Espace.e8),
                      _ligne(l.adminTuileCommandes, '${s.commandes}'),
                      _ligne(l.proChiffreAffaires, formaterXaf(context, s.chiffreAffaires)),
                      _ligne(l.adminTuileCommissions, formaterXaf(context, s.commissions)),
                      if (s.remboursements > 0) ...[
                        _ligne(l.ventesDontRemboursees, formaterXaf(context, s.commissionsRemboursements)),
                        _ligne(l.ventesRembourse, formaterXaf(context, s.remboursements)),
                      ],
                      if (s.bonsPlateforme > 0) _ligne(l.adminBonsPlateforme, formaterXaf(context, s.bonsPlateforme)),
                      if (s.bonsRestaurants > 0)
                        _ligne(l.adminBonsRestaurants, formaterXaf(context, s.bonsRestaurants)),
                      _ligne(l.adminReservations, '${s.reservations}'),
                      _ligne(l.adminPartReservations, formaterXaf(context, s.reservationsCommissions)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Espace.e12),
              FilledButton.icon(
                onPressed: () {
                  final b = _periode.bornes();
                  rapportTelecharge(
                    context,
                    nomRapport('dschang', b),
                    () => ref.read(apiProvider).telechargerRapportGlobal(du: b.du, au: b.au),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(l.proTelechargerRapport),
              ),
              const SizedBox(height: Espace.e32),
              Text(l.adminAnnonce, style: titre(Typo.section)),
              const SizedBox(height: Espace.e4),
              Text(l.adminAnnonceAide, style: texte(13, couleur: Couleurs.gris)),
              const SizedBox(height: Espace.e12),
              Wrap(
                spacing: Espace.e8,
                runSpacing: Espace.e8,
                children: [
                  for (final c in CibleAnnonce.values)
                    Puce(libelle: _libelleCible(l, c), active: c == _cible, onTap: () => setState(() => _cible = c)),
                ],
              ),
              const SizedBox(height: Espace.e12),
              TextField(controller: _titreFr, onChanged: (_) => setState(() {}), decoration: champ(l.adminTitreFr)),
              const SizedBox(height: Espace.e8),
              TextField(controller: _titreEn, onChanged: (_) => setState(() {}), decoration: champ(l.adminTitreEn)),
              const SizedBox(height: Espace.e8),
              TextField(
                controller: _texteFr,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: champ(l.adminTexteFr),
              ),
              const SizedBox(height: Espace.e8),
              TextField(
                controller: _texteEn,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: champ(l.adminTexteEn),
              ),
              const SizedBox(height: Espace.e16),
              ElevatedButton(
                onPressed: _annonceValide && !_envoi ? _publier : null,
                child: Text(l.adminPublierAnnonce),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _ligne(String libelle, String valeur) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(libelle, style: texte(14))),
        Text(valeur, style: texte(14, graisse: 700)),
      ],
    ),
  );
}
