import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' show Distance;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/donnees_client.dart' show restaurantProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/carte.dart';
import '../../ui/composants.dart';
import '../auth/cadre_auth.dart' show normaliserTelephone;
import '../pro/commun_pro.dart';
import 'champs_livreur.dart' show ChoixOperateur;
import 'courses.dart' show monProfilLivreurProvider;

/// Ce que le livreur gagne sur une course, et comment il le reçoit. Montré avant qu'il accepte.
class GainPropose extends StatelessWidget {
  const GainPropose({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final gain = course.fraisLivraison ?? 0;
    final total = course.aEncaisser ?? 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Espace.e14),
      decoration: BoxDecoration(color: Couleurs.feuilleClair, borderRadius: BorderRadius.circular(Rayons.champ)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.offreGain, style: texte(13, graisse: 600, couleur: Couleurs.feuilleTexte)),
          Text(formaterXaf(context, gain), style: titre(28, graisse: 800, couleur: Couleurs.feuilleTexte)),
          const SizedBox(height: Espace.e4),
          Text(
            total > 0
                ? l.offreGainEspeces(
                    formaterXaf(context, total),
                    formaterXaf(context, gain),
                    formaterXaf(context, total - gain),
                  )
                : l.offreGainMomo,
            style: texte(13),
          ),
        ],
      ),
    );
  }
}

/// Plats à transporter.
class ContenuCommande extends StatelessWidget {
  const ContenuCommande({super.key, required this.articles});
  final List<ArticleCourse> articles;

  @override
  Widget build(BuildContext context) {
    if (articles.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.offreContenu, style: texte(14, graisse: 700)),
        for (final a in articles) Text('${a.quantite} × ${a.nom}', style: texte(14)),
      ],
    );
  }
}

/// Carte du restaurant au client, distance et ouverture de l'itinéraire dans Google Maps.
class TrajetCourse extends ConsumerWidget {
  const TrajetCourse({super.key, required this.course, this.avecCarte = true});
  final Course course;
  final bool avecCarte;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final k = course;
    final resto = ref.watch(restaurantProvider(k.restaurantId)).value?.position;
    final client = k.position;
    if (client == null) return Text(l.offreSansPosition, style: texte(13, couleur: Couleurs.gris));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (avecCarte)
          ClipRRect(
            borderRadius: BorderRadius.circular(Rayons.champ),
            child: SizedBox(
              height: 150,
              // La liste défile sous le doigt : la carte ne prend pas le geste.
              child: IgnorePointer(
                child: CarteOsm(
                  reperes: [
                    if (resto != null) repereRestaurant(resto, k.restaurantNom ?? ''),
                    repereAdresse(client, l.repereClient),
                  ],
                  trajet: [?resto, client],
                ),
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: resto == null
                  ? const SizedBox.shrink()
                  : Text(
                      l.offreDistance(
                        formaterDistance(l, const Distance().distance(versLatLng(resto), versLatLng(client))),
                      ),
                      style: texte(13, couleur: Couleurs.gris),
                    ),
            ),
            if (adresseItineraire(k, resto) case final adresse?)
              TextButton.icon(
                onPressed: () => unawaited(ouvrirItineraire(context, adresse)),
                icon: const Icon(Icons.directions_outlined, size: 20),
                label: Text(l.offreItineraire),
              ),
          ],
        ),
      ],
    );
  }
}

/// Avant d'accepter : du restaurant au client. Ensuite, depuis la position du livreur vers la prochaine étape.
/// `null` si la course est finie ou si la destination n'est pas placée sur la carte.
Uri? adresseItineraire(Course k, Position? resto) {
  final (depart, arrivee) = switch (k.statut) {
    StatutCourse.proposee => (resto, k.position),
    StatutCourse.acceptee => (null, resto),
    StatutCourse.recuperee => (null, k.position),
    _ => (null, null),
  };
  if (arrivee == null) return null;
  String point(Position p) => '${p.lat},${p.lng}';
  return Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    if (depart != null) 'origin': point(depart),
    'destination': point(arrivee),
  });
}

Future<void> ouvrirItineraire(BuildContext context, Uri adresse) async {
  final messager = ScaffoldMessenger.of(context);
  final l = AppLocalizations.of(context);
  final ouvert = await launchUrl(adresse, mode: LaunchMode.externalApplication).catchError((Object _) => false);
  if (!ouvert) messager.showSnackBar(SnackBar(content: Text(l.offreItineraireErreur)));
}

/// Où en est le gain d'une course finie ; `null` s'il n'y a rien à dire (ancienne course, gain nul).
String? etatGain(BuildContext context, GainCourse? g) {
  if (g == null) return null;
  final l = AppLocalizations.of(context);
  final m = formaterXaf(context, g.aVerser);
  final verse = switch (g.versement) {
    StatutVersement.aucun => null,
    StatutVersement.retenu => l.gainRetenu(m),
    StatutVersement.enCours => l.gainEnCours(m),
    StatutVersement.bloque => l.gainBloque(m),
    StatutVersement.verse => l.gainVerse(m),
    StatutVersement.annule => l.gainAnnule,
  };
  final lignes = [if (g.especes > 0) l.gainEspeces(formaterXaf(context, g.especes)), ?verse];
  return lignes.isEmpty ? null : lignes.join('\n');
}

/// Rappel affiché tant que le livreur n'a pas de compte où recevoir ses gains.
class BandeauMobileMoney extends ConsumerWidget {
  const BandeauMobileMoney({super.key, required this.profil});
  final Livreur profil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (profil.dossier.mobileMoney != null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.only(top: Espace.e8),
      padding: const EdgeInsets.fromLTRB(Espace.e14, Espace.e12, Espace.e14, Espace.e4),
      decoration: BoxDecoration(color: Couleurs.safranClair, borderRadius: BorderRadius.circular(Rayons.carte)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.momoManquant, style: texte(14, graisse: 600)),
          TextButton(onPressed: () => modifierMobileMoney(context, ref, profil), child: Text(l.momoAjouter)),
        ],
      ),
    );
  }
}

/// Feuille de saisie du compte Mobile Money où la plateforme envoie les gains.
Future<void> modifierMobileMoney(BuildContext context, WidgetRef ref, Livreur profil) async {
  final compte = await showModalBottomSheet<CompteMobileMoney>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SaisieMobileMoney(actuel: profil.dossier.mobileMoney, telephone: profil.telephone),
  );
  if (compte == null || !context.mounted) return;
  await executer(context, () async {
    await ref.read(apiProvider).modifierMonProfilLivreur({
      'mobileMoney': {'operateur': compte.operateur.valeur, 'numero': compte.numero},
    });
    ref.invalidate(monProfilLivreurProvider);
  }, succes: AppLocalizations.of(context).momoEnregistre);
}

class _SaisieMobileMoney extends StatefulWidget {
  const _SaisieMobileMoney({this.actuel, this.telephone});
  final CompteMobileMoney? actuel;
  final String? telephone;

  @override
  State<_SaisieMobileMoney> createState() => _EtatSaisieMobileMoney();
}

class _EtatSaisieMobileMoney extends State<_SaisieMobileMoney> {
  late OperateurMobileMoney _operateur = widget.actuel?.operateur ?? OperateurMobileMoney.mtn;
  late final _numero = TextEditingController(
    text: (widget.actuel?.numero ?? widget.telephone ?? '').replaceFirst('+237', ''),
  );
  bool _erreur = false;

  @override
  void dispose() {
    _numero.dispose();
    super.dispose();
  }

  void _valider() {
    final numero = normaliserTelephone(_numero.text);
    if (numero == null) return setState(() => _erreur = true);
    Navigator.of(context).pop(CompteMobileMoney(operateur: _operateur, numero: numero));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.momoTitre, style: titre(Typo.section)),
            const SizedBox(height: Espace.e16),
            ChoixOperateur(valeur: _operateur, onChanged: (o) => setState(() => _operateur = o)),
            const SizedBox(height: Espace.e12),
            TextField(
              controller: _numero,
              keyboardType: TextInputType.phone,
              onChanged: (_) => _erreur ? setState(() => _erreur = false) : null,
              decoration: InputDecoration(
                labelText: l.champNumeroMobileMoney,
                helperText: l.livreurMomoAide,
                prefixText: '+237 ',
                errorText: _erreur ? l.erreurTelephoneFormat : null,
              ),
            ),
            const SizedBox(height: Espace.e16),
            FilledButton(onPressed: _valider, child: Text(l.actionEnregistrer)),
          ],
        ),
      ),
    );
  }
}
