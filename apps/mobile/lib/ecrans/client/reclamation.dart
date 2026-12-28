import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../etat/localisation.dart' show courseSuivieProvider;
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/photos.dart';

String libelleMotifReclamation(AppLocalizations l, MotifReclamation m) => switch (m) {
  MotifReclamation.nonRecue => l.reclamationNonRecue,
  MotifReclamation.incomplete => l.reclamationIncomplete,
  MotifReclamation.mauvaisEtat => l.reclamationMauvaisEtat,
  MotifReclamation.signalementInjuste => l.reclamationInjuste,
  MotifReclamation.autre => l.reclamationAutre,
};

/// Le livreur a signalé un problème et attend : le client doit donner son code avant l'échéance.
class AlerteLivreurAttend extends ConsumerWidget {
  const AlerteLivreurAttend({super.key, required this.commandeId});
  final String commandeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = ref.watch(courseSuivieProvider(commandeId)).value?.probleme;
    if (p?.statut != StatutProbleme.attente) return const SizedBox.shrink();
    final heure = DateFormat.Hm(l.localeName).format(p!.echeance.toLocal());
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(top: Espace.e16),
        padding: const EdgeInsets.all(Espace.e14),
        decoration: BoxDecoration(color: Couleurs.pimentClair, borderRadius: BorderRadius.circular(Rayons.bouton)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.suiviAttenteTitre, style: texte(16, graisse: 700, couleur: Couleurs.pimentTexte)),
            const SizedBox(height: Espace.e4),
            Text(
              p.type == TypeProbleme.clientAbsent ? l.suiviAttenteAbsent(heure) : l.suiviAttenteCode(heure),
              style: texte(14),
            ),
          ],
        ),
      ),
    );
  }
}

/// Livraison close sans remise : ce que dit le livreur et ce que cela change pour le client.
class ExplicationNonRemise extends ConsumerWidget {
  const ExplicationNonRemise({super.key, required this.commandeId});
  final String commandeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = ref.watch(courseSuivieProvider(commandeId)).value?.probleme;
    final annule = p?.statut == StatutProbleme.annule;
    return Container(
      padding: const EdgeInsets.all(Espace.e14),
      decoration: BoxDecoration(
        color: annule ? Couleurs.feuilleClair : Couleurs.pimentClair,
        borderRadius: BorderRadius.circular(Rayons.bouton),
      ),
      child: Text(
        annule
            ? l.suiviNonRemiseAnnulee
            : [
                if (p != null)
                  switch (p.type) {
                    TypeProbleme.clientAbsent => l.suiviNonRemiseAbsent,
                    TypeProbleme.codeRefuse => l.suiviNonRemiseCode,
                    TypeProbleme.repasPris => l.suiviNonRemisePris,
                  },
                l.suiviNonRemiseRegle,
              ].join('\n\n'),
        style: texte(14, graisse: 500, couleur: annule ? Couleurs.feuilleTexte : Couleurs.pimentTexte),
      ),
    );
  }
}

/// Bouton « Signaler un problème », puis l'état de la réclamation et la réponse de l'admin.
class BlocReclamation extends ConsumerWidget {
  const BlocReclamation({super.key, required this.commande});
  final Commande commande;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final k = ref.watch(courseSuivieProvider(commande.id)).value;
    if (k == null) return const SizedBox.shrink();
    final r = k.reclamation;
    if (r == null) {
      final fin = commande.statut.estFinal && commande.historique.isNotEmpty ? commande.historique.last.le : null;
      if (fin != null && DateTime.now().difference(fin) > const Duration(days: 7)) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: Espace.e16),
        child: OutlinedButton.icon(
          onPressed: () async {
            final envoyee = await showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => _FeuilleReclamation(commandeId: commande.id, conteste: k.probleme != null),
            );
            if (envoyee == true) ref.invalidate(courseSuivieProvider(commande.id));
          },
          icon: const Icon(Icons.flag_outlined, size: 20),
          label: Text(commande.statut == StatutCommande.nonRemise ? l.reclamationContester : l.reclamationOuvrir),
        ),
      );
    }
    final (intitule, fond, encre) = switch (r.statut) {
      StatutReclamation.ouverte => (l.reclamationOuverte, Couleurs.indigoClair, Couleurs.indigo),
      StatutReclamation.acceptee => (l.reclamationAcceptee, Couleurs.feuilleClair, Couleurs.feuilleTexte),
      StatutReclamation.refusee => (l.reclamationRefusee, Couleurs.brume, Couleurs.encre),
    };
    return Container(
      margin: const EdgeInsets.only(top: Espace.e16),
      padding: const EdgeInsets.all(Espace.e14),
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(Rayons.bouton)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(intitule, style: texte(15, graisse: 700, couleur: encre)),
          Text(libelleMotifReclamation(l, r.motif), style: texte(13, couleur: Couleurs.gris)),
          if (r.statut == StatutReclamation.ouverte) Text(l.reclamationOuverteAide, style: texte(14)),
          if (r.reponse != null) ...[const SizedBox(height: Espace.e4), Text(r.reponse!, style: texte(14))],
          if (r.remboursee) Text(l.reclamationRemboursee, style: texte(14, graisse: 600)),
        ],
      ),
    );
  }
}

class _FeuilleReclamation extends ConsumerStatefulWidget {
  const _FeuilleReclamation({required this.commandeId, required this.conteste});
  final String commandeId;

  /// Le livreur a signalé un problème : le client peut dire que c'est faux.
  final bool conteste;

  @override
  ConsumerState<_FeuilleReclamation> createState() => _EtatFeuilleReclamation();
}

class _EtatFeuilleReclamation extends ConsumerState<_FeuilleReclamation> {
  late MotifReclamation? _motif = widget.conteste ? MotifReclamation.signalementInjuste : null;
  final _description = TextEditingController();
  PhotoChoisie? _photo;
  String? _photoUrl;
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
    if (_motif == MotifReclamation.autre && description.isEmpty) {
      return setState(() => _erreur = l.reclamationDescriptionRequise);
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final api = ref.read(apiProvider);
      if (_photo != null) {
        _photoUrl ??= await api.envoyerImage(_photo!.octets, type: _photo!.type, privee: true);
      }
      await api.reclamerCommande(
        widget.commandeId,
        motif: _motif!,
        description: description.isEmpty ? null : description,
        photoUrl: _photoUrl,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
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
            Text(l.reclamationTitre, style: titre(Typo.section)),
            const SizedBox(height: Espace.e4),
            Text(l.reclamationAide, style: texte(13, couleur: Couleurs.gris)),
            const SizedBox(height: Espace.e12),
            Wrap(
              spacing: Espace.e8,
              runSpacing: Espace.e8,
              children: [
                for (final m in MotifReclamation.values)
                  if (widget.conteste || m != MotifReclamation.signalementInjuste)
                    Puce(
                      libelle: libelleMotifReclamation(l, m),
                      active: m == _motif,
                      onTap: () => setState(() => _motif = m),
                    ),
              ],
            ),
            const SizedBox(height: Espace.e16),
            TextField(
              controller: _description,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l.reclamationDescription),
            ),
            const SizedBox(height: Espace.e8),
            Align(
              alignment: Alignment.centerLeft,
              child: CasePhoto(
                libelle: l.reclamationPhoto,
                locale: _photo,
                onChoisir: _enCours
                    ? null
                    : () async {
                        final p = await demanderPhoto(context, ref);
                        if (p != null && mounted) {
                          setState(() {
                            _photo = p;
                            _photoUrl = null;
                          });
                        }
                      },
              ),
            ),
            if (_erreur != null) ...[
              const SizedBox(height: Espace.e12),
              Text(_erreur!, style: texte(13, graisse: 600, couleur: Couleurs.pimentTexte)),
            ],
            const SizedBox(height: Espace.e16),
            FilledButton(onPressed: _enCours || _motif == null ? null : _envoyer, child: Text(l.reclamationEnvoyer)),
          ],
        ),
      ),
    );
  }
}
