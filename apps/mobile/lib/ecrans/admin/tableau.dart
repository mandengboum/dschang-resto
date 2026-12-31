import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/adaptatif.dart';
import '../../ui/notifications.dart';
import '../client/onglets_a_venir.dart' show couleursStatutCommande;
import '../connexion.dart';
import '../pro/commun_pro.dart';
import '../restaurateur/ventes.dart' show BarresJours;
import 'gestion.dart' show SegmentComptes, segmentComptesProvider;
import 'avertissements.dart';
import 'moderation.dart';
import 'reclamations.dart';

final statsGlobalesProvider = FutureProvider.autoDispose.family<Statistiques, Periode>((ref, p) {
  final b = p.bornes();
  return ref.watch(apiProvider).lireStatistiquesGlobales(du: b.du, au: b.au);
});

final restaurantsAdminProvider = FutureProvider.autoDispose.family<List<Restaurant>, StatutRestaurant?>(
  (ref, s) => ref.watch(apiProvider).listerRestaurantsAdmin(statut: s),
);

final livreursAdminProvider = FutureProvider.autoDispose.family<List<Livreur>, StatutLivreur?>(
  (ref, s) => ref.watch(apiProvider).listerLivreursAdmin(statut: s),
);

String libelleStatutCommandeCourt(AppLocalizations l, StatutCommande s) => switch (s) {
  StatutCommande.recue => l.adminStatutRecue,
  StatutCommande.acceptee => l.adminStatutAcceptee,
  StatutCommande.enPreparation => l.adminStatutEnPreparation,
  StatutCommande.prete => l.adminStatutPrete,
  StatutCommande.enRoute => l.adminStatutEnRoute,
  StatutCommande.livree => l.proStatutLivree,
  StatutCommande.servie => l.adminStatutServie,
  StatutCommande.refusee => l.adminStatutRefusee,
  StatutCommande.annulee => l.proStatutAnnulee,
  StatutCommande.nonRemise => l.nonRemiseCourt,
};

/// 30 · Tableau de bord (mobile) de l'administrateur.
class EcranTableauAdmin extends ConsumerStatefulWidget {
  const EcranTableauAdmin({super.key});

  @override
  ConsumerState<EcranTableauAdmin> createState() => _EtatTableauAdmin();
}

class _EtatTableauAdmin extends ConsumerState<EcranTableauAdmin> {
  Periode _periode = Periode.semaine;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final stats = ref.watch(statsGlobalesProvider(_periode));
    final restosAttente = ref.watch(restaurantsAdminProvider(StatutRestaurant.enAttente)).value?.length ?? 0;
    final livreursAttente = ref.watch(livreursAdminProvider(StatutLivreur.enAttente)).value?.length ?? 0;

    final reclamations = ref.watch(reclamationsAdminProvider(StatutReclamation.ouverte)).value?.length ?? 0;
    final retards = ref.watch(avertissementsAdminProvider(true)).value?.length ?? 0;

    final signales = ref.watch(contenusAModererProvider(VueModeration.signales)).value?.length ?? 0;

    return Column(
      children: [
        EnTetePro(
          fond: Couleurs.indigoNuit,
          surtitre: l.adminEspace,
          intitule: l.adminTableauTitre,
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BasculeLangue(),
              if (!estLarge(context)) ...[
                const SizedBox(width: Espace.e8),
                const BoutonNotifications(espace: Role.admin),
              ],
            ],
          ),
          bas: Wrap(
            spacing: Espace.e8,
            children: [
              for (final p in Periode.values)
                _PucePeriode(libelle: p.libelle(l), active: p == _periode, onTap: () => setState(() => _periode = p)),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () {
              ref.invalidate(reclamationsAdminProvider);
              ref.invalidate(contenusAModererProvider);
              return ref.refresh(statsGlobalesProvider(_periode).future);
            },
            child: ListView(
              padding: const EdgeInsets.all(Espace.e16),
              children: [
                asynchrone(context, stats, () => ref.invalidate(statsGlobalesProvider(_periode)), (s) {
                  final parStatut = <StatutCommande, int>{
                    for (final st in StatutCommande.values)
                      if ((s.commandesParStatut[st.valeur] as num? ?? 0) > 0)
                        st: (s.commandesParStatut[st.valeur] as num).toInt(),
                  };
                  final maxStatut = parStatut.values.fold(0, (m, v) => v > m ? v : m);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: Espace.e8,
                        crossAxisSpacing: Espace.e8,
                        childAspectRatio: 1.9,
                        children: [
                          TuileChiffre(valeur: '${s.commandes}', libelle: l.adminTuileCommandes),
                          TuileChiffre(
                            valeur: '${s.restaurantsActifs ?? 0}',
                            libelle: l.adminTuileRestaurants(restosAttente),
                          ),
                          TuileChiffre(valeur: formaterXaf(context, s.chiffreAffaires), libelle: l.proChiffreAffaires),
                          TuileChiffre(
                            valeur: formaterXaf(context, s.commissions),
                            libelle: l.adminTuileCommissions,
                            couleur: Couleurs.indigo,
                          ),
                        ],
                      ),
                      if (s.remboursements > 0) ...[
                        const SizedBox(height: Espace.e8),
                        Text(
                          l.adminRembourseLigne(
                            formaterXaf(context, s.remboursements),
                            formaterXaf(context, s.commissionsRemboursements),
                          ),
                          style: texte(13, couleur: Couleurs.gris),
                        ),
                      ],
                      if (restosAttente > 0 ||
                          livreursAttente > 0 ||
                          reclamations > 0 ||
                          retards > 0 ||
                          signales > 0) ...[
                        titreSection(l.adminATraiter),
                        if (signales > 0)
                          _Raccourci(
                            icone: Icons.outlined_flag_rounded,
                            libelle: l.moderationASupprimer(signales),
                            onTap: () => context.push('/admin/avis'),
                          ),
                        if (reclamations > 0)
                          _Raccourci(
                            icone: Icons.flag_outlined,
                            libelle: l.adminReclamationsATraiter(reclamations),
                            onTap: () => context.push('/admin/reclamations'),
                          ),
                        if (retards > 0)
                          _Raccourci(
                            icone: Icons.timer_outlined,
                            libelle: l.adminAvertissementsATraiter(retards),
                            onTap: () => context.push('/admin/avertissements'),
                          ),
                        if (restosAttente > 0)
                          _Raccourci(
                            icone: Icons.storefront_outlined,
                            libelle: l.adminRestaurantsAValider(restosAttente),
                            onTap: () => context.go('/admin/restaurants'),
                          ),
                        if (livreursAttente > 0)
                          _Raccourci(
                            icone: Icons.two_wheeler_outlined,
                            libelle: l.adminLivreursAValider(livreursAttente),
                            onTap: () {
                              ref.read(segmentComptesProvider.notifier).choisir(SegmentComptes.livreurs);
                              context.go('/admin/comptes');
                            },
                          ),
                      ],
                      if (reclamations == 0 || retards == 0)
                        Wrap(
                          alignment: WrapAlignment.end,
                          children: [
                            if (retards == 0)
                              TextButton.icon(
                                onPressed: () => context.push('/admin/avertissements'),
                                icon: const Icon(Icons.timer_outlined, size: 18),
                                label: Text(l.adminAvertissements),
                              ),
                            if (reclamations == 0)
                              TextButton.icon(
                                onPressed: () => context.push('/admin/reclamations'),
                                icon: const Icon(Icons.flag_outlined, size: 18),
                                label: Text(l.adminReclamations),
                              ),
                          ],
                        ),
                      titreSection(
                        l.adminCommandesParStatut,
                        action: TextButton(
                          onPressed: () => context.push('/admin/commandes'),
                          child: Text(l.adminVoirCommandes),
                        ),
                      ),
                      if (parStatut.isEmpty)
                        Text(l.proAucuneVente, style: texte(14, couleur: Couleurs.gris))
                      else
                        for (final e in parStatut.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 110,
                                  child: Text(libelleStatutCommandeCourt(l, e.key), style: texte(13)),
                                ),
                                Expanded(
                                  child: LayoutBuilder(
                                    builder: (_, c) => Align(
                                      alignment: Alignment.centerLeft,
                                      child: Container(
                                        height: 14,
                                        width: 8 + (c.maxWidth - 8) * e.value / maxStatut,
                                        decoration: BoxDecoration(
                                          color: couleursStatutCommande(e.key).$1 == Couleurs.brume
                                              ? Couleurs.ligne
                                              : couleursStatutCommande(e.key).$2.withValues(alpha: 0.75),
                                          borderRadius: BorderRadius.circular(7),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 36,
                                  child: Text('${e.value}', textAlign: TextAlign.right, style: texte(13, graisse: 700)),
                                ),
                              ],
                            ),
                          ),
                      titreSection(l.adminParMode),
                      for (final m in ModeCommande.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: Espace.e8),
                          child: Row(
                            children: [
                              Expanded(child: Text(libelleMode(l, m), style: texte(15, graisse: 600))),
                              Text(
                                l.adminNombreCommandes(((s.parMode[m.valeur] as Map?)?['nombre'] as num? ?? 0).toInt()),
                                style: texte(13, couleur: Couleurs.gris),
                              ),
                              const SizedBox(width: Espace.e12),
                              Text(
                                formaterXaf(context, ((s.parMode[m.valeur] as Map?)?['montant'] as num? ?? 0).toInt()),
                                style: texte(15, graisse: 700),
                              ),
                            ],
                          ),
                        ),
                      if (_periode != Periode.jour && s.parJour.isNotEmpty) ...[
                        titreSection(l.adminVentesParJour),
                        BarresJours(jours: s.parJour),
                      ],
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PucePeriode extends StatelessWidget {
  const _PucePeriode({required this.libelle, required this.active, required this.onTap});
  final String libelle;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    button: true,
    child: Material(
      color: active ? Couleurs.blanc : Couleurs.blanc.withValues(alpha: 0.14),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Espace.e8, horizontal: Espace.e14),
          child: Text(libelle, style: texte(13, graisse: 600, couleur: active ? Couleurs.indigo : Couleurs.blanc)),
        ),
      ),
    ),
  );
}

class _Raccourci extends StatelessWidget {
  const _Raccourci({required this.icone, required this.libelle, required this.onTap});
  final IconData icone;
  final String libelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CartePro(
    fond: Couleurs.safranClair,
    onTap: onTap,
    enfant: Row(
      children: [
        Icon(icone, color: const Color(0xFF7A5200)),
        const SizedBox(width: Espace.e12),
        Expanded(child: Text(libelle, style: texte(15, graisse: 700))),
        const Icon(Icons.chevron_right_rounded, color: Couleurs.gris),
      ],
    ),
  );
}
