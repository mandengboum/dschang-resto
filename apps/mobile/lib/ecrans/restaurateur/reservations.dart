import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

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
  final _jours = List.generate(7, (i) => DateTime.now().add(Duration(days: i)));
  int _choisi = 0;

  String _date(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final date = _date(_jours[_choisi]);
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
              final actif = i == _choisi;
              final enAttente = aVenir
                  .where((r) => r.date == _date(d) && r.statut == StatutReservation.demandee)
                  .length;
              return Semantics(
                selected: actif,
                button: true,
                child: GestureDetector(
                  onTap: () => setState(() => _choisi = i),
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
              children: [for (final r in rs) _CarteReservation(reservation: r)],
            );
          }),
        ),
      ],
    );
  }
}

class _CarteReservation extends ConsumerWidget {
  const _CarteReservation({required this.reservation});
  final Reservation reservation;

  Future<void> _statut(BuildContext context, WidgetRef ref, StatutReservation s) => executer(context, () async {
    await ref.read(apiProvider).changerStatutReservation(reservation.id, s);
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
          if (r.note != null && r.note!.isNotEmpty) Text(r.note!, style: texte(13, couleur: Couleurs.gris)),
          if (r.statut == StatutReservation.demandee) ...[
            const SizedBox(height: Espace.e12),
            PaireBoutons(
              secondaire: l.actionRefuser,
              onSecondaire: () => _statut(context, ref, StatutReservation.refusee),
              principal: l.actionConfirmer,
              onPrincipal: () => _statut(context, ref, StatutReservation.confirmee),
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
          ],
        ],
      ),
    );
  }
}
