import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/avis.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/etoiles.dart';
import '../pro/commun_pro.dart';
import '../restaurateur/etat_restaurateur.dart';
import 'feuilles.dart';

/// Au-delà, on ne propose plus de noter une livraison.
const _delaiNote = Duration(days: 7);

/// Livraisons proposées à la fois, pour ne pas noyer l'écran (ni le réseau).
const _maxANoter = 5;

/// Livraisons récentes du restaurant dont le livreur n'a pas encore de note.
final coursesANoterProvider = FutureProvider.autoDispose<List<Course>>((ref) async {
  final api = ref.watch(apiProvider);
  final r = await ref.watch(monRestaurantProvider.future);
  final moi = ref.watch(sessionProvider.select((s) => s.utilisateur?.id));
  final (livrees, notes) = await (
    api.listerCommandesRestaurant(r.id, statuts: const [StatutCommande.livree, StatutCommande.nonRemise]),
    api.listerNotesLivreursRestaurant(r.id),
  ).wait;
  final dejaNotees = {for (final n in notes) n.commandeId};
  final limite = DateTime.now().subtract(_delaiNote);
  final restantes =
      livrees
          .where((c) => c.mode == ModeCommande.livraison && c.creeLe.isAfter(limite) && !dejaNotees.contains(c.id))
          .toList()
        ..sort((a, b) => b.creeLe.compareTo(a.creeLe));
  final courses = await Future.wait(restantes.take(_maxANoter).map((c) => api.lireCourseCommande(c.id)));
  // Une course livrée par le restaurateur lui-même ne se note pas.
  return courses.where((k) => k.livreurId != null && k.livreurId != moi).toList();
});

/// Section « Livraisons à noter » de l'écran Livreurs ; rien à noter, rien d'affiché.
class SectionANoter extends ConsumerWidget {
  const SectionANoter({super.key});

  Future<void> _noter(BuildContext context, WidgetRef ref, Course k) async {
    final l = AppLocalizations.of(context);
    final messager = ScaffoldMessenger.of(context);
    final fait = await ouvrirFeuilleNote(
      context,
      intitule: l.noteLivreurTitre(k.livreurNom ?? ''),
      aide: l.noteLivreurAide,
      libelleTexte: l.noteLivreurExplication,
      action: l.actionEnregistrer,
      explicationRequise: l.noteLivreurExplicationRequise,
      rapides: (n) => n < noteSansExplication
          ? [l.noteLivreurRetard, l.noteLivreurAbime, l.noteLivreurImpoli]
          : [l.noteLivreurPonctuel, l.noteLivreurSoigneux, l.noteLivreurPoli],
      onEnvoyer: (n, t) async {
        await ref.read(apiProvider).noterLivreur(k.id, note: n, commentaire: t);
      },
    );
    if (!fait) return;
    messager
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.noteLivreurEnregistree)));
    if (!context.mounted) return;
    ref.invalidate(coursesANoterProvider);
    ref.invalidate(moyennesLivreursProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final courses = ref.watch(coursesANoterProvider).value ?? const <Course>[];
    if (courses.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titreSection(l.noteLivreurANoter),
        for (final k in courses)
          CartePro(
            enfant: Row(
              children: [
                Avatar(nom: k.livreurNom ?? '?', taille: 40),
                const SizedBox(width: Espace.e12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(k.livreurNom ?? '', style: texte(15, graisse: 700)),
                      Meta([
                        ?k.numeroCommande,
                        if (k.statut == StatutCourse.nonRemise) l.nonRemiseCourt,
                        if (k.historique.isNotEmpty) ilYA(l, k.historique.last.le),
                      ]),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _noter(context, ref, k),
                  icon: const Icon(Icons.star_outline_rounded),
                  label: Text(l.noteLivreurNoter),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Accès du livreur à ses notes, avec sa moyenne.
class LienMesNotes extends ConsumerWidget {
  const LienMesNotes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final n = ref.watch(mesNotesProvider).value;
    return CartePro(
      onTap: () => context.push('/livreur/notes'),
      enfant: Row(
        children: [
          const Icon(Icons.star_rounded, color: couleurEtoile),
          const SizedBox(width: Espace.e12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.mesNotesTitre, style: texte(15, graisse: 700)),
                if (n != null) Text(l.mesNotesAide(n.nombreNotes), style: texte(13, couleur: Couleurs.gris)),
              ],
            ),
          ),
          if (n?.noteMoyenne != null) Note(valeur: n!.noteMoyenne!),
          const Icon(Icons.chevron_right_rounded, color: Couleurs.gris),
        ],
      ),
    );
  }
}

/// Notes reçues par le livreur ; il peut contester une note injuste.
class EcranMesNotes extends ConsumerWidget {
  const EcranMesNotes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTeteSimple(intitule: l.mesNotesTitre),
          Expanded(
            child: asynchrone(context, ref.watch(mesNotesProvider), () => ref.invalidate(mesNotesProvider), (m) {
              if (m.elements.isEmpty) {
                return VidePro(icone: Icons.star_outline_rounded, titreVide: l.mesNotesVide, aide: l.mesNotesVideAide);
              }
              return RefreshIndicator(
                onRefresh: () => ref.refresh(mesNotesProvider.future),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e24),
                  children: [
                    Row(
                      children: [
                        Note(valeur: m.noteMoyenne!),
                        const SizedBox(width: Espace.e8),
                        Text(l.mesNotesAide(m.nombreNotes), style: texte(13, couleur: Couleurs.gris)),
                      ],
                    ),
                    const SizedBox(height: Espace.e12),
                    for (final n in m.elements)
                      CartePro(
                        enfant: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(n.restaurantNom ?? '', style: texte(15, graisse: 700))),
                                Etoiles(note: n.note),
                              ],
                            ),
                            Text(ilYA(l, n.creeLe), style: texte(12, couleur: Couleurs.gris)),
                            if (n.commentaire != null) ...[
                              const SizedBox(height: Espace.e8),
                              Text(n.commentaire!, style: texte(15)),
                            ],
                            if (n.note <= noteSansExplication)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () => ouvrirSignalement(context, TypeContenuAvis.noteLivreur, n.id),
                                  child: Text(l.mesNotesContester),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
