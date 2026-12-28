import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../pro/commun_pro.dart';
import 'courses.dart';

/// Toutes les courses du livreur, quel que soit leur statut, les plus récentes d'abord.
final toutesCoursesProvider = FutureProvider.autoDispose<List<Course>>((ref) async {
  final ks = await ref.watch(apiProvider).listerMesCourses();
  return [...ks]..sort((a, b) => dateCourse(b).compareTo(dateCourse(a)));
});

/// Dernier changement de statut de la course (ou une date ancienne sans historique).
DateTime dateCourse(Course k) => k.historique.isEmpty ? DateTime(2000) : k.historique.last.le;

enum _Filtre { toutes, enCours, livrees, annulees }

/// 23 · Toutes mes courses : proposées, en cours, livrées et annulées.
class EcranToutesCourses extends ConsumerStatefulWidget {
  const EcranToutesCourses({super.key});

  @override
  ConsumerState<EcranToutesCourses> createState() => _EtatToutesCourses();
}

class _EtatToutesCourses extends ConsumerState<EcranToutesCourses> {
  _Filtre _filtre = _Filtre.toutes;

  bool _garde(Course k) => switch (_filtre) {
    _Filtre.toutes => true,
    _Filtre.enCours => const [
      StatutCourse.aAttribuer,
      StatutCourse.proposee,
      StatutCourse.acceptee,
      StatutCourse.recuperee,
    ].contains(k.statut),
    _Filtre.livrees => k.statut == StatutCourse.livree,
    _Filtre.annulees => k.statut == StatutCourse.annulee || k.statut == StatutCourse.nonRemise,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final courses = ref.watch(toutesCoursesProvider);
    String libelle(_Filtre f) => switch (f) {
      _Filtre.toutes => l.adminFiltreToutes,
      _Filtre.enCours => l.commandesEnCours,
      _Filtre.livrees => l.livreurFiltreLivrees,
      _Filtre.annulees => l.livreurFiltreAnnulees,
    };
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnTeteSimple(intitule: l.livreurToutesCourses),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
              children: [
                for (final f in _Filtre.values) ...[
                  Puce(libelle: libelle(f), active: f == _filtre, onTap: () => setState(() => _filtre = f)),
                  const SizedBox(width: Espace.e8),
                ],
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(toutesCoursesProvider.future),
              child: asynchrone(context, courses, () => ref.invalidate(toutesCoursesProvider), (ks) {
                final liste = ks.where(_garde).toList();
                if (liste.isEmpty) {
                  return ListView(
                    children: [
                      VidePro(
                        icone: Icons.two_wheeler_outlined,
                        titreVide: l.livreurAucuneCourse,
                        aide: l.livreurToutesCoursesVideAide,
                      ),
                    ],
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(Espace.e16),
                  children: [
                    for (final k in liste)
                      CartePro(
                        onTap: () async {
                          await context.push('/livreur/courses/${k.id}');
                          ref.invalidate(toutesCoursesProvider);
                        },
                        enfant: _LigneCourse(course: k),
                      ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _LigneCourse extends StatelessWidget {
  const _LigneCourse({required this.course});
  final Course course;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final k = course;
    final (fond, encre) = switch (k.statut) {
      StatutCourse.livree => (Couleurs.feuilleClair, Couleurs.feuilleTexte),
      StatutCourse.annulee => (Couleurs.brume, Couleurs.gris),
      StatutCourse.proposee ||
      StatutCourse.aAttribuer ||
      StatutCourse.nonRemise => (Couleurs.safranClair, const Color(0xFF7A5200)),
      _ => (Couleurs.indigoClair, Couleurs.indigo),
    };
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [?k.restaurantNom, ?k.numeroCommande].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: texte(15, graisse: 700),
              ),
              if (k.historique.isNotEmpty)
                Text(
                  DateFormat('d MMM · HH:mm', l.localeName).format(dateCourse(k).toLocal()),
                  style: texte(13, couleur: Couleurs.gris),
                ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Etiquette(libelle: libelleStatutCourse(l, k.statut), fond: fond, couleur: encre),
            if ((k.fraisLivraison ?? 0) > 0) ...[
              const SizedBox(height: Espace.e4),
              Text(formaterXaf(context, k.fraisLivraison!), style: texte(14, graisse: 700)),
            ],
          ],
        ),
      ],
    );
  }
}
