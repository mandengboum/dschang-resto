import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/erreur_api.dart';
import '../api/modeles.dart';
import '../api/modeles_sprint2.dart';
import '../etat/alertes.dart';
import '../etat/fournisseurs.dart';
import '../etat/notifications.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import '../ui/composants.dart';
import '../ui/notifications.dart';

/// Boîte de notifications, commune aux quatre espaces.
class EcranNotifications extends ConsumerStatefulWidget {
  const EcranNotifications({super.key, required this.espace});
  final Role espace;

  @override
  ConsumerState<EcranNotifications> createState() => _EtatEcranNotifications();
}

class _EtatEcranNotifications extends ConsumerState<EcranNotifications> {
  @override
  void initState() {
    super.initState();
    unawaited(Future.microtask(() => ref.read(notificationsProvider.notifier).actualiser()));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final e = ref.watch(notificationsProvider);
    final controleur = ref.read(notificationsProvider.notifier);
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EnTeteSimple(
                intitule: l.notifications,
                sousTitre: e.nonLues > 0 ? l.notificationsNombre(e.nonLues) : null,
              ),
              if (e.nonLues > 0)
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Espace.e8),
                    child: TextButton.icon(
                      onPressed: controleur.toutMarquerLu,
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: Text(l.notificationsToutLire),
                    ),
                  ),
                ),
              const _CarteAlertes(),
              Expanded(
                child: e.erreur != null
                    ? BlocErreur(message: messageErreur(l, e.erreur!), onReessayer: controleur.actualiser)
                    : !e.chargee
                    ? const _Squelette()
                    : RefreshIndicator(
                        onRefresh: controleur.actualiser,
                        child: _Liste(etat: e),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Liste extends ConsumerWidget {
  const _Liste({required this.etat});
  final EtatNotifications etat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    if (etat.elements.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(Espace.e24, 80, Espace.e24, Espace.e24),
        children: [
          const Icon(Icons.notifications_none_rounded, size: 40, color: Couleurs.gris),
          const SizedBox(height: Espace.e12),
          Text(l.notificationsVide, textAlign: TextAlign.center, style: texte(16, graisse: 700)),
          const SizedBox(height: Espace.e4),
          Text(
            l.notificationsVideAide,
            textAlign: TextAlign.center,
            style: texte(14, couleur: Couleurs.gris),
          ),
        ],
      );
    }
    final maintenant = DateTime.now();
    final aujourdhui = DateTime(maintenant.year, maintenant.month, maintenant.day);
    final hier = DateTime(maintenant.year, maintenant.month, maintenant.day - 1);
    String groupe(NotificationApp n) {
      final le = n.creeLe.toLocal();
      if (!le.isBefore(aujourdhui)) return l.notificationsAujourdhui;
      return le.isBefore(hier) ? l.notificationsPlusTot : l.notificationsHier;
    }

    final lignes = <Object>[];
    String? precedent;
    for (final n in etat.elements) {
      final g = groupe(n);
      if (g != precedent) lignes.add(g);
      precedent = g;
      lignes.add(n);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (s) {
        if (s.metrics.extentAfter < 300) unawaited(ref.read(notificationsProvider.notifier).chargerSuite());
        return false;
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e24),
        itemCount: lignes.length + (etat.aUneSuite ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == lignes.length) {
            // Aussi pour une première page trop courte pour défiler.
            unawaited(
              Future.microtask(() {
                if (context.mounted) ref.read(notificationsProvider.notifier).chargerSuite();
              }),
            );
            return const Padding(
              padding: EdgeInsets.all(Espace.e16),
              child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            );
          }
          final x = lignes[i];
          return x is NotificationApp
              ? _Ligne(notification: x, maintenant: maintenant)
              : Padding(
                  padding: const EdgeInsets.only(top: Espace.e16, bottom: Espace.e8),
                  child: Semantics(header: true, child: Text('$x', style: titre(Typo.sousTitre))),
                );
        },
      ),
    );
  }
}

class _Ligne extends ConsumerWidget {
  const _Ligne({required this.notification, required this.maintenant});
  final NotificationApp notification;
  final DateTime maintenant;

  String _quand(AppLocalizations l) {
    final le = notification.creeLe.toLocal();
    final minutes = maintenant.difference(le).inMinutes;
    if (minutes < 1) return l.notificationsInstant;
    if (minutes < 60) return l.notificationsIlYA(minutes);
    final heure = DateFormat.Hm(l.localeName).format(le);
    if (maintenant.difference(le).inHours < 48 && maintenant.day - le.day <= 1) return heure;
    return '${DateFormat.MMMd(l.localeName).format(le)}, $heure';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final n = notification;
    return Padding(
      padding: const EdgeInsets.only(bottom: Espace.e8),
      child: Material(
        color: n.lue ? Couleurs.blanc : Couleurs.brume,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Rayons.carte),
          side: const BorderSide(color: Couleurs.ligne),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => ouvrirNotification(ref, type: n.type, lien: n.lien, id: n.id, sinonBoite: false),
          child: Padding(
            padding: const EdgeInsets.all(Espace.e12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconeNotification(type: n.type),
                const SizedBox(width: Espace.e12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(n.titre, style: texte(15, graisse: n.lue ? 500 : 700)),
                          ),
                          const SizedBox(width: Espace.e8),
                          Text(_quand(l), style: texte(12, couleur: Couleurs.gris)),
                          if (!n.lue) ...[
                            const SizedBox(width: Espace.e8),
                            Semantics(
                              label: l.notificationsNonLue,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(color: Couleurs.piment, shape: BoxShape.circle),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: Espace.e4),
                      Text(n.texte, style: texte(14, couleur: Couleurs.gris)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Invitation à activer les alertes du navigateur (web seulement) : la question n'est posée qu'après un clic.
class _CarteAlertes extends ConsumerStatefulWidget {
  const _CarteAlertes();

  @override
  ConsumerState<_CarteAlertes> createState() => _EtatCarteAlertes();
}

class _EtatCarteAlertes extends ConsumerState<_CarteAlertes> {
  Future<void> _activer() async {
    final messager = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);
    final etat = await ref.read(alertesProvider).demander();
    if (!mounted) return;
    setState(() {});
    if (etat == EtatAlertes.accordees) {
      messager.showSnackBar(SnackBar(content: Text(l.notificationsAlertesActivees)));
      // Avec Firebase configuré, les alertes arrivent aussi onglet fermé.
      unawaited(ref.read(enregistreurAppareilProvider).enregistrer(ref.read(apiProvider), demander: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final etat = ref.read(alertesProvider).etat;
    if (etat == EtatAlertes.indisponible || etat == EtatAlertes.accordees) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final refusees = etat == EtatAlertes.refusees;
    return Container(
      margin: const EdgeInsets.fromLTRB(Espace.e16, Espace.e4, Espace.e16, Espace.e8),
      padding: const EdgeInsets.all(Espace.e14),
      decoration: BoxDecoration(
        color: refusees ? Couleurs.brume : Couleurs.indigoClair,
        borderRadius: BorderRadius.circular(Rayons.carte),
      ),
      child: refusees
          ? Text(l.notificationsAlertesRefusees, style: texte(13, couleur: Couleurs.gris))
          : Wrap(
              spacing: Espace.e16,
              runSpacing: Espace.e12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l.notificationsAlertesTitre, style: texte(15, graisse: 700)),
                    const SizedBox(height: 2),
                    Text(l.notificationsAlertesAide, style: texte(13, couleur: Couleurs.gris)),
                  ],
                ),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _activer,
                  child: Text(l.notificationsAlertesActiver),
                ),
              ],
            ),
    );
  }
}

/// Silhouettes de lignes pendant le premier chargement.
class _Squelette extends StatelessWidget {
  const _Squelette();

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: const EdgeInsets.all(Espace.e16),
    itemCount: 5,
    itemBuilder: (_, _) => Container(
      height: 76,
      margin: const EdgeInsets.only(bottom: Espace.e8),
      decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.carte)),
    ),
  );
}
