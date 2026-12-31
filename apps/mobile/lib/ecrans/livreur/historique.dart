import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart' show OperateurMobileMoney;
import '../../api/modeles_sprint2.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../client/commun_client.dart' show libelleDe;
import '../avis/notes_livreur.dart';
import '../pro/commun_pro.dart';
import '../restaurateur/livreurs.dart' show libelleMoyen;
import 'courses.dart';
import 'gain_course.dart';

final gainsProvider = FutureProvider.autoDispose.family<Gains, Periode>((ref, p) {
  final b = p.bornes();
  return ref.watch(apiProvider).lireMesGains(du: b.du, au: b.au);
});

/// Courses terminées (livrées ou annulées) de la période, les plus récentes d'abord.
final coursesTermineesProvider = FutureProvider.autoDispose.family<List<Course>, Periode>((ref, p) async {
  final b = p.bornes();
  final ks = await ref.watch(apiProvider).listerMesCourses(enCours: false);
  DateTime fin(Course k) => k.historique.isEmpty ? DateTime(2000) : k.historique.last.le;
  String jour(Course k) => fin(k).toLocal().toIso8601String().substring(0, 10);
  return ks.where((k) => jour(k).compareTo(b.du) >= 0 && jour(k).compareTo(b.au) <= 0).toList()
    ..sort((a, c) => fin(c).compareTo(fin(a)));
});

/// 22 · Historique et gains.
class EcranHistoriqueLivreur extends ConsumerStatefulWidget {
  const EcranHistoriqueLivreur({super.key});

  @override
  ConsumerState<EcranHistoriqueLivreur> createState() => _EtatHistorique();
}

class _EtatHistorique extends ConsumerState<EcranHistoriqueLivreur> {
  Periode _periode = Periode.semaine;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final gains = ref.watch(gainsProvider(_periode));
    final courses = ref.watch(coursesTermineesProvider(_periode));
    final cat = ref.watch(categoriesProvider).value;
    return Column(
      children: [
        TitreEcranPro(intitule: l.livreurHistorique),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(gainsProvider(_periode));
              ref.invalidate(coursesTermineesProvider(_periode));
              await ref.read(coursesTermineesProvider(_periode).future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e24),
              children: [
                SelecteurPeriode(valeur: _periode, onChanged: (p) => setState(() => _periode = p)),
                const SizedBox(height: Espace.e16),
                asynchrone(context, gains, () => ref.invalidate(gainsProvider(_periode)), (g) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(Espace.e16),
                        decoration: BoxDecoration(
                          color: Couleurs.indigo,
                          borderRadius: BorderRadius.circular(Rayons.carte),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.livreurGains, style: texte(13, graisse: 500, couleur: texteSurIndigo)),
                            const SizedBox(height: Espace.e4),
                            Text(
                              formaterXaf(context, g.total),
                              style: titre(30, graisse: 800, couleur: Couleurs.blanc),
                            ),
                            const SizedBox(height: Espace.e4),
                            Text(
                              l.livreurEspecesEncaissees(formaterXaf(context, g.especesEncaissees)),
                              style: texte(13, couleur: texteSurIndigo),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Espace.e12),
                      for (final (libelle, montant) in [
                        (l.gainsVerse, g.verse),
                        (l.gainsEnAttente, g.enAttente),
                        (l.gainsARemettre, g.especesARemettre),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: Espace.e4),
                          child: Row(
                            children: [
                              Expanded(child: Text(libelle, style: texte(14))),
                              const SizedBox(width: Espace.e12),
                              Text(formaterXaf(context, montant), style: texte(15, graisse: 700)),
                            ],
                          ),
                        ),
                      if (g.parRestaurant.isNotEmpty) ...[
                        titreSection(l.livreurParRestaurant),
                        for (final r in g.parRestaurant)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: Espace.e8),
                            child: Row(
                              children: [
                                Expanded(child: Text(r.restaurantNom ?? '', style: texte(15, graisse: 600))),
                                Text(l.livreurNombreCourses(r.courses), style: texte(13, couleur: Couleurs.gris)),
                                const SizedBox(width: Espace.e12),
                                Text(formaterXaf(context, r.gains), style: texte(15, graisse: 700)),
                              ],
                            ),
                          ),
                      ],
                    ],
                  );
                }),
                const SizedBox(height: Espace.e16),
                const LienMesNotes(),
                titreSection(l.livreurCoursesTerminees),
                asynchrone(context, courses, () => ref.invalidate(coursesTermineesProvider(_periode)), (ks) {
                  if (ks.isEmpty) {
                    return VidePro(
                      icone: Icons.history_rounded,
                      titreVide: l.livreurHistoriqueVide,
                      aide: l.livreurHistoriqueVideAide,
                    );
                  }
                  return Column(
                    children: [
                      for (final k in ks)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: Espace.e12),
                          decoration: const BoxDecoration(
                            border: Border(bottom: BorderSide(color: Couleurs.ligne)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(k.numeroCommande ?? '', style: texte(15, graisse: 700)),
                                    Text(
                                      '${k.restaurantNom ?? ''} → ${libelleDe(cat?.quartiers, k.quartier ?? '', l.localeName)}',
                                      style: texte(13, couleur: Couleurs.gris),
                                    ),
                                    if (k.historique.isNotEmpty)
                                      Text(ilYA(l, k.historique.last.le), style: texte(12, couleur: Couleurs.gris)),
                                    if (etatGain(context, k.gain) case final etat?) Text(etat, style: texte(12)),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Etiquette(
                                    libelle: libelleStatutCourse(l, k.statut),
                                    fond: k.statut == StatutCourse.livree ? Couleurs.feuilleClair : Couleurs.brume,
                                    couleur: k.statut == StatutCourse.livree ? Couleurs.feuilleTexte : Couleurs.gris,
                                  ),
                                  const SizedBox(height: Espace.e4),
                                  if (k.statut == StatutCourse.livree ||
                                      (k.statut == StatutCourse.nonRemise &&
                                          k.probleme?.statut != StatutProbleme.annule))
                                    Text(
                                      '+ ${formaterXaf(context, k.fraisLivraison ?? 0)}',
                                      style: texte(14, graisse: 700, couleur: Couleurs.feuilleTexte),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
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

/// Profil du livreur : moyen, restaurants partenaires, puis le profil commun.
class EcranProfilLivreur extends ConsumerWidget {
  const EcranProfilLivreur({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = ref.watch(monProfilLivreurProvider).value;
    return ProfilPro(
      lignes: [
        if (p != null) ...[
          if (p.moyen != null) ...[
            Text(l.livreurMoyen, style: texte(13, couleur: Couleurs.gris)),
            Text(libelleMoyen(l, p.moyen!), style: texte(15, graisse: 600)),
            const SizedBox(height: Espace.e16),
          ],
          Text(l.momoTitre, style: texte(13, couleur: Couleurs.gris)),
          Row(
            children: [
              Expanded(
                child: Text(switch (p.dossier.mobileMoney) {
                  null => l.momoManquant,
                  final m =>
                    '${m.operateur == OperateurMobileMoney.mtn ? l.operateurMtn : l.operateurOrange} · ${m.numero}',
                }, style: texte(15, graisse: 600)),
              ),
              TextButton(
                onPressed: () => modifierMobileMoney(context, ref, p),
                child: Text(p.dossier.mobileMoney == null ? l.momoAjouter : l.actionModifier),
              ),
            ],
          ),
          const SizedBox(height: Espace.e16),
          const LienMesNotes(),
          const SizedBox(height: Espace.e4),
          Text(l.livreurRestaurantsPartenaires, style: texte(13, couleur: Couleurs.gris)),
          const SizedBox(height: Espace.e4),
          if (p.restaurants.isEmpty)
            Text(l.livreurAucunPartenaire, style: texte(15))
          else
            Wrap(
              spacing: Espace.e8,
              runSpacing: Espace.e8,
              children: [for (final r in p.restaurants) Puce(libelle: r.restaurantNom ?? r.restaurantId)],
            ),
          const SizedBox(height: Espace.e12),
          OutlinedButton.icon(
            onPressed: () => context.push('/livreur/restaurants'),
            icon: const Icon(Icons.storefront_outlined),
            label: Text(l.travaillerTitre),
          ),
          const SizedBox(height: Espace.e24),
        ],
      ],
    );
  }
}
