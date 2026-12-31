import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/modeles.dart';
import '../api/modeles_sprint2.dart';
import '../etat/alertes.dart';
import '../etat/fournisseurs.dart';
import '../etat/notifications.dart';
import '../l10n/gen/app_localizations.dart';
import '../routeur.dart';
import '../theme/tokens.g.dart';
import 'adaptatif.dart';
import 'composants.dart';

/// Icône et couleurs (fond, trait) d'un type de notification.
(IconData, Color, Color) aspectNotification(String type) => switch (type) {
  'commande_nouvelle' || 'commande_statut' => (Icons.shopping_bag_outlined, Couleurs.indigoClair, Couleurs.indigo),
  'paiement_reussi' ||
  'paiement_rembourse' ||
  'commande_remboursee' ||
  'restaurant_decide' ||
  'livreur_decide' ||
  'gain_verse' => (Icons.verified_outlined, Couleurs.feuilleClair, Couleurs.feuilleTexte),
  'commande_annulee_client' ||
  'reservation_annulee_client' ||
  'paiement_echoue' ||
  'course_refusee' ||
  'code_bloque' ||
  'gain_bloque' ||
  'livraison_probleme' ||
  'commande_retard' ||
  'livraison_non_remise' ||
  'course_non_remise' => (Icons.error_outline_rounded, Couleurs.pimentClair, Couleurs.pimentTexte),
  'reservation_nouvelle' ||
  'reservation_statut' ||
  'reservation_rappel' => (Icons.calendar_today_outlined, Couleurs.safranClair, CouleursStatut.preparationTexte),
  'course_proposee' ||
  'plat_remis' ||
  'collaboration_demandee' ||
  'collaboration_decidee' ||
  'livreur_a_valider' => (Icons.two_wheeler_outlined, Couleurs.indigoClair, Couleurs.indigo),
  'livreur_note' ||
  'avis_publie' ||
  'avis_reponse' => (Icons.star_outline_rounded, Couleurs.safranClair, CouleursStatut.preparationTexte),
  'commentaire_nouveau' ||
  'commentaire_reponse' => (Icons.chat_bubble_outline_rounded, Couleurs.indigoClair, Couleurs.indigo),
  'contenu_signale' || 'contenu_retire' => (Icons.flag_outlined, Couleurs.pimentClair, Couleurs.pimentTexte),
  'restaurant_a_valider' => (Icons.storefront_outlined, Couleurs.indigoClair, Couleurs.indigo),
  'reclamation_ouverte' ||
  'reclamation_a_trancher' ||
  'reclamation_tranchee' => (Icons.flag_outlined, Couleurs.indigoClair, Couleurs.indigo),
  'bon_offert' ||
  'prime_gagnee' ||
  'prime_versee' => (Icons.card_giftcard_rounded, Couleurs.feuilleClair, Couleurs.feuilleTexte),
  'avertissement' ||
  'bon_a_charge' ||
  'prime_bloquee' => (Icons.timer_outlined, Couleurs.pimentClair, Couleurs.pimentTexte),
  'raison_a_examiner' || 'raison_tranchee' => (Icons.timer_outlined, Couleurs.indigoClair, Couleurs.indigo),
  'annonce' => (Icons.campaign_outlined, Couleurs.safranClair, CouleursStatut.preparationTexte),
  _ => (Icons.notifications_none_rounded, Couleurs.brume, Couleurs.gris),
};

class IconeNotification extends StatelessWidget {
  const IconeNotification({super.key, required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    final (icone, fond, trait) = aspectNotification(type);
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: fond, shape: BoxShape.circle),
        child: Icon(icone, size: 20, color: trait),
      ),
    );
  }
}

/// Cloche des en-têtes, avec le nombre de notifications non lues.
class BoutonNotifications extends ConsumerWidget {
  const BoutonNotifications({super.key, required this.espace, this.taille = 40, this.fond = Couleurs.blanc});
  final Role espace;
  final double taille;
  final Color fond;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final n = ref.watch(notificationsProvider.select((e) => e.nonLues));
    return Badge(
      isLabelVisible: n > 0,
      label: Text(n > 99 ? '99+' : '$n'),
      backgroundColor: Couleurs.piment,
      child: BoutonIcone(
        icone: n > 0 ? Icons.notifications_active_outlined : Icons.notifications_none_rounded,
        libelle: n > 0 ? '${l.notifications}, ${l.notificationsNombre(n)}' : l.notifications,
        taille: taille,
        fond: fond,
        onPressed: () {
          final chemin = '/${espace.valeur}/notifications';
          if (GoRouterState.of(context).uri.path != chemin) context.push(chemin);
        },
      ),
    );
  }
}

/// Ouvre l'écran lié à une notification et relit ses données. Sans écran lié, mène à la boîte si [sinonBoite].
void ouvrirNotification(WidgetRef ref, {required String type, String? lien, String? id, bool sinonBoite = true}) {
  final u = ref.read(sessionProvider).utilisateur;
  if (u == null) return;
  if (id != null) unawaited(ref.read(notificationsProvider.notifier).marquerLue(id));
  final routeur = ref.read(routeurProvider);
  final chemin = destinationNotification(type, lien, u.roles);
  if (chemin == null) {
    if (!sinonBoite) return;
    final actuel = espaceDuChemin(routeur.state.uri.path) ?? u.rolePrincipal;
    routeur.go('/${actuel.valeur}/notifications');
    return;
  }
  relireOnglet(ref, chemin);
  // Une page de détail garde le retour vers l'écran courant ; un onglet le remplace.
  final detail = RegExp(
    r'^/(client/(commandes|restaurants)/|admin/(reclamations|avertissements|avis)$|restaurateur/avis$|livreur/(notes|ponctualite)$)',
  ).hasMatch(chemin);
  if (routeur.state.uri.path == chemin) return;
  detail ? unawaited(routeur.push(chemin)) : routeur.go(chemin);
}

/// Placé au-dessus de toutes les pages : montre une bannière à l'arrivée d'une notification, une alerte du
/// navigateur si l'onglet est en arrière-plan, et ouvre le bon écran quand un push est touché.
class HoteNotifications extends ConsumerStatefulWidget {
  const HoteNotifications({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<HoteNotifications> createState() => _EtatHote();
}

class _EtatHote extends ConsumerState<HoteNotifications> {
  final _abonnements = <StreamSubscription<void>>[];
  late final AppLifecycleListener _cycle;
  Timer? _fermeture;
  List<NotificationApp> _visibles = const [];

  /// Push touché avant que la session soit lue (lancement de l'app) : ouvert dès la connexion.
  Map<String, String>? _enAttente;

  @override
  void initState() {
    super.initState();
    final push = ref.read(enregistreurAppareilProvider);
    _abonnements
      ..add(push.receptions.listen((_) => _controleur.actualiser(rapide: true), onError: (_) {}))
      ..add(push.ouvertures.listen(_ouvrirPush, onError: (_) {}))
      ..add(ref.read(alertesProvider).ouvertures.listen(_ouvrirPush, onError: (_) {}));
    _cycle = AppLifecycleListener(
      // Sur le web, un onglet masqué continue de relire la boîte : c'est lui qui déclenche l'alerte.
      onHide: () => kIsWeb ? null : _controleur.suspendre(),
      onShow: () => _controleur.reprendre(),
    );
  }

  ControleurNotifications get _controleur => ref.read(notificationsProvider.notifier);

  @override
  void dispose() {
    _fermeture?.cancel();
    _cycle.dispose();
    for (final a in _abonnements) {
      unawaited(a.cancel());
    }
    super.dispose();
  }

  void _ouvrirPush(Map<String, String> donnees) {
    if (!ref.read(sessionProvider).connecte) {
      _enAttente = donnees;
      return;
    }
    ouvrirNotification(ref, type: donnees['type'] ?? '', lien: donnees['lien'], id: donnees['notificationId']);
  }

  void _surArrivee(List<NotificationApp> arrivees) {
    final roles = ref.read(sessionProvider).utilisateur?.roles ?? const <Role>[];
    final actuel = ref.read(routeurProvider).state.uri.path;
    final aMontrer = <NotificationApp>[];
    for (final n in arrivees) {
      final chemin = destinationNotification(n.type, n.lien, roles);
      if (chemin != null) relireOnglet(ref, chemin);
      // L'écran concerné est déjà sous les yeux de l'utilisateur, ou la boîte elle-même.
      if (chemin != actuel && !actuel.endsWith('/notifications')) aMontrer.add(n);
    }
    final alertes = ref.read(alertesProvider);
    // Avec un appareil enregistré, Firebase affiche déjà l'alerte.
    if (alertes.horsChamp && ref.read(enregistreurAppareilProvider).jetonEnregistre == null) {
      for (final n in arrivees.take(3)) {
        alertes.afficher(
          id: n.id,
          titre: n.titre,
          texte: n.texte,
          onClic: () {
            if (mounted) ouvrirNotification(ref, type: n.type, lien: n.lien, id: n.id);
          },
        );
      }
    }
    if (aMontrer.isEmpty) return;
    setState(() => _visibles = aMontrer);
    _fermeture?.cancel();
    _fermeture = Timer(Duration(seconds: MediaQuery.accessibleNavigationOf(context) ? 15 : 6), _fermer);
  }

  void _fermer() {
    _fermeture?.cancel();
    if (mounted) setState(() => _visibles = const []);
  }

  void _toucher() {
    final n = _visibles.first;
    final plusieurs = _visibles.length > 1;
    _fermer();
    if (plusieurs) {
      ouvrirNotification(ref, type: 'annonce');
    } else {
      ouvrirNotification(ref, type: n.type, lien: n.lien, id: n.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(notificationsProvider.select((e) => e.arrivees), (_, a) {
      if (a.isNotEmpty) _surArrivee(a);
    });
    ref.listen(sessionProvider.select((s) => s.connecte), (_, connecte) {
      if (!connecte) return _fermer();
      final d = _enAttente;
      _enAttente = null;
      // Laisse le routeur quitter l'écran de chargement avant d'ouvrir la page visée.
      if (d != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _ouvrirPush(d) : null);
    });
    final sansMouvement = MediaQuery.disableAnimationsOf(context);
    final large = estLarge(context);
    return Stack(
      children: [
        widget.child,
        Positioned(
          top: large ? 76 : 0,
          right: 0,
          left: large ? null : 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.all(Espace.e12),
              child: AnimatedSwitcher(
                duration: sansMouvement ? Duration.zero : const Duration(milliseconds: 240),
                reverseDuration: sansMouvement ? Duration.zero : const Duration(milliseconds: 160),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (enfant, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, -0.25), end: Offset.zero).animate(a),
                    child: enfant,
                  ),
                ),
                child: _visibles.isEmpty
                    ? const SizedBox.shrink()
                    : _Banniere(
                        key: ValueKey(_visibles.first.id),
                        notifications: _visibles,
                        onOuvrir: _toucher,
                        onFermer: _fermer,
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Banniere extends StatelessWidget {
  const _Banniere({super.key, required this.notifications, required this.onOuvrir, required this.onFermer});
  final List<NotificationApp> notifications;
  final VoidCallback onOuvrir;
  final VoidCallback onFermer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final n = notifications.first;
    final plusieurs = notifications.length > 1;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Dismissible(
        key: ValueKey('banniere-${n.id}'),
        direction: DismissDirection.up,
        onDismissed: (_) => onFermer(),
        child: Semantics(
          liveRegion: true,
          container: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Rayons.carte),
              boxShadow: ombreCarteFlottante,
            ),
            child: Material(
              color: Couleurs.blanc,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Rayons.carte),
                side: const BorderSide(color: Couleurs.ligne),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onOuvrir,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Espace.e12, Espace.e12, Espace.e4, Espace.e12),
                  child: Row(
                    children: [
                      IconeNotification(type: n.type),
                      const SizedBox(width: Espace.e12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              plusieurs ? l.notificationsNouvelles(notifications.length) : n.titre,
                              style: texte(15, graisse: 700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              n.texte,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: texte(13, couleur: Couleurs.gris),
                            ),
                          ],
                        ),
                      ),
                      BoutonIcone(
                        icone: Icons.close_rounded,
                        libelle: MaterialLocalizations.of(context).closeButtonTooltip,
                        couleur: Couleurs.gris,
                        onPressed: onFermer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
