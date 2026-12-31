import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../aide.dart';
import '../compte.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/squelettes.dart';
import '../connexion.dart';
import 'bons.dart';
import 'paiement_reservation.dart';

/// Commandes du client, les plus récentes d'abord. Rechargées à chaque ouverture de l'onglet.
final mesCommandesProvider = FutureProvider.autoDispose<List<Commande>>(
  (ref) async => (await ref.watch(apiProvider).listerMesCommandes(taillePage: 50)).elements,
);

/// Réservations du client, les plus proches d'abord.
final mesReservationsProvider = FutureProvider.autoDispose<List<Reservation>>((ref) async {
  final l = await ref.watch(apiProvider).listerMesReservations();
  return l..sort((a, b) => '${a.date} ${a.heure}'.compareTo('${b.date} ${b.heure}'));
});

/// Libellé court d'un statut de commande (repris des titres de l'écran de suivi).
String libelleStatutCommande(AppLocalizations l, Commande c) => switch (c.statut) {
  StatutCommande.recue => l.suiviRecue,
  StatutCommande.acceptee => l.suiviAcceptee,
  StatutCommande.enPreparation => l.suiviEnPreparation,
  StatutCommande.prete => c.mode == ModeCommande.livraison ? l.suiviPreteLivraison : l.suiviPreteRetrait,
  StatutCommande.enRoute => l.suiviEnRoute,
  StatutCommande.livree => l.suiviLivree,
  StatutCommande.servie => c.mode == ModeCommande.emporter ? l.suiviRecuperee : l.suiviServie,
  StatutCommande.refusee => l.suiviRefusee,
  StatutCommande.annulee => l.suiviAnnulee,
  StatutCommande.nonRemise => l.suiviNonRemise,
};

/// Couleurs de statut de la charte : reçue (piment), préparation (safran), en route (indigo), livrée (feuille).
(Color, Color) couleursStatutCommande(StatutCommande s) => switch (s) {
  StatutCommande.recue ||
  StatutCommande.acceptee ||
  StatutCommande.nonRemise => (Couleurs.pimentClair, Couleurs.pimentTexte),
  StatutCommande.enPreparation || StatutCommande.prete => (Couleurs.safranClair, const Color(0xFF7A5200)),
  StatutCommande.enRoute => (Couleurs.indigoClair, Couleurs.indigo),
  StatutCommande.livree || StatutCommande.servie => (Couleurs.feuilleClair, Couleurs.feuilleTexte),
  StatutCommande.refusee || StatutCommande.annulee => (Couleurs.brume, Couleurs.gris),
};

String libelleStatutReservation(AppLocalizations l, StatutReservation s) => switch (s) {
  StatutReservation.demandee => l.reservationStatutDemandee,
  StatutReservation.confirmee => l.reservationStatutConfirmee,
  StatutReservation.refusee => l.reservationStatutRefusee,
  StatutReservation.annulee => l.reservationStatutAnnulee,
  StatutReservation.honoree => l.reservationStatutHonoree,
  StatutReservation.absent => l.reservationStatutAbsent,
};

(Color, Color) couleursStatutReservation(StatutReservation s) => switch (s) {
  StatutReservation.demandee => (Couleurs.safranClair, const Color(0xFF7A5200)),
  StatutReservation.confirmee || StatutReservation.honoree => (Couleurs.feuilleClair, Couleurs.feuilleTexte),
  StatutReservation.refusee || StatutReservation.absent => (Couleurs.pimentClair, Couleurs.pimentTexte),
  StatutReservation.annulee => (Couleurs.brume, Couleurs.gris),
};

/// Gabarit commun des onglets : titre d'écran, puis contenu.
class _Onglet extends StatelessWidget {
  const _Onglet({required this.intitule, required this.enfant});
  final String intitule;
  final Widget enfant;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e16, Espace.e16, Espace.e8),
          child: Text(intitule, style: titre(Typo.titreEcran)),
        ),
        Expanded(child: enfant),
      ],
    ),
  );
}

class _Vide extends StatelessWidget {
  const _Vide({required this.icone, required this.titreVide, required this.aide, this.action});
  final IconData icone;
  final String titreVide;
  final String aide;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Espace.e24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 40, color: Couleurs.gris),
          const SizedBox(height: Espace.e12),
          Text(titreVide, textAlign: TextAlign.center, style: texte(16, graisse: 700)),
          const SizedBox(height: Espace.e4),
          Text(
            aide,
            textAlign: TextAlign.center,
            style: texte(14, couleur: Couleurs.gris),
          ),
          if (action != null) ...[const SizedBox(height: Espace.e16), action!],
        ],
      ),
    ),
  );
}

Widget _titreSection(String t) => Padding(
  padding: const EdgeInsets.fromLTRB(0, Espace.e16, 0, Espace.e8),
  child: Text(t, style: titre(Typo.section)),
);

class OngletCommandes extends ConsumerWidget {
  const OngletCommandes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final commandes = ref.watch(mesCommandesProvider);
    return _Onglet(
      intitule: l.ongletCommandes,
      enfant: commandes.when(
        loading: () => const SqueletteListe(),
        error: (e, _) =>
            BlocErreur(message: messageErreur(l, e), onReessayer: () => ref.invalidate(mesCommandesProvider)),
        data: (liste) {
          if (liste.isEmpty) {
            return _Vide(
              icone: Icons.shopping_bag_outlined,
              titreVide: l.commandesVide,
              aide: l.commandesVideAide,
              action: FilledButton(onPressed: () => context.go('/client/accueil'), child: Text(l.commandesExplorer)),
            );
          }
          final enCours = liste.where((c) => !c.statut.estFinal).toList();
          final terminees = liste.where((c) => c.statut.estFinal).toList();
          return RefreshIndicator(
            onRefresh: () {
              ref.invalidate(bonsProvider);
              return ref.refresh(mesCommandesProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e24),
              children: [
                const EncartBon(),
                if (enCours.isNotEmpty) ...[
                  _titreSection(l.commandesEnCours),
                  for (final c in enCours) _CarteCommande(commande: c),
                ],
                if (terminees.isNotEmpty) ...[
                  _titreSection(l.commandesTerminees),
                  for (final c in terminees) _CarteCommande(commande: c),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CarteCommande extends ConsumerWidget {
  const _CarteCommande({required this.commande});
  final Commande commande;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = commande;
    final (fond, encre) = couleursStatutCommande(c.statut);
    final quand = DateFormat('d MMM · HH:mm', l.localeName).format(c.creeLe.toLocal());
    final articles = c.lignes.fold<int>(0, (n, x) => n + x.quantite);
    return Padding(
      padding: const EdgeInsets.only(bottom: Espace.e12),
      child: Material(
        color: Couleurs.blanc,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Rayons.carte),
          side: const BorderSide(color: Couleurs.ligne),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Rayons.carte),
          onTap: () async {
            await context.push('/client/commandes/${c.id}/suivi');
            ref.invalidate(mesCommandesProvider);
          },
          child: Padding(
            padding: const EdgeInsets.all(Espace.e14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.restaurantNom ?? l.suiviNumero(c.numero),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texte(16, graisse: 700),
                      ),
                    ),
                    Text(formaterXaf(context, c.total), style: texte(15, graisse: 700)),
                  ],
                ),
                const SizedBox(height: Espace.e4),
                Meta([l.suiviNumero(c.numero), quand, l.suiviArticles(articles)]),
                const SizedBox(height: Espace.e8),
                Etiquette(libelle: libelleStatutCommande(l, c), fond: fond, couleur: encre),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OngletReservations extends ConsumerWidget {
  const OngletReservations({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final reservations = ref.watch(mesReservationsProvider);
    return _Onglet(
      intitule: l.ongletReservations,
      enfant: reservations.when(
        loading: () => const SqueletteListe(),
        error: (e, _) =>
            BlocErreur(message: messageErreur(l, e), onReessayer: () => ref.invalidate(mesReservationsProvider)),
        data: (liste) {
          if (liste.isEmpty) {
            return _Vide(
              icone: Icons.calendar_today_outlined,
              titreVide: l.reservationsVide,
              aide: l.reservationsVideAide,
              action: FilledButton(onPressed: () => context.go('/client/accueil'), child: Text(l.commandesExplorer)),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(mesReservationsProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e8, Espace.e16, Espace.e24),
              children: [for (final r in liste) _CarteReservation(reservation: r)],
            ),
          );
        },
      ),
    );
  }
}

class _CarteReservation extends ConsumerWidget {
  const _CarteReservation({required this.reservation});
  final Reservation reservation;

  Future<void> _annuler(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.reservationAnnulerConfirmer),
        content: reservation.payee
            ? Text(l.reservationAnnulerSansRemboursement(formaterXaf(c, reservation.prix)))
            : null,
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l.reservationGarder)),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(l.reservationAnnuler)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).changerStatutReservation(reservation.id, StatutReservation.annulee);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageErreur(l, e))));
      }
    }
    ref.invalidate(mesReservationsProvider);
  }

  Future<void> _payer(BuildContext context, WidgetRef ref) async {
    await payerReservation(context, reservation);
    ref.invalidate(mesReservationsProvider);
  }

  /// « Payée : 1 500 FCFA », « Remboursée : … » ; rien pour une réservation gratuite ou à payer.
  String? _libellePaiement(BuildContext context, AppLocalizations l) {
    final r = reservation;
    final montant = formaterXaf(context, r.prix);
    if (r.remboursee) return l.reservationRemboursee(montant);
    if (!r.payee) return null;
    // Refusée par le restaurant : le remboursement est demandé, l'opérateur ne l'a pas encore confirmé.
    return r.statut == StatutReservation.refusee
        ? l.reservationRemboursementEnCours(montant)
        : l.reservationPayee(montant);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final r = reservation;
    final paiement = _libellePaiement(context, l);
    final (fond, encre) = couleursStatutReservation(r.statut);
    final date = DateTime.tryParse(r.date);
    final jour = date == null ? r.date : DateFormat('EEEE d MMMM', l.localeName).format(date);
    final annulable = r.statut == StatutReservation.demandee || r.statut == StatutReservation.confirmee;
    return Container(
      margin: const EdgeInsets.only(bottom: Espace.e12),
      padding: const EdgeInsets.all(Espace.e14),
      decoration: BoxDecoration(
        color: Couleurs.blanc,
        borderRadius: BorderRadius.circular(Rayons.carte),
        border: Border.all(color: Couleurs.ligne),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(r.restaurantNom ?? '', style: texte(16, graisse: 700))),
              Etiquette(
                libelle: r.aPayer ? l.reservationStatutAPayer : libelleStatutReservation(l, r.statut),
                fond: fond,
                couleur: encre,
              ),
            ],
          ),
          const SizedBox(height: Espace.e4),
          Text(l.reservationLigne(jour, r.heure, r.personnes), style: texte(14, couleur: Couleurs.gris)),
          if (r.prix > 0) ...[
            const SizedBox(height: Espace.e4),
            Text([?r.typeTable, paiement ?? formaterXaf(context, r.prix)].join(' · '), style: texte(14, graisse: 600)),
          ],
          if (r.note != null && r.note!.isNotEmpty) ...[
            const SizedBox(height: Espace.e4),
            Text(r.note!, style: texte(13, couleur: Couleurs.gris)),
          ],
          if (r.clientNom != null) ...[
            const SizedBox(height: Espace.e4),
            Text(
              [l.reservationAuNom(r.clientNom!), ?r.clientTelephone].join(' · '),
              style: texte(13, couleur: Couleurs.gris),
            ),
          ],
          if (r.table != null) ...[
            const SizedBox(height: Espace.e8),
            Text(l.reservationTable(r.table!), style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
          ],
          if (r.messageRestaurant != null) ...[
            const SizedBox(height: Espace.e4),
            Text(l.reservationMessageResto(r.messageRestaurant!), style: texte(14)),
          ],
          if (r.aPayer) ...[
            const SizedBox(height: Espace.e12),
            if (r.payerAvant != null) ...[
              Text(
                l.reservationPayerAvant(DateFormat.Hm(l.localeName).format(r.payerAvant!.toLocal())),
                style: texte(13, couleur: Couleurs.gris),
              ),
              const SizedBox(height: Espace.e8),
            ],
            FilledButton(
              onPressed: () => _payer(context, ref),
              child: Text(l.actionPayer(formaterXaf(context, r.prix))),
            ),
          ],
          const SizedBox(height: Espace.e8),
          Wrap(
            spacing: Espace.e16,
            children: [
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => context.push('/client/restaurants/${r.restaurantId}'),
                child: Text(l.reservationVoirResto),
              ),
              if (annulable)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Couleurs.pimentTexte, padding: EdgeInsets.zero),
                  onPressed: () => _annuler(context, ref),
                  child: Text(l.reservationAnnuler),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class OngletProfil extends ConsumerWidget {
  const OngletProfil({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final u = ref.watch(sessionProvider).utilisateur;
    return _Onglet(
      intitule: u?.nom ?? l.ongletProfil,
      enfant: ListView(
        padding: const EdgeInsets.all(Espace.e16),
        children: [
          const SectionCompte(espace: Role.client),
          const LiensAide(espace: Role.client),
          Row(
            children: [
              Expanded(child: Text(l.langue, style: texte(15, graisse: 600))),
              const BasculeLangue(surFondClair: true),
            ],
          ),
          const SizedBox(height: Espace.e24),
          OutlinedButton(
            onPressed: () => ref.read(sessionProvider.notifier).deconnecter(),
            child: Text(l.actionSeDeconnecter),
          ),
        ],
      ),
    );
  }
}
