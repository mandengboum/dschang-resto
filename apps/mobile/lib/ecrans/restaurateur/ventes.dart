import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../pro/commun_pro.dart';
import 'etat_restaurateur.dart';

/// « 13 au 19 déc. » pour une période.
String libelleBornes(AppLocalizations l, Periode p) {
  final b = p.bornes();
  final du = DateTime.parse(b.du);
  final au = DateTime.parse(b.au);
  final f = DateFormat.MMMd(l.localeName);
  return p == Periode.jour ? f.format(au) : l.proDuAu(DateFormat.d(l.localeName).format(du), f.format(au));
}

/// 13 · Ventes et rapport PDF.
class EcranVentesResto extends ConsumerStatefulWidget {
  const EcranVentesResto({super.key});

  @override
  ConsumerState<EcranVentesResto> createState() => _EtatVentesResto();
}

class _EtatVentesResto extends ConsumerState<EcranVentesResto> {
  Periode _periode = Periode.semaine;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final stats = ref.watch(statsRestoProvider(_periode));
    return Column(
      children: [
        EnTetePro(surtitre: '${_periode.libelle(l)} · ${libelleBornes(l, _periode)}', intitule: l.restoVentesTitre),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Espace.e16),
            children: [
              SelecteurPeriode(valeur: _periode, onChanged: (p) => setState(() => _periode = p)),
              const SizedBox(height: Espace.e16),
              asynchrone(
                context,
                stats,
                () => ref.invalidate(statsRestoProvider(_periode)),
                (s) => BlocVentes(stats: s, periode: _periode),
              ),
              const SizedBox(height: Espace.e16),
              FilledButton.icon(
                onPressed: () {
                  final b = _periode.bornes();
                  rapportTelecharge(
                    context,
                    nomRapport(ref.read(monRestaurantProvider).value?.nom ?? 'restaurant', b),
                    () async {
                      final r = await ref.read(monRestaurantProvider.future);
                      return ref.read(apiProvider).telechargerRapportRestaurant(r.id, du: b.du, au: b.au);
                    },
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(l.proTelechargerRapport),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ce qui revient au restaurant : ventes moins commissions, celles des commandes remboursées comprises.
class BlocNet extends StatelessWidget {
  const BlocNet({super.key, required this.stats});
  final Statistiques stats;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = stats;
    Widget ligne(String libelle, String valeur, {bool fort = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Espace.e4),
      child: Row(
        children: [
          Expanded(
            child: Text(libelle, style: texte(14, graisse: fort ? 700 : 400)),
          ),
          const SizedBox(width: Espace.e8),
          Text(valeur, style: texte(fort ? 16 : 14, graisse: 700, couleur: fort ? Couleurs.indigo : Couleurs.encre)),
        ],
      ),
    );
    return CartePro(
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ligne(l.ventesNet, formaterXaf(context, s.net), fort: true),
          ligne(l.ventesCommissions, formaterXaf(context, s.commissions)),
          if (s.bonsRestaurants > 0) ligne(l.ventesBons, formaterXaf(context, s.bonsRestaurants)),
          if (s.remboursements > 0) ...[
            ligne(l.ventesDontRemboursees, formaterXaf(context, s.commissionsRemboursements)),
            ligne(l.ventesRembourse, formaterXaf(context, s.remboursements)),
          ],
          const SizedBox(height: Espace.e4),
          Text(l.ventesNetAide, style: texte(12, couleur: Couleurs.gris)),
          if (s.bonsRestaurants > 0) ...[
            const SizedBox(height: Espace.e4),
            Text(l.ventesBonsAide, style: texte(12, couleur: Couleurs.gris)),
          ],
          if (s.reservationsCommissions > 0) ...[
            const Divider(height: Espace.e24),
            ligne(l.ventesReservationsNet, formaterXaf(context, s.reservationsNet), fort: true),
            ligne(l.ventesReservations, formaterXaf(context, s.reservationsMontant)),
            ligne(l.ventesReservationsPart, formaterXaf(context, s.reservationsCommissions)),
            if (s.reservationsRemboursements > 0)
              ligne(l.ventesReservationsRembourse, formaterXaf(context, s.reservationsRemboursements)),
            const SizedBox(height: Espace.e4),
            Text(l.ventesReservationsAide, style: texte(12, couleur: Couleurs.gris)),
          ],
        ],
      ),
    );
  }
}

/// Carte du chiffre d'affaires, net du restaurant, barres par jour et plats les plus vendus (réutilisé par l'admin).
class BlocVentes extends StatelessWidget {
  const BlocVentes({super.key, required this.stats, required this.periode, this.plats = true});
  final Statistiques stats;
  final Periode periode;
  final bool plats;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = stats;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(Espace.e16),
          decoration: BoxDecoration(color: Couleurs.indigo, borderRadius: BorderRadius.circular(Rayons.carte)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.proChiffreAffaires, style: texte(13, graisse: 500, couleur: texteSurIndigo)),
              const SizedBox(height: Espace.e4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formaterXaf(context, s.chiffreAffaires),
                  style: titre(30, graisse: 800, couleur: Couleurs.blanc),
                ),
              ),
              const SizedBox(height: Espace.e4),
              Text(
                l.proCommandesPanierMoyen(s.commandes, formaterXaf(context, s.panierMoyen)),
                style: texte(13, couleur: texteSurIndigo),
              ),
            ],
          ),
        ),
        const SizedBox(height: Espace.e12),
        BlocNet(stats: s),
        if (periode != Periode.jour && s.parJour.isNotEmpty) ...[
          const SizedBox(height: Espace.e20),
          BarresJours(jours: s.parJour),
        ],
        if (plats) ...[
          titreSection(l.proPlatsLesPlusVendus),
          if (s.platsLesPlusVendus.isEmpty)
            Text(l.proAucuneVente, style: texte(14, couleur: Couleurs.gris))
          else
            for (final p in s.platsLesPlusVendus.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Espace.e8),
                child: Row(
                  children: [
                    Visuel(largeur: 40, hauteur: 40, rayon: 10, graine: p.nom),
                    const SizedBox(width: Espace.e12),
                    Expanded(child: Text(p.nom, style: texte(15, graisse: 600))),
                    Text(l.proVendus(p.quantite), style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
                  ],
                ),
              ),
        ],
      ],
    );
  }
}

/// Barres verticales du chiffre d'affaires par jour ; la meilleure journée en safran.
class BarresJours extends StatelessWidget {
  const BarresJours({super.key, required this.jours});
  final List<VentesJour> jours;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // Au-delà de 10 jours, on regroupe par semaine pour garder des barres lisibles.
    final groupes = <(String, int)>[];
    if (jours.length <= 10) {
      for (final j in jours) {
        groupes.add((
          DateFormat.E(l.localeName).format(DateTime.parse(j.date)).substring(0, 1).toUpperCase(),
          j.chiffreAffaires,
        ));
      }
    } else {
      for (var i = 0; i < jours.length; i += 7) {
        final s = jours.skip(i).take(7);
        groupes.add((
          DateFormat.d(l.localeName).format(DateTime.parse(s.first.date)),
          s.fold(0, (a, j) => a + j.chiffreAffaires),
        ));
      }
    }
    final max = groupes.fold(0, (m, g) => g.$2 > m ? g.$2 : m);
    return Semantics(
      label: l.proGraphiqueVentes,
      child: SizedBox(
        height: 140,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final g in groupes)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        height: max == 0 ? 6 : 6 + 104 * g.$2 / max,
                        decoration: BoxDecoration(
                          color: g.$2 == max && max > 0 ? Couleurs.safran : Couleurs.indigoClair,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(height: Espace.e8),
                      Text(g.$1, style: texte(12, couleur: Couleurs.gris)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
