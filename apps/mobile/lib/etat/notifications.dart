import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/modeles.dart';
import '../api/modeles_sprint2.dart';
import 'fournisseurs.dart';

/// Délai entre deux relectures de la boîte. Le push Firebase, s'il est configuré, la relit aussitôt.
final intervalleNotificationsProvider = Provider<Duration>((ref) => Duration(seconds: modeDemo ? 5 : 20));

class EtatNotifications {
  const EtatNotifications({
    this.elements = const [],
    this.nonLues = 0,
    this.total = 0,
    this.chargee = false,
    this.erreur,
    this.suiteEnCours = false,
    this.arrivees = const [],
  });

  /// Plus récentes d'abord.
  final List<NotificationApp> elements;
  final int nonLues;
  final int total;
  final bool chargee;

  /// Échec du premier chargement ; les relectures ratées ensuite sont silencieuses.
  final Object? erreur;
  final bool suiteEnCours;

  /// Reçues à la dernière relecture ; une nouvelle liste à chaque arrivée (bannière, alerte du navigateur).
  final List<NotificationApp> arrivees;

  bool get aUneSuite => elements.length < total;

  EtatNotifications avec({
    List<NotificationApp>? elements,
    int? nonLues,
    int? total,
    bool? suiteEnCours,
    List<NotificationApp>? arrivees,
  }) => EtatNotifications(
    elements: elements ?? this.elements,
    nonLues: nonLues ?? this.nonLues,
    total: total ?? this.total,
    chargee: chargee,
    erreur: erreur,
    suiteEnCours: suiteEnCours ?? this.suiteEnCours,
    arrivees: arrivees ?? this.arrivees,
  );
}

/// Boîte de notifications de l'utilisateur connecté, relue régulièrement tant que l'app est ouverte.
class ControleurNotifications extends Notifier<EtatNotifications> {
  static const _taillePage = 20;

  /// Relecture périodique : quelques éléments suffisent, pour ménager le forfait de données.
  static const _tailleRelecture = 5;

  Timer? _minuteur;

  /// Change à chaque session et à chaque marquage : une réponse partie avant est ignorée.
  int _version = 0;

  @override
  EtatNotifications build() {
    final id = ref.watch(sessionProvider.select((s) => s.utilisateur?.id));
    _version++;
    ref.onDispose(_arreter);
    if (id != null) {
      _demarrer();
      unawaited(Future.microtask(actualiser));
    }
    return const EtatNotifications();
  }

  void _arreter() {
    _minuteur?.cancel();
    _minuteur = null;
  }

  void _demarrer() {
    _arreter();
    _minuteur = Timer.periodic(ref.read(intervalleNotificationsProvider), (_) => unawaited(actualiser(rapide: true)));
  }

  /// App en arrière-plan sur téléphone : le push prend le relais.
  void suspendre() => _arreter();

  void reprendre() {
    if (ref.read(sessionProvider).utilisateur == null) return;
    _demarrer();
    unawaited(actualiser());
  }

  Future<void> actualiser({bool rapide = false}) async {
    if (!ref.mounted || ref.read(sessionProvider).utilisateur == null) return;
    final version = _version;
    final premiere = !state.chargee;
    final taille = rapide && !premiere ? _tailleRelecture : _taillePage;
    try {
      final b = await ref.read(apiProvider).listerMesNotifications(taillePage: taille);
      if (!ref.mounted || version != _version) return;
      final connues = {for (final n in state.elements) n.id};
      final nouvelles = b.page.elements.where((n) => !connues.contains(n.id)).toList();
      // Rien de commun avec ce qui est affiché : il peut manquer des éléments entre les deux.
      if (taille == _tailleRelecture && nouvelles.length == _tailleRelecture && connues.isNotEmpty) {
        return await actualiser();
      }
      final plusRecente = state.elements.firstOrNull?.creeLe;
      final arrivees = premiere
          ? const <NotificationApp>[]
          : nouvelles.where((n) => !n.lue && (plusRecente == null || !n.creeLe.isBefore(plusRecente))).toList();
      state = EtatNotifications(
        elements: _fusionner(b.page.elements),
        nonLues: b.nonLues,
        total: b.page.total,
        chargee: true,
        suiteEnCours: state.suiteEnCours,
        arrivees: arrivees.isEmpty ? state.arrivees : arrivees,
      );
    } catch (e) {
      if (ref.mounted && version == _version && premiere) state = EtatNotifications(erreur: e);
    }
  }

  Future<void> chargerSuite() async {
    if (!state.chargee || state.suiteEnCours || !state.aUneSuite) return;
    final version = _version;
    state = state.avec(suiteEnCours: true);
    try {
      final page = state.elements.length ~/ _taillePage + 1;
      final b = await ref.read(apiProvider).listerMesNotifications(page: page, taillePage: _taillePage);
      if (!ref.mounted || version != _version) return;
      state = state.avec(elements: _fusionner(b.page.elements), nonLues: b.nonLues, total: b.page.total);
    } catch (_) {
      // Le défilement suivant réessaie.
    } finally {
      if (ref.mounted) state = state.avec(suiteEnCours: false);
    }
  }

  List<NotificationApp> _fusionner(List<NotificationApp> recues) =>
      {for (final n in state.elements) n.id: n, for (final n in recues) n.id: n}.values.toList()
        ..sort((a, b) => b.creeLe.compareTo(a.creeLe));

  Future<void> marquerLue(String id) => _marquer({id});
  Future<void> toutMarquerLu() => _marquer(null);

  /// Affiché tout de suite, puis envoyé ; en cas d'échec, la relecture suivante rétablit l'état du serveur.
  Future<void> _marquer(Set<String>? ids) async {
    _version++;
    final touchees = state.elements.where((n) => !n.lue && (ids == null || ids.contains(n.id))).length;
    state = state.avec(
      elements: [for (final n in state.elements) ids == null || ids.contains(n.id) ? n.marqueeLue() : n],
      nonLues: ids == null ? 0 : (state.nonLues - touchees).clamp(0, state.nonLues),
    );
    try {
      await ref.read(apiProvider).marquerNotificationsLues(ids: ids?.toList());
    } catch (_) {}
    // Une relecture partie pendant l'envoi porterait l'ancien état.
    _version++;
    await actualiser();
  }
}

final notificationsProvider = NotifierProvider<ControleurNotifications, EtatNotifications>(ControleurNotifications.new);

/// Écran de l'app qui correspond à une notification, ou `null` s'il n'y a rien de plus à ouvrir.
/// [lien] est la route neutre du serveur (`/commandes/{id}`) ; l'écran dépend du rôle visé par [type].
String? destinationNotification(String type, String? lien, List<Role> roles) {
  final segments = Uri.tryParse(lien ?? '')?.pathSegments ?? const <String>[];
  final id = segments.length > 1 ? segments[1] : null;
  final chemin = switch (type) {
    'commande_nouvelle' ||
    'commande_annulee_client' ||
    'commande_remboursee' ||
    'course_refusee' ||
    'code_bloque' ||
    'bon_a_charge' ||
    'course_non_remise' ||
    'reclamation_ouverte' => '/restaurateur/commandes',
    'commande_statut' ||
    'paiement_reussi' ||
    'paiement_echoue' ||
    'paiement_rembourse' ||
    'livraison_probleme' ||
    'commande_retard' ||
    'bon_offert' ||
    'livraison_non_remise' ||
    'reclamation_tranchee' => id == null ? '/client/commandes' : '/client/commandes/$id/suivi',
    'reservation_nouvelle' || 'reservation_annulee_client' => '/restaurateur/reservations',
    'reservation_statut' || 'reservation_rappel' => '/client/reservations',
    'course_proposee' || 'plat_remis' || 'livreur_decide' => '/livreur/courses',
    'gain_verse' => '/livreur/historique',
    'gain_bloque' || 'prime_bloquee' => '/livreur/profil',
    'collaboration_demandee' => '/restaurateur/livreurs',
    'collaboration_decidee' => '/livreur/restaurants',
    'restaurant_decide' => '/restaurateur/mon-restaurant',
    'restaurant_a_valider' => '/admin/restaurants',
    'livreur_a_valider' => '/admin/comptes',
    'reclamation_a_trancher' => '/admin/reclamations',
    'raison_a_examiner' => '/admin/avertissements',
    'avertissement' || 'raison_tranchee' || 'prime_gagnee' || 'prime_versee' => '/livreur/ponctualite',
    'avis_publie' || 'commentaire_nouveau' => '/restaurateur/avis',
    'avis_reponse' || 'commentaire_reponse' || 'contenu_retire' => id == null ? null : '/client/restaurants/$id/avis',
    'livreur_note' => '/livreur/notes',
    'contenu_signale' => '/admin/avis',
    _ => null,
  };
  if (chemin == null) return null;
  return roles.any((r) => chemin.startsWith('/${r.valeur}/')) ? chemin : null;
}
