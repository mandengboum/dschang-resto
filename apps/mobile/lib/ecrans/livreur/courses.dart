import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/adaptatif.dart';
import '../../ui/notifications.dart';
import '../client/commun_client.dart' show libelleDe;
import '../pro/commun_pro.dart';
import 'gain_course.dart';
import 'ponctualite.dart';

final monProfilLivreurProvider = FutureProvider.autoDispose<Livreur>(
  (ref) => ref.watch(apiProvider).lireMonProfilLivreur(),
);

/// Courses proposées, acceptées ou récupérées (pas encore terminées).
final coursesActivesProvider = FutureProvider.autoDispose<List<Course>>(
  (ref) => ref.watch(apiProvider).listerMesCourses(enCours: true),
);

String libelleStatutCourse(AppLocalizations l, StatutCourse s) => switch (s) {
  StatutCourse.aAttribuer => l.livreurStatutAAttribuer,
  StatutCourse.proposee => l.livreurStatutProposee,
  StatutCourse.acceptee => l.livreurStatutAcceptee,
  StatutCourse.recuperee => l.livreurStatutRecuperee,
  StatutCourse.livree => l.proStatutLivree,
  StatutCourse.annulee => l.proStatutAnnulee,
  StatutCourse.nonRemise => l.nonRemiseCourt,
};

/// 20 · Courses du livreur : disponibilité, course en cours, courses proposées.
class EcranCoursesLivreur extends ConsumerWidget {
  const EcranCoursesLivreur({super.key});

  Future<void> _disponible(BuildContext context, WidgetRef ref, bool v) => executer(context, () async {
    await ref.read(apiProvider).changerDisponibilite(v);
    ref.invalidate(monProfilLivreurProvider);
  });

  Future<void> _repondre(BuildContext context, WidgetRef ref, Course k, bool accepter) async {
    final ok = await executer(context, () async {
      await ref.read(apiProvider).changerStatutCourse(k.id, accepter ? StatutCourse.acceptee : StatutCourse.aAttribuer);
      ref.invalidate(coursesActivesProvider);
    });
    if (ok && accepter && context.mounted) context.push('/livreur/courses/${k.id}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final profil = ref.watch(monProfilLivreurProvider);
    final courses = ref.watch(coursesActivesProvider);
    final u = ref.watch(sessionProvider).utilisateur;
    final dispo = profil.value?.disponible ?? false;

    return Column(
      children: [
        EnTetePro(
          surtitre: l.livreurEspace,
          intitule: l.livreurBonjour((profil.value?.nom ?? u?.nom ?? '').split(' ').first),
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (profil.hasValue)
                InterrupteurEnTete(
                  libelle: dispo ? l.proDisponible : l.proIndisponible,
                  valeur: dispo,
                  onChanged: (v) => _disponible(context, ref, v),
                ),
              if (!estLarge(context)) ...[
                const SizedBox(width: Espace.e8),
                const BoutonNotifications(espace: Role.livreur),
              ],
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () {
              ref.invalidate(ponctualiteProvider);
              return ref.refresh(coursesActivesProvider.future);
            },
            child: asynchrone(context, courses, () => ref.invalidate(coursesActivesProvider), (ks) {
              final enCours = ks.where((k) => k.statut == StatutCourse.acceptee || k.statut == StatutCourse.recuperee);
              final proposees = ks.where((k) => k.statut == StatutCourse.proposee);
              return ListView(
                padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e24),
                children: [
                  if (profil.hasValue && !dispo)
                    Container(
                      margin: const EdgeInsets.only(top: Espace.e8),
                      padding: const EdgeInsets.all(Espace.e14),
                      decoration: BoxDecoration(
                        color: Couleurs.brume,
                        borderRadius: BorderRadius.circular(Rayons.carte),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.power_settings_new_rounded, color: Couleurs.gris),
                          const SizedBox(width: Espace.e12),
                          Expanded(child: Text(l.livreurHorsLigne, style: texte(14))),
                        ],
                      ),
                    ),
                  if (profil.hasValue) BandeauMobileMoney(profil: profil.value!),
                  if (enCours.isNotEmpty) ...[
                    titreSection(l.livreurCourseEnCours),
                    for (final k in enCours)
                      CartePro(
                        fond: Couleurs.indigoClair,
                        onTap: () async {
                          await context.push('/livreur/courses/${k.id}');
                          ref
                            ..invalidate(coursesActivesProvider)
                            ..invalidate(ponctualiteProvider);
                        },
                        enfant: _ResumeCourse(course: k, fin: l.livreurOuvrir),
                      ),
                  ],
                  titreSection(
                    l.livreurCoursesProposees,
                    action: TextButton(
                      onPressed: () => context.push('/livreur/toutes'),
                      child: Text(l.livreurToutesCourses),
                    ),
                  ),
                  if (proposees.isEmpty)
                    VidePro(
                      icone: Icons.two_wheeler_outlined,
                      titreVide: l.livreurAucuneCourse,
                      aide: dispo ? l.livreurAucuneCourseAide : l.livreurAucuneCourseHorsLigne,
                    )
                  else
                    for (final k in proposees)
                      CartePro(
                        miseEnAvant: true,
                        fond: Couleurs.safranClair,
                        enfant: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ResumeCourse(course: k),
                            const SizedBox(height: Espace.e12),
                            GainPropose(course: k),
                            const SizedBox(height: Espace.e12),
                            ContenuCommande(articles: k.articles),
                            const SizedBox(height: Espace.e12),
                            TrajetCourse(course: k),
                            const SizedBox(height: Espace.e8),
                            PaireBoutons(
                              secondaire: l.actionRefuser,
                              onSecondaire: () => _repondre(context, ref, k, false),
                              principal: l.actionAccepter,
                              onPrincipal: () => _repondre(context, ref, k, true),
                            ),
                          ],
                        ),
                      ),
                  const CartePonctualite(),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _ResumeCourse extends ConsumerWidget {
  const _ResumeCourse({required this.course, this.fin});
  final Course course;
  final String? fin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final k = course;
    final cat = ref.watch(categoriesProvider).value;
    final quartier = libelleDe(cat?.quartiers, k.quartier ?? '', l.localeName);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${k.restaurantNom ?? ''} · ${k.numeroCommande ?? ''}', style: texte(16, graisse: 700)),
            ),
            if (fin != null) Text(fin!, style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
          ],
        ),
        const SizedBox(height: Espace.e8),
        _Etape(
          icone: Icons.storefront_outlined,
          couleur: Couleurs.piment,
          texteEtape: l.livreurRetrait(k.restaurantNom ?? ''),
        ),
        const SizedBox(height: Espace.e4),
        _Etape(
          icone: Icons.place_outlined,
          couleur: Couleurs.indigo,
          texteEtape: l.livreurLivraisonA([quartier, ?k.indications].join(' · ')),
        ),
        if (fin == null && k.platPret == false && k.preteVers != null) ...[
          const SizedBox(height: Espace.e4),
          _Etape(
            icone: Icons.schedule_rounded,
            couleur: Couleurs.gris,
            texteEtape: l.livreurPlatPretVers(DateFormat.Hm(l.localeName).format(k.preteVers!.toLocal())),
          ),
        ],
        if (fin != null) ...[
          const SizedBox(height: Espace.e8),
          Text(libelleStatutCourse(l, k.statut), style: texte(13, graisse: 600, couleur: Couleurs.indigo)),
        ],
        if (fin != null && (k.aEncaisser ?? 0) > 0) ...[
          const SizedBox(height: Espace.e8),
          Text(l.livreurAEncaisser(formaterXaf(context, k.aEncaisser!)), style: texte(13, graisse: 700)),
        ],
      ],
    );
  }
}

class _Etape extends StatelessWidget {
  const _Etape({required this.icone, required this.couleur, required this.texteEtape});
  final IconData icone;
  final Color couleur;
  final String texteEtape;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icone, size: 18, color: couleur),
      const SizedBox(width: Espace.e8),
      Expanded(
        child: Text(texteEtape, style: texte(14, couleur: Couleurs.gris)),
      ),
    ],
  );
}
