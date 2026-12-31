import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/donnees_client.dart' show categoriesProvider, restaurantProvider;
import '../../etat/fournisseurs.dart';
import '../../etat/localisation.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/carte.dart';
import '../../ui/composants.dart';
import '../client/commun_client.dart' show libelleDe;
import '../pro/commun_pro.dart';
import '../pro/deblocage_code.dart' show codeBloque;
import 'courses.dart';
import 'gain_course.dart';
import 'probleme_course.dart';

/// Une course du livreur, lue dans sa liste de courses.
final courseLivreurProvider = FutureProvider.autoDispose.family<Course, String>((ref, id) async {
  final toutes = await ref.watch(apiProvider).listerMesCourses();
  return toutes.firstWhere((k) => k.id == id, orElse: () => throw const ErreurApi('COURSE_INTROUVABLE'));
});

/// 21 · Course en cours : plan, étapes, récupération puis code de remise.
class EcranCourseEnCours extends ConsumerStatefulWidget {
  const EcranCourseEnCours({super.key, required this.courseId});
  final String courseId;

  @override
  ConsumerState<EcranCourseEnCours> createState() => _EtatCourseEnCours();
}

class _EtatCourseEnCours extends ConsumerState<EcranCourseEnCours> {
  Course? _course;
  final _code = TextEditingController();
  String? _erreurCode;
  bool _enCours = false;
  Timer? _relecture;

  @override
  void dispose() {
    _relecture?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _changer(StatutCourse s) async {
    final l = AppLocalizations.of(context);
    final k = _course!;
    setState(() {
      _enCours = true;
      _erreurCode = null;
    });
    try {
      final n = await ref
          .read(apiProvider)
          .changerStatutCourse(
            k.id,
            s,
            codeRemise: s == StatutCourse.livree ? _code.text : null,
            especesEncaissees: s == StatutCourse.livree && (k.aEncaisser ?? 0) > 0 ? k.aEncaisser : null,
          );
      ref.invalidate(coursesActivesProvider);
      if (mounted) _recevoir(n);
    } on ErreurApi catch (e) {
      if (!mounted) return;
      if (e.code == 'CODE_REMISE_INVALIDE') {
        final restants = ((k.essaisCodeRestants ?? 5) - 1).clamp(0, 5);
        setState(() {
          _course = k.avec(essaisCodeRestants: restants);
          _erreurCode = restants == 0 ? null : l.livreurCodeIncorrect(restants);
          _code.clear();
        });
        _suivreAttente();
      } else {
        setState(() => _erreurCode = messageErreur(l, e));
      }
    } catch (e) {
      if (mounted) setState(() => _erreurCode = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// Le livreur attend le plat, le client ou un déblocage : la course change sans qu'il touche l'écran.
  void _suivreAttente() {
    final k = _course;
    final attend =
        k?.statut == StatutCourse.acceptee ||
        k?.statut == StatutCourse.recuperee && (k?.probleme?.statut == StatutProbleme.attente || codeBloque(k!));
    if (!attend) {
      _relecture?.cancel();
      _relecture = null;
      return;
    }
    _relecture ??= Timer.periodic(ref.read(intervalleSuiviProvider), (_) => _relire());
  }

  Future<void> _relire() async {
    if (_enCours) return;
    try {
      final n = (await ref.read(apiProvider).listerMesCourses()).where((x) => x.id == widget.courseId).firstOrNull;
      if (mounted && !_enCours && n != null) _recevoir(n);
    } catch (_) {
      // Réseau coupé : nouvel essai au prochain passage.
    }
  }

  void _recevoir(Course n) {
    if (n.statut != StatutCourse.acceptee && n.statut != StatutCourse.recuperee) {
      ref.read(partagePositionProvider.notifier).arreter();
      ref.invalidate(coursesActivesProvider);
    }
    setState(() => _course = n);
    _suivreAttente();
  }

  Future<void> _probleme(Course k) async {
    final n = await signalerProbleme(context, k);
    if (n != null && mounted) _recevoir(n);
  }

  void _appeler(Course k) {
    final l = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.livreurAppelerClient, style: titre(Typo.section)),
              const SizedBox(height: Espace.e8),
              SelectableText(k.telephoneClient ?? '–', style: titre(26)),
              const SizedBox(height: Espace.e16),
              OutlinedButton.icon(
                onPressed: k.telephoneClient == null
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: k.telephoneClient!));
                        Navigator.of(c).pop();
                      },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(l.livreurCopierNumero),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lue = ref.watch(courseLivreurProvider(widget.courseId));
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: asynchrone(context, lue, () => ref.invalidate(courseLivreurProvider(widget.courseId)), (initiale) {
        if (_course == null) {
          _course = initiale;
          _suivreAttente();
        }
        final k = _course!;
        final cat = ref.watch(categoriesProvider).value;
        final quartier = libelleDe(cat?.quartiers, k.quartier ?? '', l.localeName);
        final versClient = k.statut == StatutCourse.recuperee;
        final itineraire = adresseItineraire(k, ref.watch(restaurantProvider(k.restaurantId)).value?.position);
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 340,
              child: _CarteCourse(
                course: k,
                // La consigne en haut, la feuille en bas (elle commence à 300).
                marges: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 72, bottom: 40),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BoutonIcone(
                      icone: Icons.arrow_back_ios_new_rounded,
                      libelle: l.actionRetour,
                      onPressed: () => retourOuAccueil(context),
                    ),
                    const SizedBox(width: Espace.e8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: Espace.e14, vertical: Espace.e12),
                        decoration: BoxDecoration(
                          color: Couleurs.indigo,
                          borderRadius: BorderRadius.circular(Rayons.champ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.navigation_outlined, color: Couleurs.safran, size: 22),
                            const SizedBox(width: Espace.e12),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    versClient
                                        ? l.livreurDirectionClient(quartier)
                                        : l.livreurDirectionResto(k.restaurantNom ?? ''),
                                    style: texte(15, graisse: 700, couleur: Couleurs.blanc),
                                  ),
                                  Text(
                                    versClient ? (k.adresse ?? '') : l.livreurRecupererCommande(k.numeroCommande ?? ''),
                                    style: texte(12, couleur: texteSurIndigo),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              top: 300,
              child: Container(
                decoration: const BoxDecoration(
                  color: Couleurs.blanc,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(Rayons.feuille)),
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e20, Espace.e16, Espace.e24),
                  children: [
                    _Progression(statut: k.statut),
                    const SizedBox(height: Espace.e20),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(k.numeroCommande ?? '', style: texte(16, graisse: 700)),
                              Text(
                                [k.adresse, k.indications].whereType<String>().join(', '),
                                style: texte(14, couleur: Couleurs.gris),
                              ),
                            ],
                          ),
                        ),
                        if (itineraire != null && k.statut != StatutCourse.proposee) ...[
                          BoutonIcone(
                            icone: Icons.directions_outlined,
                            libelle: l.offreItineraire,
                            fond: Couleurs.indigoClair,
                            couleur: Couleurs.indigo,
                            onPressed: () => unawaited(ouvrirItineraire(context, itineraire)),
                          ),
                          const SizedBox(width: Espace.e8),
                        ],
                        // Le numéro n'est donné qu'au livreur qui a accepté la course.
                        if (k.telephoneClient != null)
                          BoutonIcone(
                            icone: Icons.call_outlined,
                            libelle: l.livreurAppelerClient,
                            fond: Couleurs.feuilleClair,
                            couleur: Couleurs.feuilleTexte,
                            onPressed: () => _appeler(k),
                          ),
                      ],
                    ),
                    if (k.statut == StatutCourse.proposee) ...[
                      const SizedBox(height: Espace.e12),
                      GainPropose(course: k),
                      const SizedBox(height: Espace.e12),
                      ContenuCommande(articles: k.articles),
                      TrajetCourse(course: k, avecCarte: false),
                    ],
                    if ((k.aEncaisser ?? 0) > 0 &&
                        k.statut != StatutCourse.proposee &&
                        k.statut != StatutCourse.livree &&
                        k.statut != StatutCourse.nonRemise) ...[
                      const SizedBox(height: Espace.e12),
                      Container(
                        padding: const EdgeInsets.all(Espace.e12),
                        decoration: BoxDecoration(
                          color: Couleurs.safranClair,
                          borderRadius: BorderRadius.circular(Rayons.champ),
                        ),
                        child: Text(
                          l.livreurAEncaisser(formaterXaf(context, k.aEncaisser!)),
                          style: texte(14, graisse: 700),
                        ),
                      ),
                    ],
                    if (k.statut == StatutCourse.acceptee || k.statut == StatutCourse.recuperee) ...[
                      const SizedBox(height: Espace.e12),
                      _BandeauPartage(courseId: k.id),
                    ],
                    const SizedBox(height: Espace.e20),
                    ..._actions(l, k),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  List<Widget> _actions(AppLocalizations l, Course k) {
    switch (k.statut) {
      case StatutCourse.proposee:
        return [
          PaireBoutons(
            secondaire: l.actionRefuser,
            onSecondaire: _enCours ? null : () => _changer(StatutCourse.aAttribuer),
            principal: l.actionAccepter,
            onPrincipal: _enCours ? null : () => _changer(StatutCourse.acceptee),
          ),
        ];
      case StatutCourse.acceptee:
        String heure(DateTime d) => DateFormat.Hm(l.localeName).format(d.toLocal());
        // Absent sur une course d'avant les estimations : le livreur confirme comme avant.
        final attendre = k.platPret == false;
        final (consigne, aide) = attendre
            ? (k.preteVers == null ? null : l.livreurPlatPretVers(heure(k.preteVers!)), l.livreurPlatPasPret)
            : k.platRemisLe != null
            ? (l.livreurPlatRemis(heure(k.platRemisLe!)), null)
            : (k.platPret == true ? l.livreurPlatPret : null, null);
        return [
          if (consigne != null) ...[Text(consigne, style: texte(15, graisse: 700)), const SizedBox(height: Espace.e4)],
          if (aide != null) Text(aide, style: texte(13, couleur: Couleurs.gris)),
          if (consigne != null || aide != null) const SizedBox(height: Espace.e12),
          ElevatedButton(
            onPressed: _enCours || attendre ? null : () => _changer(StatutCourse.recuperee),
            child: Text(l.livreurJaiRecupere),
          ),
          if (_erreurCode != null) ...[
            const SizedBox(height: Espace.e8),
            Text(_erreurCode!, style: texte(13, graisse: 600, couleur: Couleurs.pimentTexte)),
          ],
          const SizedBox(height: Espace.e16),
          // Pour vérifier le sac au restaurant.
          ContenuCommande(articles: k.articles),
        ];
      case StatutCourse.recuperee:
        final attente = k.probleme?.statut == StatutProbleme.attente;
        final bloque = codeBloque(k);
        return [
          if (attente) ...[AttenteClient(probleme: k.probleme!), const SizedBox(height: Espace.e20)],
          Text(l.livreurCodeRemise, style: texte(15, graisse: 700)),
          const SizedBox(height: Espace.e12),
          if (bloque)
            Text(l.problemeCodeBloque, style: texte(14, graisse: 600, couleur: Couleurs.pimentTexte))
          else
            SaisieCode(controleur: _code, onChanged: () => setState(() => _erreurCode = null)),
          if (_erreurCode != null) ...[
            const SizedBox(height: Espace.e8),
            Text(_erreurCode!, style: texte(13, graisse: 600, couleur: Couleurs.pimentTexte)),
          ],
          const SizedBox(height: Espace.e16),
          FilledButton(
            onPressed: _enCours || bloque || _code.text.length != 4 ? null : () => _changer(StatutCourse.livree),
            child: Text(l.livreurConfirmerLivraison),
          ),
          const SizedBox(height: Espace.e8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Couleurs.pimentTexte),
            onPressed: _enCours ? null : () => _probleme(k),
            child: Text(attente ? l.problemeRepasPris : l.problemeSignaler),
          ),
        ];
      case StatutCourse.nonRemise:
        return [CourseNonRemise(course: k)];
      case StatutCourse.livree:
        return [
          Container(
            padding: const EdgeInsets.all(Espace.e16),
            decoration: BoxDecoration(color: Couleurs.feuilleClair, borderRadius: BorderRadius.circular(Rayons.carte)),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Couleurs.feuille),
                const SizedBox(width: Espace.e12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.livreurCourseTerminee(formaterXaf(context, k.fraisLivraison ?? 0)),
                        style: texte(15, graisse: 700, couleur: Couleurs.feuilleTexte),
                      ),
                      if (etatGain(context, k.gain) case final etat?) Text(etat, style: texte(14)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ];
      default:
        return [Text(libelleStatutCourse(l, k.statut), style: texte(15, couleur: Couleurs.gris))];
    }
  }
}

/// Barre en 3 segments : Acceptée · Récupérée · Livrée.
class _Progression extends StatelessWidget {
  const _Progression({required this.statut});
  final StatutCourse statut;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final etapes = [
      (StatutCourse.acceptee, l.livreurStatutAcceptee),
      (StatutCourse.recuperee, l.livreurStatutRecuperee),
      statut == StatutCourse.nonRemise
          ? (StatutCourse.nonRemise, l.nonRemiseCourt)
          : (StatutCourse.livree, l.proStatutLivree),
    ];
    final atteint = switch (statut) {
      StatutCourse.acceptee => 0,
      StatutCourse.recuperee => 1,
      StatutCourse.livree || StatutCourse.nonRemise => 2,
      _ => -1,
    };
    return Row(
      children: [
        for (var i = 0; i < etapes.length; i++) ...[
          if (i > 0) const SizedBox(width: Espace.e4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= atteint ? Couleurs.indigo : Couleurs.ligne,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: Espace.e8),
                Text(
                  etapes[i].$2,
                  style: texte(
                    12,
                    graisse: i == atteint ? 700 : 500,
                    couleur: i == atteint ? Couleurs.indigo : Couleurs.gris,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Quatre cases pour le code de remise (un champ caché porte la saisie).
class SaisieCode extends StatefulWidget {
  const SaisieCode({super.key, required this.controleur, required this.onChanged});
  final TextEditingController controleur;
  final VoidCallback onChanged;

  @override
  State<SaisieCode> createState() => _EtatSaisieCode();
}

class _EtatSaisieCode extends State<SaisieCode> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final v = widget.controleur.text;
    return Semantics(
      label: l.livreurCodeRemise,
      textField: true,
      child: GestureDetector(
        onTap: () => _focus.requestFocus(),
        child: Stack(
          children: [
            Opacity(
              opacity: 0,
              child: TextField(
                key: const Key('saisie-code-remise'),
                controller: widget.controleur,
                focusNode: _focus,
                keyboardType: TextInputType.number,
                maxLength: 4,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) {
                  setState(() {});
                  widget.onChanged();
                },
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: Espace.e12),
                  Expanded(
                    child: Container(
                      height: 60,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i < v.length ? Couleurs.indigoClair : Couleurs.blanc,
                        borderRadius: BorderRadius.circular(Rayons.champ),
                        border: Border.all(
                          color: i < v.length || i == v.length ? Couleurs.indigo : Couleurs.ligne,
                          width: i < v.length ? 1.5 : 1,
                        ),
                      ),
                      child: Text(i < v.length ? v[i] : '', style: titre(26, graisse: 800, couleur: Couleurs.indigo)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte de la course : restaurant, client et position du livreur s'il la partage.
class _CarteCourse extends ConsumerWidget {
  const _CarteCourse({required this.course, required this.marges});
  final Course course;
  final EdgeInsets marges;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final k = course;
    final resto = ref.watch(restaurantProvider(k.restaurantId)).value?.position;
    final partage = ref.watch(partagePositionProvider);
    final moi = partage.courseId == k.id ? partage.position : null;
    final trajet = k.statut == StatutCourse.recuperee
        ? [moi ?? resto, k.position]
        : [moi, resto, k.position].skip(moi == null ? 1 : 0).toList();
    return CarteOsm(
      marges: marges,
      reperes: [
        if (resto != null) repereRestaurant(resto, k.restaurantNom ?? ''),
        if (k.position != null) repereAdresse(k.position!, l.repereClient),
        if (moi != null) repereLivreur(l, moi),
      ],
      trajet: trajet.nonNulls.toList(),
    );
  }
}

/// Dit au livreur si le client voit sa position, et lui permet de la partager.
class _BandeauPartage extends ConsumerStatefulWidget {
  const _BandeauPartage({required this.courseId});
  final String courseId;

  @override
  ConsumerState<_BandeauPartage> createState() => _EtatBandeauPartage();
}

class _EtatBandeauPartage extends ConsumerState<_BandeauPartage> {
  bool _enCours = false;

  @override
  void initState() {
    super.initState();
    // Après la construction : un fournisseur ne change pas pendant celle-ci.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(partagePositionProvider.notifier).reprendre(widget.courseId);
    });
  }

  Future<void> _partager() async {
    setState(() => _enCours = true);
    try {
      await ref.read(partagePositionProvider.notifier).demarrer(widget.courseId);
    } on ErreurLocalisation catch (e) {
      if (mounted) signalerLocalisation(context, ref, e.probleme);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final actif = ref.watch(partagePositionProvider).courseId == widget.courseId;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Espace.e12, vertical: Espace.e8),
      decoration: BoxDecoration(
        color: actif ? Couleurs.feuilleClair : Couleurs.brume,
        borderRadius: BorderRadius.circular(Rayons.champ),
      ),
      child: Row(
        children: [
          Icon(
            actif ? Icons.my_location_rounded : Icons.location_disabled_rounded,
            size: 20,
            color: actif ? Couleurs.feuilleTexte : Couleurs.gris,
          ),
          const SizedBox(width: Espace.e12),
          Expanded(child: Text(actif ? l.partageActif : l.partageInactif, style: texte(13))),
          if (!actif) TextButton(onPressed: _enCours ? null : _partager, child: Text(l.partageActiver)),
        ],
      ),
    );
  }
}
