import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/modeles.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../client/onglets_a_venir.dart' show couleursStatutReservation, libelleStatutReservation;
import '../pro/commun_pro.dart';
import 'etat_restaurateur.dart';

/// 14 · Réservations du restaurant, jour par jour.
class EcranReservationsResto extends ConsumerStatefulWidget {
  const EcranReservationsResto({super.key});

  @override
  ConsumerState<EcranReservationsResto> createState() => _EtatReservationsResto();
}

class _EtatReservationsResto extends ConsumerState<EcranReservationsResto> {
  static const _nbJours = 14;
  final _debut = DateUtils.dateOnly(DateTime.now());
  late final _jours = List.generate(_nbJours, (i) => DateUtils.addDaysToDate(_debut, i));
  late DateTime _jour = _debut;

  String _date(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// Un jour hors de la bande : plus loin, ou déjà passé.
  Future<void> _autreDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _jour,
      firstDate: DateUtils.addDaysToDate(_debut, -365),
      lastDate: DateUtils.addDaysToDate(_debut, 365),
    );
    if (d != null && mounted) setState(() => _jour = d);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final date = _date(_jour);
    final liste = ref.watch(reservationsRestoProvider(date));
    final aVenir = ref.watch(reservationsAVenirProvider).value ?? const <Reservation>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitreEcranPro(intitule: l.ongletReservations, sousTitre: ref.watch(monRestaurantProvider).value?.nom),
        SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
            itemCount: _jours.length,
            separatorBuilder: (_, _) => const SizedBox(width: Espace.e8),
            itemBuilder: (_, i) {
              final d = _jours[i];
              final actif = DateUtils.isSameDay(d, _jour);
              final enAttente = aVenir
                  .where((r) => r.date == _date(d) && r.statut == StatutReservation.demandee)
                  .length;
              return Semantics(
                selected: actif,
                button: true,
                child: GestureDetector(
                  onTap: () => setState(() => _jour = d),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 58,
                        height: 68,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: actif ? Couleurs.indigo : Couleurs.brume,
                          borderRadius: BorderRadius.circular(Rayons.champ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              DateFormat.E(l.localeName).format(d),
                              style: texte(12, graisse: 500, couleur: actif ? texteSurIndigo : Couleurs.gris),
                            ),
                            Text('${d.day}', style: titre(20, couleur: actif ? Couleurs.blanc : Couleurs.encre)),
                          ],
                        ),
                      ),
                      if (enAttente > 0)
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Container(
                            width: 20,
                            height: 20,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(color: Couleurs.safran, shape: BoxShape.circle),
                            child: Text('$enAttente', style: texte(11, graisse: 700)),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(DateFormat('EEEE d MMMM', l.localeName).format(_jour), style: texte(15, graisse: 700)),
              ),
              TextButton.icon(
                onPressed: _autreDate,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(l.reservationAutreDate),
              ),
            ],
          ),
        ),
        Expanded(
          child: asynchrone(context, liste, () => ref.invalidate(reservationsRestoProvider(date)), (rs) {
            if (rs.isEmpty) {
              return ListView(
                children: [
                  VidePro(
                    icone: Icons.event_seat_outlined,
                    titreVide: l.restoReservationsVide,
                    aide: l.restoReservationsVideAide,
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(Espace.e16),
              children: [
                _BilanJour(reservations: rs, places: ref.watch(monRestaurantProvider).value?.services.placesParCreneau),
                for (final r in rs) _CarteReservation(reservation: r),
              ],
            );
          }),
        ),
      ],
    );
  }
}

/// Résumé du jour : réservations actives, couverts, demandes à traiter et places prises par heure.
class _BilanJour extends StatelessWidget {
  const _BilanJour({required this.reservations, this.places});
  final List<Reservation> reservations;

  /// Places du restaurant par créneau.
  final int? places;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final actives = reservations.where((r) => r.active).toList();
    final aConfirmer = actives.where((r) => r.statut == StatutReservation.demandee).length;
    final parHeure = <String, int>{};
    for (final r in actives) {
      parHeure[r.heure] = (parHeure[r.heure] ?? 0) + r.personnes;
    }
    final heures = parHeure.keys.toList()..sort();
    return Padding(
      padding: const EdgeInsets.only(bottom: Espace.e16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              l.restoReservationsBilan(actives.length, actives.fold(0, (s, r) => s + r.personnes)),
              if (aConfirmer > 0) l.restoReservationsAConfirmer(aConfirmer),
            ].join(' · '),
            style: texte(14, graisse: 600),
          ),
          if (heures.isNotEmpty) ...[
            const SizedBox(height: Espace.e8),
            Text(l.restoPlacesPrises, style: texte(13, couleur: Couleurs.gris)),
            const SizedBox(height: Espace.e4),
            Wrap(
              spacing: Espace.e8,
              runSpacing: Espace.e8,
              children: [
                for (final h in heures)
                  Etiquette(
                    libelle: '$h · ${parHeure[h]}${places == null ? '' : '/$places'}',
                    fond: places != null && parHeure[h]! >= places! ? Couleurs.safranClair : Couleurs.brume,
                    couleur: Couleurs.encre,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Table et message facultatifs qui accompagnent la réponse du restaurant.
typedef _Reponse = ({String? table, String? message});

/// Feuille de réponse à une demande ; `null` si le restaurateur la ferme sans répondre.
///
/// Refuser ou annuler ([confirmer] faux) rembourse un client qui a payé : on le dit avant.
Future<_Reponse?> _demanderReponse(BuildContext context, {required Reservation reservation, required bool confirmer}) {
  final l = AppLocalizations.of(context);
  final action = confirmer
      ? l.restoConfirmerReservation
      : reservation.statut == StatutReservation.confirmee
      ? l.restoAnnulerReservation
      : l.restoRefuserReservation;
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  final table = TextEditingController();
  final message = TextEditingController();
  String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  return showModalBottomSheet<_Reponse>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, MediaQuery.viewInsetsOf(c).bottom + Espace.e16),
        child: StatefulBuilder(
          builder: (c, maj) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(action, style: titre(Typo.section)),
              if (!confirmer && reservation.payee) ...[
                const SizedBox(height: Espace.e8),
                Text(
                  l.restoRefusRembourse(formaterXaf(c, reservation.prix), formaterXaf(c, reservation.commission)),
                  style: texte(14, graisse: 600, couleur: Couleurs.pimentTexte),
                ),
              ],
              const SizedBox(height: Espace.e12),
              if (confirmer) ...[
                TextField(
                  controller: table,
                  maxLength: 30,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: l.restoTableFacultatif,
                    hintText: l.restoTableExemple,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: Espace.e12),
              ] else ...[
                Wrap(
                  spacing: Espace.e8,
                  runSpacing: Espace.e8,
                  children: [
                    for (final m in [l.restoRefusComplet, l.restoRefusFerme, l.restoRefusAutreHeure])
                      Puce(libelle: m, active: message.text == m, onTap: () => maj(() => message.text = m)),
                  ],
                ),
                const SizedBox(height: Espace.e12),
              ],
              TextField(
                controller: message,
                maxLength: 300,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => maj(() {}),
                decoration: InputDecoration(labelText: l.restoMessageFacultatif),
              ),
              const SizedBox(height: Espace.e12),
              ElevatedButton(
                onPressed: () => Navigator.of(c).pop((table: t(table), message: t(message))),
                child: Text(action),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CarteReservation extends ConsumerWidget {
  const _CarteReservation({required this.reservation});
  final Reservation reservation;

  Future<void> _repondre(BuildContext context, WidgetRef ref, StatutReservation s) async {
    final r = await _demanderReponse(context, reservation: reservation, confirmer: s == StatutReservation.confirmee);
    if (r != null && context.mounted) await _statut(context, ref, s, reponse: r);
  }

  Future<void> _statut(
    BuildContext context,
    WidgetRef ref,
    StatutReservation s, {
    _Reponse reponse = (table: null, message: null),
  }) => executer(context, () async {
    await ref
        .read(apiProvider)
        .changerStatutReservation(reservation.id, s, table: reponse.table, message: reponse.message);
    ref.invalidate(reservationsRestoProvider(reservation.date));
    ref.invalidate(reservationsAVenirProvider);
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final r = reservation;
    final (fond, encre) = couleursStatutReservation(r.statut);
    return CartePro(
      miseEnAvant: r.statut == StatutReservation.demandee,
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(r.heure, style: titre(20)),
              const SizedBox(width: Espace.e12),
              Expanded(child: Text(l.restoPersonnes(r.personnes), style: texte(14, graisse: 600))),
              Etiquette(libelle: libelleStatutReservation(l, r.statut), fond: fond, couleur: encre),
            ],
          ),
          const SizedBox(height: Espace.e4),
          Text(r.clientNom ?? l.roleClient, style: texte(15)),
          if (r.prix > 0)
            Text(
              [
                ?r.typeTable,
                if (r.remboursee)
                  l.reservationRemboursee(formaterXaf(context, r.prix))
                else
                  l.restoReservationPart(formaterXaf(context, r.prix), formaterXaf(context, r.prix - r.commission)),
              ].join(' · '),
              style: texte(14, graisse: 600),
            ),
          if (r.note != null && r.note!.isNotEmpty) Text(r.note!, style: texte(13, couleur: Couleurs.gris)),
          if (r.table != null)
            Text(l.reservationTable(r.table!), style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
          if (r.messageRestaurant != null) Text(r.messageRestaurant!, style: texte(13, couleur: Couleurs.gris)),
          if (r.active && r.clientTelephone != null)
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => unawaited(launchUrl(Uri(scheme: 'tel', path: r.clientTelephone))),
              icon: const Icon(Icons.phone_outlined, size: 18),
              label: Text(l.restoAppelerClient(r.clientTelephone!)),
            ),
          if (r.statut == StatutReservation.demandee) ...[
            const SizedBox(height: Espace.e12),
            PaireBoutons(
              secondaire: l.actionRefuser,
              onSecondaire: () => _repondre(context, ref, StatutReservation.refusee),
              principal: l.actionConfirmer,
              onPrincipal: () => _repondre(context, ref, StatutReservation.confirmee),
            ),
          ],
          if (r.statut == StatutReservation.confirmee) ...[
            const SizedBox(height: Espace.e12),
            PaireBoutons(
              secondaire: l.reservationStatutAbsent,
              onSecondaire: () => _statut(context, ref, StatutReservation.absent),
              principal: l.restoClientArrive,
              onPrincipal: () => _statut(context, ref, StatutReservation.honoree),
            ),
            Align(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Couleurs.pimentTexte),
                onPressed: () => _repondre(context, ref, StatutReservation.annulee),
                child: Text(l.restoAnnulerReservation),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
