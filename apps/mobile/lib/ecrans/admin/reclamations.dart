import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/photos.dart';
import '../client/reclamation.dart' show libelleMotifReclamation;
import '../livreur/probleme_course.dart' show libelleProbleme;
import '../pro/commun_pro.dart';

final reclamationsAdminProvider = FutureProvider.autoDispose.family<List<ReclamationAdmin>, StatutReclamation?>(
  (ref, s) => ref.watch(apiProvider).listerReclamationsAdmin(statut: s),
);

/// 33 · Réclamations des clients : les deux versions, les preuves, puis la décision.
class EcranReclamationsAdmin extends ConsumerStatefulWidget {
  const EcranReclamationsAdmin({super.key});

  @override
  ConsumerState<EcranReclamationsAdmin> createState() => _EtatReclamations();
}

class _EtatReclamations extends ConsumerState<EcranReclamationsAdmin> {
  StatutReclamation? _statut = StatutReclamation.ouverte;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnTeteSimple(intitule: l.adminReclamations),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
            child: Wrap(
              spacing: Espace.e8,
              children: [
                for (final (s, libelle) in [
                  (StatutReclamation.ouverte, l.adminReclamationsOuvertes),
                  (null, l.adminFiltreToutes),
                ])
                  Puce(libelle: libelle, active: s == _statut, onTap: () => setState(() => _statut = s)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(reclamationsAdminProvider(_statut).future),
              child: asynchrone(
                context,
                ref.watch(reclamationsAdminProvider(_statut)),
                () => ref.invalidate(reclamationsAdminProvider(_statut)),
                (rs) => ListView(
                  padding: const EdgeInsets.all(Espace.e16),
                  children: [
                    if (rs.isEmpty)
                      VidePro(
                        icone: Icons.flag_outlined,
                        titreVide: l.adminReclamationsVide,
                        aide: l.adminReclamationsVideAide,
                      ),
                    for (final r in rs) _CarteReclamation(r: r),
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

class _CarteReclamation extends ConsumerWidget {
  const _CarteReclamation({required this.r});
  final ReclamationAdmin r;

  Future<void> _trancher(BuildContext context, WidgetRef ref, bool acceptee) async {
    final l = AppLocalizations.of(context);
    final fait = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FeuilleDecision(r: r, acceptee: acceptee),
    );
    if (fait != true || !context.mounted) return;
    ref.invalidate(reclamationsAdminProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.adminDecisionEnregistree)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final k = r.course;
    final x = r.reclamation;
    final p = k.probleme;
    final ouverte = x.statut == StatutReclamation.ouverte;
    final gris = texte(13, couleur: Couleurs.gris);
    return CartePro(
      miseEnAvant: ouverte,
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text([?k.numeroCommande, ?k.restaurantNom].join(' · '), style: texte(15, graisse: 700))),
              Text(DateFormat('d MMM · HH:mm', l.localeName).format(x.creeLe.toLocal()), style: gris),
            ],
          ),
          const SizedBox(height: Espace.e8),
          Text(libelleMotifReclamation(l, x.motif), style: texte(15, graisse: 600, couleur: Couleurs.pimentTexte)),
          if (x.description != null) Text('« ${x.description} »', style: texte(14)),
          Text(l.adminReclamationClient('${r.signalementsClient}'), style: gris),
          if (k.telephoneClient != null) SelectableText(k.telephoneClient!, style: gris),
          const Divider(height: Espace.e24),
          Text(l.adminReclamationLivreur, style: texte(13, graisse: 700)),
          Text(
            p == null || p.statut == StatutProbleme.resolu
                ? l.adminReclamationRemise
                : [
                    libelleProbleme(l, p.type),
                    p.distanceMetres == null
                        ? l.adminReclamationSansDistance
                        : l.adminReclamationDistance('${p.distanceMetres}'),
                  ].join(', '),
            style: texte(14),
          ),
          if (k.livreurNom != null)
            Text(l.adminReclamationAntecedents(k.livreurNom!, '${r.nonRemisesLivreur}'), style: gris),
          if (k.livreurTelephone != null) SelectableText(k.livreurTelephone!, style: gris),
          if (p?.photoUrl != null || x.photoUrl != null) ...[
            const SizedBox(height: Espace.e12),
            Wrap(
              spacing: Espace.e12,
              children: [
                if (p?.photoUrl != null) PhotoPrivee(url: p!.photoUrl!, libelle: l.photoLivreur),
                if (x.photoUrl != null) PhotoPrivee(url: x.photoUrl!, libelle: l.photoClient),
              ],
            ),
          ],
          const SizedBox(height: Espace.e12),
          if (!ouverte) ...[
            Text(
              x.statut == StatutReclamation.acceptee ? l.reclamationAcceptee : l.reclamationRefusee,
              style: texte(14, graisse: 700),
            ),
            if (x.reponse != null) Text(x.reponse!, style: texte(14)),
          ] else if (k.statut == StatutCourse.recuperee)
            Text(l.adminReclamationEnCours, style: gris)
          else
            PaireBoutons(
              secondaire: l.adminReclamationRefuser,
              onSecondaire: () => _trancher(context, ref, false),
              principal: l.adminReclamationAccepter,
              onPrincipal: () => _trancher(context, ref, true),
            ),
        ],
      ),
    );
  }
}

class _FeuilleDecision extends ConsumerStatefulWidget {
  const _FeuilleDecision({required this.r, required this.acceptee});
  final ReclamationAdmin r;
  final bool acceptee;

  @override
  ConsumerState<_FeuilleDecision> createState() => _EtatFeuilleDecision();
}

class _EtatFeuilleDecision extends ConsumerState<_FeuilleDecision> {
  final _reponse = TextEditingController();
  late final _commande = ref.read(apiProvider).lireCommande(widget.r.course.commandeId);
  bool _rembourser = false;
  bool _retirerGain = false;
  bool _enCours = false;

  @override
  void dispose() {
    _reponse.dispose();
    super.dispose();
  }

  Future<void> _confirmer() async {
    setState(() => _enCours = true);
    final reponse = _reponse.text.trim();
    final ok = await executer(
      context,
      () => ref
          .read(apiProvider)
          .trancherReclamation(
            widget.r.reclamation.id,
            acceptee: widget.acceptee,
            reponse: reponse.isEmpty ? null : reponse,
            rembourser: _rembourser,
            retirerGain: _retirerGain,
          ),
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
            Text(widget.acceptee ? l.adminReclamationAccepter : l.adminReclamationRefuser, style: titre(Typo.section)),
            const SizedBox(height: Espace.e12),
            if (widget.acceptee) ...[
              if (widget.r.modePaiement == ModePaiement.especes)
                Text(l.adminReclamationEspeces, style: texte(13, couleur: Couleurs.gris))
              else
                FutureBuilder(
                  future: _commande,
                  builder: (context, c) => c.data?.statutPaiement == StatutPaiementCommande.reussi
                      ? SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            l.adminReclamationRembourser(formaterXaf(context, c.data!.total)),
                            style: texte(15, graisse: 600),
                          ),
                          value: _rembourser,
                          onChanged: (v) => setState(() => _rembourser = v),
                        )
                      : const SizedBox.shrink(),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.adminReclamationRetirerGain, style: texte(15, graisse: 600)),
                value: _retirerGain,
                onChanged: (v) => setState(() => _retirerGain = v),
              ),
              const SizedBox(height: Espace.e8),
            ],
            TextField(
              controller: _reponse,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l.adminReclamationReponse),
            ),
            const SizedBox(height: Espace.e12),
            ElevatedButton(onPressed: _enCours ? null : _confirmer, child: Text(l.actionConfirmer)),
          ],
        ),
      ),
    );
  }
}
