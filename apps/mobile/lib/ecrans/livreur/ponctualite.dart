import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_retard.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../pro/commun_pro.dart';

final ponctualiteProvider = FutureProvider.autoDispose<Ponctualite>((ref) => ref.watch(apiProvider).lirePonctualite());

String libelleExcuse(AppLocalizations l, MotifExcuse m) => switch (m) {
  MotifExcuse.pluie => l.excusePluie,
  MotifExcuse.panne => l.excusePanne,
  MotifExcuse.accident => l.excuseAccident,
  MotifExcuse.client => l.excuseClient,
  MotifExcuse.autre => l.excuseAutre,
};

(String, Color, Color) aspectAvertissement(AppLocalizations l, StatutAvertissement s) => switch (s) {
  StatutAvertissement.actif => (l.avertissementActif, Couleurs.pimentClair, Couleurs.pimentTexte),
  StatutAvertissement.conteste => (l.avertissementConteste, Couleurs.safranClair, CouleursStatut.preparationTexte),
  StatutAvertissement.annule => (l.avertissementAnnule, Couleurs.feuilleClair, Couleurs.feuilleTexte),
  StatutAvertissement.solde => (l.avertissementSolde, Couleurs.brume, Couleurs.gris),
};

/// Avancement vers la prochaine prime.
class _Progression extends StatelessWidget {
  const _Progression(this.p);
  final Ponctualite p;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.ponctualiteAvancement(p.aLHeure, p.objectif), style: texte(15, graisse: 700)),
        const SizedBox(height: Espace.e8),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: (p.aLHeure / p.objectif).clamp(0, 1).toDouble(),
            minHeight: 6,
            color: Couleurs.feuille,
            backgroundColor: Couleurs.ligne,
          ),
        ),
        const SizedBox(height: Espace.e8),
        Text(l.ponctualitePrime(formaterXaf(context, p.montantPrime)), style: texte(13, couleur: Couleurs.gris)),
      ],
    );
  }
}

String _alerte(AppLocalizations l, Ponctualite p) => [
  l.avertissementsEnCours(p.avertissementsActifs),
  if (p.coursesParJour != null) l.avertissementLimite(p.coursesParJour!),
  if (p.seuilSuspension > 0) l.avertissementSeuil(p.seuilSuspension),
].join(' ');

/// Résumé sur l'écran des courses ; mène au détail.
class CartePonctualite extends ConsumerWidget {
  const CartePonctualite({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = ref.watch(ponctualiteProvider).value;
    if (p == null || (p.objectif == 0 && p.avertissements.isEmpty)) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titreSection(l.ponctualiteTitre),
        CartePro(
          miseEnAvant: p.avertissementsActifs > 0,
          onTap: () => context.push('/livreur/ponctualite'),
          enfant: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (p.objectif > 0) _Progression(p),
                    if (p.avertissementsActifs > 0) ...[
                      const SizedBox(height: Espace.e8),
                      Text(_alerte(l, p), style: texte(13, graisse: 600, couleur: Couleurs.pimentTexte)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: Espace.e8),
              const Icon(Icons.chevron_right_rounded, color: Couleurs.gris),
            ],
          ),
        ),
      ],
    );
  }
}

/// Primes et avertissements du livreur ; il peut donner la raison d'un grand retard.
class EcranPonctualite extends ConsumerWidget {
  const EcranPonctualite({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnTeteSimple(intitule: l.ponctualiteTitre),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(ponctualiteProvider.future),
              child: asynchrone(
                context,
                ref.watch(ponctualiteProvider),
                () => ref.invalidate(ponctualiteProvider),
                (p) => ListView(
                  padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e24),
                  children: [
                    if (p.objectif > 0) CartePro(enfant: _Progression(p)),
                    Text(l.ponctualiteRegle, style: texte(14, couleur: Couleurs.gris)),
                    titreSection(l.avertissementsTitre),
                    if (p.avertissementsActifs > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Espace.e12),
                        child: Text(_alerte(l, p), style: texte(14, graisse: 600, couleur: Couleurs.pimentTexte)),
                      ),
                    if (p.avertissements.isEmpty)
                      Text(l.avertissementsVide, style: texte(14))
                    else
                      for (final a in p.avertissements) _CarteAvertissement(a),
                    if (p.primes.isNotEmpty) ...[titreSection(l.primesTitre), for (final x in p.primes) _LignePrime(x)],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteAvertissement extends ConsumerWidget {
  const _CarteAvertissement(this.a);
  final Avertissement a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final (libelle, fond, encre) = aspectAvertissement(l, a.statut);
    return CartePro(
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(l.avertissementRetard(a.minutes), style: texte(15, graisse: 700))),
              Etiquette(libelle: libelle, fond: fond, couleur: encre),
            ],
          ),
          Text(
            DateFormat('d MMM · HH:mm', l.localeName).format(a.creeLe.toLocal()),
            style: texte(13, couleur: Couleurs.gris),
          ),
          if (a.motif != null) ...[
            const SizedBox(height: Espace.e8),
            Text([libelleExcuse(l, a.motif!), ?a.description].join(' : '), style: texte(14)),
          ],
          if (a.contestable) ...[
            const SizedBox(height: Espace.e12),
            OutlinedButton(
              onPressed: () async {
                final envoyee = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => _FeuilleRaison(a.id),
                );
                if (envoyee == true) ref.invalidate(ponctualiteProvider);
              },
              child: Text(l.avertissementExpliquer),
            ),
          ],
        ],
      ),
    );
  }
}

class _LignePrime extends StatelessWidget {
  const _LignePrime(this.p);
  final Prime p;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Espace.e8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(DateFormat('d MMMM', l.localeName).format(p.creeLe.toLocal()), style: texte(15, graisse: 600)),
                Text(switch (p.statut) {
                  StatutPrime.enCours => l.primeEnCours,
                  StatutPrime.bloque => l.primeBloquee,
                  StatutPrime.verse => l.primeVersee,
                }, style: texte(13, couleur: p.statut == StatutPrime.bloque ? Couleurs.pimentTexte : Couleurs.gris)),
              ],
            ),
          ),
          Text('+ ${formaterXaf(context, p.montant)}', style: texte(15, graisse: 700, couleur: Couleurs.feuilleTexte)),
        ],
      ),
    );
  }
}

class _FeuilleRaison extends ConsumerStatefulWidget {
  const _FeuilleRaison(this.avertissementId);
  final String avertissementId;

  @override
  ConsumerState<_FeuilleRaison> createState() => _EtatFeuilleRaison();
}

class _EtatFeuilleRaison extends ConsumerState<_FeuilleRaison> {
  final _description = TextEditingController();
  MotifExcuse? _motif;
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final l = AppLocalizations.of(context);
    final description = _description.text.trim();
    if (_motif == MotifExcuse.autre && description.isEmpty) {
      return setState(() => _erreur = l.excuseDescriptionRequise);
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    final ok = await executer(
      context,
      () => ref
          .read(apiProvider)
          .expliquerRetard(
            widget.avertissementId,
            motif: _motif!,
            description: description.isEmpty ? null : description,
          ),
      succes: l.excuseEnvoyee,
    );
    if (!mounted) return;
    ok ? Navigator.of(context).pop(true) : setState(() => _enCours = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
          children: [
            Text(l.excuseTitre, style: titre(Typo.section)),
            const SizedBox(height: Espace.e4),
            Text(l.excuseAide, style: texte(14, couleur: Couleurs.gris)),
            const SizedBox(height: Espace.e12),
            Wrap(
              spacing: Espace.e8,
              runSpacing: Espace.e8,
              children: [
                for (final m in MotifExcuse.values)
                  Puce(libelle: libelleExcuse(l, m), active: m == _motif, onTap: () => setState(() => _motif = m)),
              ],
            ),
            const SizedBox(height: Espace.e16),
            TextField(
              controller: _description,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l.excuseDescription, errorText: _erreur),
            ),
            const SizedBox(height: Espace.e12),
            ElevatedButton(onPressed: _motif == null || _enCours ? null : _envoyer, child: Text(l.excuseEnvoyer)),
          ],
        ),
      ),
    );
  }
}
