import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/composants.dart';
import '../client/commun_client.dart' show libelleDe;
import '../pro/commun_pro.dart';
import 'courses.dart';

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

  @override
  void dispose() {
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
      if (mounted) setState(() => _course = n);
      ref.invalidate(coursesActivesProvider);
    } on ErreurApi catch (e) {
      if (!mounted) return;
      if (e.code == 'CODE_REMISE_INVALIDE') {
        final restants = ((k.essaisCodeRestants ?? 5) - 1).clamp(0, 5);
        setState(() {
          _course = _avecEssais(k, restants);
          _erreurCode = l.livreurCodeIncorrect(restants);
          _code.clear();
        });
      } else {
        setState(() => _erreurCode = messageErreur(l, e));
      }
    } catch (e) {
      if (mounted) setState(() => _erreurCode = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  Course _avecEssais(Course k, int essais) => Course(
    id: k.id,
    commandeId: k.commandeId,
    restaurantId: k.restaurantId,
    statut: k.statut,
    numeroCommande: k.numeroCommande,
    restaurantNom: k.restaurantNom,
    livreurId: k.livreurId,
    livreurNom: k.livreurNom,
    adresse: k.adresse,
    quartier: k.quartier,
    indications: k.indications,
    telephoneClient: k.telephoneClient,
    aEncaisser: k.aEncaisser,
    fraisLivraison: k.fraisLivraison,
    essaisCodeRestants: essais,
    historique: k.historique,
  );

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
        final k = _course ??= initiale;
        final cat = ref.watch(categoriesProvider).value;
        final quartier = libelleDe(cat?.quartiers, k.quartier ?? '', l.localeName);
        final versClient = k.statut == StatutCourse.recuperee;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(left: 0, right: 0, top: 0, height: 340, child: PlanStylise(versClient: versClient)),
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
                        BoutonIcone(
                          icone: Icons.call_outlined,
                          libelle: l.livreurAppelerClient,
                          fond: Couleurs.feuilleClair,
                          couleur: Couleurs.feuilleTexte,
                          onPressed: () => _appeler(k),
                        ),
                      ],
                    ),
                    if ((k.aEncaisser ?? 0) > 0 && k.statut != StatutCourse.livree) ...[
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
        return [
          ElevatedButton(
            onPressed: _enCours ? null : () => _changer(StatutCourse.recuperee),
            child: Text(l.livreurJaiRecupere),
          ),
        ];
      case StatutCourse.recuperee:
        return [
          Text(l.livreurCodeRemise, style: texte(15, graisse: 700)),
          const SizedBox(height: Espace.e12),
          SaisieCode(controleur: _code, onChanged: () => setState(() => _erreurCode = null)),
          if (_erreurCode != null) ...[
            const SizedBox(height: Espace.e8),
            Text(_erreurCode!, style: texte(13, graisse: 600, couleur: Couleurs.pimentTexte)),
          ],
          const SizedBox(height: Espace.e16),
          FilledButton(
            onPressed: _enCours || _code.text.length != 4 ? null : () => _changer(StatutCourse.livree),
            child: Text(l.livreurConfirmerLivraison),
          ),
        ];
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
                  child: Text(
                    l.livreurCourseTerminee(formaterXaf(context, k.fraisLivraison ?? 0)),
                    style: texte(15, graisse: 700, couleur: Couleurs.feuilleTexte),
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
      (StatutCourse.livree, l.proStatutLivree),
    ];
    final atteint = switch (statut) {
      StatutCourse.acceptee => 0,
      StatutCourse.recuperee => 1,
      StatutCourse.livree => 2,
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

/// Plan stylisé (pas de vraie carte en mode démo) : rues, trajet indigo, restaurant et client.
class PlanStylise extends StatelessWidget {
  const PlanStylise({super.key, required this.versClient});
  final bool versClient;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PeintrePlan(versClient), size: Size.infinite);
}

class _PeintrePlan extends CustomPainter {
  _PeintrePlan(this.versClient);
  final bool versClient;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFE8ECE4));
    final rue = Paint()
      ..color = Couleurs.blanc
      ..strokeWidth = 14;
    for (final x in [0.18, 0.55, 0.85]) {
      canvas.drawLine(Offset(size.width * x, 0), Offset(size.width * x, size.height), rue);
    }
    for (final y in [0.3, 0.62]) {
      canvas.drawLine(Offset(0, size.height * y), Offset(size.width, size.height * y), rue);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.24, size.height * 0.36, size.width * 0.25, size.height * 0.2),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFFCFE3C6),
    );
    final a = Offset(size.width * 0.18, size.height * 0.78);
    final b = Offset(size.width * 0.85, size.height * 0.3);
    final trajet = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(a.dx, size.height * 0.62)
      ..lineTo(size.width * 0.55, size.height * 0.62)
      ..lineTo(size.width * 0.55, b.dy)
      ..lineTo(b.dx, b.dy);
    canvas.drawPath(
      trajet,
      Paint()
        ..color = Couleurs.indigo
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round,
    );
    void point(Offset o, Color c) {
      canvas.drawCircle(o, 11, Paint()..color = Couleurs.blanc);
      canvas.drawCircle(o, 8, Paint()..color = c);
    }

    point(a, Couleurs.piment);
    point(b, Couleurs.indigo);
    final livreur = versClient
        ? Offset(size.width * 0.55, size.height * 0.45)
        : Offset(size.width * 0.4, size.height * 0.62);
    canvas.drawCircle(livreur, 13, Paint()..color = Couleurs.safran);
    canvas.drawCircle(livreur, 5, Paint()..color = Couleurs.encre);
  }

  @override
  bool shouldRepaint(_PeintrePlan old) => old.versClient != versClient;
}
