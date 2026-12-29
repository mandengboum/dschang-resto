import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../etat/localisation.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/carte.dart' show messageLocalisation;
import '../../ui/composants.dart';
import '../../ui/photos.dart';
import 'gain_course.dart' show etatGain;

String libelleProbleme(AppLocalizations l, TypeProbleme t) => switch (t) {
  TypeProbleme.clientAbsent => l.problemeAbsent,
  TypeProbleme.codeRefuse => l.problemeCodeRefuse,
  TypeProbleme.repasPris => l.problemeRepasPris,
};

/// Ouvre la feuille « Quel est le problème ? ». Renvoie la course à jour, ou `null` si rien n'est envoyé.
Future<Course?> signalerProbleme(BuildContext context, Course course) => showModalBottomSheet<Course>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _FeuilleProbleme(course: course),
);

class _FeuilleProbleme extends ConsumerStatefulWidget {
  const _FeuilleProbleme({required this.course});
  final Course course;

  @override
  ConsumerState<_FeuilleProbleme> createState() => _EtatFeuilleProbleme();
}

class _EtatFeuilleProbleme extends ConsumerState<_FeuilleProbleme> {
  // Pendant l'attente, seul « repas pris » apporte du nouveau.
  late final _types = widget.course.probleme == null ? TypeProbleme.values : const [TypeProbleme.repasPris];
  late TypeProbleme? _type = _types.length == 1 ? _types.single : null;
  PhotoChoisie? _photo;

  /// Gardée après un envoi raté, pour ne pas renvoyer la même photo.
  String? _photoUrl;
  bool _especes = false;
  bool _enCours = false;
  String? _erreur;

  Future<void> _prendrePhoto() async {
    final p = await ref.read(selecteurPhotoProvider).choisir(camera: true);
    if (p != null && mounted) {
      setState(() {
        _photo = p;
        _photoUrl = null;
      });
    }
  }

  Future<void> _envoyer() async {
    final l = AppLocalizations.of(context);
    final api = ref.read(apiProvider);
    final k = widget.course;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      // Partagée pendant la course, la position est à jour à 10 m près : inutile d'attendre le GPS.
      final partage = ref.read(partagePositionProvider);
      final position =
          (partage.courseId == k.id ? partage.position : null) ??
          await ref.read(serviceLocalisationProvider).positionActuelle();
      _photoUrl ??= await api.envoyerImage(_photo!.octets, type: _photo!.type, privee: true);
      final n = await api.signalerProblemeCourse(
        k.id,
        type: _type!,
        photoUrl: _photoUrl!,
        position: position,
        especesEncaissees: _type == TypeProbleme.repasPris && _especes ? k.aEncaisser : null,
      );
      if (mounted) Navigator.of(context).pop(n);
    } on ErreurLocalisation catch (e) {
      if (mounted) setState(() => _erreur = messageLocalisation(l, e.probleme));
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final aEncaisser = widget.course.aEncaisser ?? 0;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
        children: [
          Text(l.problemeTitre, style: titre(Typo.section)),
          const SizedBox(height: Espace.e12),
          for (final t in _types)
            _Choix(
              libelle: libelleProbleme(l, t),
              aide: switch (t) {
                TypeProbleme.clientAbsent => l.problemeAbsentAide,
                TypeProbleme.codeRefuse => l.problemeCodeRefuseAide,
                TypeProbleme.repasPris => l.problemeRepasPrisAide,
              },
              choisi: t == _type,
              onTap: () => setState(() => _type = t),
            ),
          if (_type == TypeProbleme.repasPris && aEncaisser > 0)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.problemeEspecesRecues(formaterXaf(context, aEncaisser)), style: texte(14, graisse: 600)),
              value: _especes,
              onChanged: (v) => setState(() => _especes = v),
            ),
          const SizedBox(height: Espace.e8),
          Text(l.problemePreuves, style: texte(13, couleur: Couleurs.gris)),
          const SizedBox(height: Espace.e12),
          Align(
            alignment: Alignment.centerLeft,
            child: CasePhoto(libelle: l.problemePhoto, locale: _photo, onChoisir: _enCours ? null : _prendrePhoto),
          ),
          if (_erreur != null) ...[
            const SizedBox(height: Espace.e12),
            Text(_erreur!, style: texte(13, graisse: 600, couleur: Couleurs.pimentTexte)),
          ],
          const SizedBox(height: Espace.e16),
          FilledButton(
            onPressed: _enCours || _type == null || _photo == null ? null : _envoyer,
            child: _enCours
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l.problemeEnvoyer),
          ),
        ],
      ),
    );
  }
}

class _Choix extends StatelessWidget {
  const _Choix({required this.libelle, required this.aide, required this.choisi, required this.onTap});
  final String libelle;
  final String aide;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Espace.e8),
    child: Semantics(
      selected: choisi,
      button: true,
      child: Material(
        color: choisi ? Couleurs.indigoClair : Couleurs.blanc,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Rayons.champ),
          side: BorderSide(color: choisi ? Couleurs.indigo : Couleurs.ligne, width: choisi ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Rayons.champ),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Espace.e12),
            child: Row(
              children: [
                Icon(
                  choisi ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: choisi ? Couleurs.indigo : Couleurs.gris,
                ),
                const SizedBox(width: Espace.e12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(libelle, style: texte(15, graisse: 700)),
                      if (choisi) Text(aide, style: texte(13, couleur: Couleurs.gris)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Attente du client : temps restant avant la fermeture automatique de la course.
class AttenteClient extends StatefulWidget {
  const AttenteClient({super.key, required this.probleme});
  final Probleme probleme;

  @override
  State<AttenteClient> createState() => _EtatAttenteClient();
}

class _EtatAttenteClient extends State<AttenteClient> {
  late final Timer _seconde = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _seconde; // Démarre le compte à rebours.
  }

  @override
  void dispose() {
    _seconde.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final reste = widget.probleme.echeance.difference(DateTime.now());
    final temps = '${reste.inMinutes}:${(reste.inSeconds % 60).toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.all(Espace.e14),
      decoration: BoxDecoration(color: Couleurs.safranClair, borderRadius: BorderRadius.circular(Rayons.carte)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(reste.isNegative ? l.problemeCloture : l.problemeAttente(temps), style: titre(Typo.section)),
          const SizedBox(height: Espace.e4),
          Text(l.problemeAttenteAide, style: texte(13)),
        ],
      ),
    );
  }
}

/// Fin d'une course sans remise : ce que le livreur doit faire, et son gain.
class CourseNonRemise extends StatelessWidget {
  const CourseNonRemise({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = course.probleme;
    final contestee = p?.statut == StatutProbleme.annule;
    return Container(
      padding: const EdgeInsets.all(Espace.e16),
      decoration: BoxDecoration(color: Couleurs.safranClair, borderRadius: BorderRadius.circular(Rayons.carte)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.nonRemiseTitre, style: texte(16, graisse: 700)),
          if (p != null) Text(libelleProbleme(l, p.type), style: texte(14)),
          const SizedBox(height: Espace.e8),
          if (contestee)
            Text(l.nonRemiseContestee, style: texte(14, graisse: 600))
          else ...[
            if (p?.type != TypeProbleme.repasPris) Text(l.nonRemiseRapporter, style: texte(14, graisse: 600)),
            Text(
              l.nonRemiseGain(formaterXaf(context, course.fraisLivraison ?? 0)),
              style: texte(14, graisse: 700, couleur: Couleurs.feuilleTexte),
            ),
            if (etatGain(context, course.gain) case final etat?) Text(etat, style: texte(13)),
          ],
        ],
      ),
    );
  }
}
