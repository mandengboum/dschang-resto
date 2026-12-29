import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../api/api_dschang.dart';
import '../api/api_http.dart';
import '../api/api_simulee.dart';
import '../api/modeles.dart';
import '../api/modeles_sprint2.dart';
import '../api/reveil_serveur.dart';
import 'preferences.dart';
import 'push.dart';
import 'stockage_session.dart';

/// Adresse de la passerelle, fournie au build : `--dart-define=API_URL=https://.../api/v1`.
/// Vide : l'app tourne sur les données simulées.
const urlApi = String.fromEnvironment('API_URL');

final stockageSessionProvider = Provider<StockageSession>((ref) => StockageSessionSecurise());

/// Langue de l'interface (fr par défaut, en).
/// Le choix est gardé sur l'appareil.
class ControleurLangue extends Notifier<Locale> {
  var _choisie = false;

  @override
  Locale build() {
    unawaited(_restaurer());
    return const Locale('fr');
  }

  Future<void> _restaurer() async {
    final code = await ref.read(preferencesProvider).lire(ClesPreferences.langue);
    if (!_choisie && ref.mounted && (code == 'fr' || code == 'en')) state = Locale(code!);
  }

  void choisir(String code) {
    _choisie = true;
    state = Locale(code);
    unawaited(ref.read(preferencesProvider).ecrire(ClesPreferences.langue, code));
  }

  void basculer() => choisir(state.languageCode == 'fr' ? 'en' : 'fr');
}

final langueProvider = NotifierProvider<ControleurLangue, Locale>(ControleurLangue.new);

/// Écrans de bienvenue de la première ouverture : `null` tant que l'appareil n'a pas répondu,
/// puis vrai s'ils ont déjà été vus (ou passés) sur cet appareil.
class ControleurBienvenue extends Notifier<bool?> {
  @override
  bool? build() {
    unawaited(_restaurer());
    return null;
  }

  Future<void> _restaurer() async {
    final v = await ref.read(preferencesProvider).lire(ClesPreferences.bienvenueVue);
    if (ref.mounted && state == null) state = v != null;
  }

  void terminer() {
    state = true;
    unawaited(ref.read(preferencesProvider).ecrire(ClesPreferences.bienvenueVue, 'oui'));
  }
}

final bienvenueVueProvider = NotifierProvider<ControleurBienvenue, bool?>(ControleurBienvenue.new);

/// Réveil du serveur, lancé dès l'ouverture de l'app ; `null` en mode démo.
final reveilProvider = Provider<ReveilServeur?>((ref) {
  if (urlApi.isEmpty) return null;
  final reveil = ReveilServeur(urlApi);
  // Un échec ici est sans suite : la première requête réessaiera et affichera l'erreur.
  unawaited(reveil.attendre().catchError((_) {}));
  return reveil;
});

final apiProvider = Provider<ApiDschang>((ref) {
  if (urlApi.isEmpty) return ApiSimulee();
  return ApiHttp(
    urlBase: urlApi,
    jetons: _JetonsSession(ref),
    langue: () => ref.read(langueProvider).languageCode,
    reveil: ref.watch(reveilProvider),
  );
});

bool get modeDemo => urlApi.isEmpty;

/// Seul code accepté par [ApiSimulee].
const codeSansServeur = '123456';

/// Notifications push : actives seulement avec une vraie passerelle et la configuration Firebase.
final enregistreurAppareilProvider = Provider<EnregistreurAppareil>((ref) {
  const config = ConfigFirebase();
  return EnregistreurAppareil(!modeDemo && config.complete ? SourcePushFirebase(config) : null);
});

/// Session courante ; `null` = déconnecté. [chargee] passe à vrai après la lecture du stockage.
class EtatSession {
  const EtatSession({this.session, this.chargee = false});
  final Session? session;
  final bool chargee;

  Utilisateur? get utilisateur => session?.utilisateur;
  bool get connecte => session != null;
}

class ControleurSession extends Notifier<EtatSession> {
  @override
  EtatSession build() {
    unawaited(_restaurer());
    return const EtatSession();
  }

  StockageSession get _stockage => ref.read(stockageSessionProvider);
  ApiDschang get _api => ref.read(apiProvider);

  /// Session déjà ouverte côté serveur mais pas encore montrée à l'app (inscription en plusieurs appels) :
  /// les requêtes l'utilisent, le routeur ne bouge qu'à la fin.
  Session? _enPreparation;

  /// Jeton d'accès à joindre aux requêtes.
  String? get jetonAcces => _enPreparation?.jetonAcces ?? state.session?.jetonAcces;

  Future<void> _restaurer() async {
    // Laisse build() renvoyer son état initial avant de le remplacer.
    await Future<void>.value();
    final s = modeDemo ? await _sessionDemoGardee() : await _stockage.lire();
    if (!ref.mounted) return;
    state = EtatSession(session: s, chargee: true);
    if (s != null) unawaited(ref.read(enregistreurAppareilProvider).enregistrer(_api));
  }

  /// Mode démo : le rôle choisi est gardé, l'app rouvre le même espace au lancement suivant.
  Future<Session?> _sessionDemoGardee() async {
    final api = _api;
    final r = await ref.read(preferencesProvider).lire(ClesPreferences.roleDemo);
    final role = Role.values.where((x) => x.valeur == r).firstOrNull;
    return role == null || api is! ApiSimulee ? null : api.sessionDemo(role);
  }

  Future<void> _ouvrir(Session s) async {
    state = EtatSession(session: s, chargee: true);
    ref.read(langueProvider.notifier).choisir(s.utilisateur.langue.valeur);
    if (modeDemo) {
      await ref.read(preferencesProvider).ecrire(ClesPreferences.roleDemo, s.utilisateur.rolePrincipal.valeur);
    } else {
      await _stockage.ecrire(s);
    }
    unawaited(ref.read(enregistreurAppareilProvider).enregistrer(_api));
  }

  Future<void> connecter(String email, String motDePasse) async => _ouvrir(await _api.connecter(email, motDePasse));

  /// Connexion par SMS ; au premier passage le serveur exige [nom] (erreur NOM_REQUIS) puis
  /// l'accord aux conditions (CONDITIONS_REQUISES), et crée un compte client.
  Future<void> connecterSms(String telephone, String code, {String? nom, String? conditionsVersion}) async =>
      _ouvrir(await _api.verifierCodeSms(telephone, code, nom: nom, conditionsVersion: conditionsVersion));

  /// Code de connexion envoyé par e-mail (moyen principal de connexion).
  Future<void> demanderCodeEmail(String email) => _api.demanderCodeEmail(email);

  /// Connexion avec le code reçu par e-mail ; au premier passage le serveur exige [nom] (NOM_REQUIS)
  /// puis l'accord aux conditions (CONDITIONS_REQUISES).
  Future<void> connecterCodeEmail(String email, String code, {String? nom, String? conditionsVersion}) async =>
      _ouvrir(await _api.verifierCodeEmail(email, code, nom: nom, conditionsVersion: conditionsVersion));

  /// « Continuer avec Google » depuis l'écran de connexion (compte client créé au premier passage).
  Future<void> connecterGoogle(String idToken, {String? conditionsVersion}) async =>
      _ouvrir(await _api.connecterGoogle(idToken, conditionsVersion: conditionsVersion));

  /// Crée un compte client, restaurateur ou livreur (jamais admin), par code e-mail ([email] et
  /// [code]) ou par Google ([jetonGoogle]), puis lance [completer] avec la session déjà ouverte côté
  /// serveur (photos à envoyer, profil livreur, quartier du client…). La session est ensuite
  /// renouvelée pour porter les nouveaux rôles et le profil à jour. À n'appeler qu'une fois les
  /// conditions acceptées à l'écran : l'accord part avec la création.
  Future<void> creerCompte({
    required Role role,
    String? email,
    String? code,
    String? jetonGoogle,
    String? nom,
    String? telephone,
    Future<void> Function(ApiDschang api)? completer,
  }) async {
    if (role == Role.admin) throw ArgumentError('Un compte admin ne se crée pas depuis l\'app');
    final base = role == Role.restaurateur ? Role.restaurateur : Role.client;
    final s = jetonGoogle != null
        ? await _api.connecterGoogle(jetonGoogle, role: base, conditionsVersion: versionConditions)
        : await _api.verifierCodeEmail(
            email!,
            code!,
            nom: nom,
            telephone: telephone,
            role: base,
            conditionsVersion: versionConditions,
          );
    if (completer == null) return _ouvrir(s);
    _enPreparation = s;
    try {
      await completer(_api);
      await _ouvrir(await _api.rafraichirSession(s.jetonRafraichissement));
    } catch (_) {
      // Le compte existe : on l'ouvre quand même, le reste se complète depuis le profil.
      await _ouvrir(s);
      rethrow;
    } finally {
      _enPreparation = null;
    }
  }

  /// Le compte devient aussi restaurateur ; la session renvoyée porte déjà le rôle.
  Future<void> devenirRestaurateur() async => _ouvrir(await _api.ajouterMonRole(Role.restaurateur));

  /// Le compte devient aussi livreur (profil en attente de validation), puis la session est renouvelée.
  Future<void> devenirLivreur(InscriptionLivreur saisie) async {
    await _api.inscrireLivreur(saisie);
    await rafraichir();
  }

  /// Après un changement de nom ou de langue : relit l'utilisateur dans la session.
  Future<void> majUtilisateur(Utilisateur u) async {
    final s = state.session;
    if (s == null) return;
    final n = Session(
      jetonAcces: s.jetonAcces,
      jetonRafraichissement: s.jetonRafraichissement,
      expireDans: s.expireDans,
      utilisateur: u,
    );
    state = EtatSession(session: n, chargee: true);
    if (!modeDemo) await _stockage.ecrire(n);
  }

  /// Accepte les conditions en vigueur pour un compte déjà ouvert.
  Future<void> accepterConditions() async => majUtilisateur(await _api.accepterConditions(versionConditions));

  /// Change le mot de passe ; la nouvelle session remplace l'ancienne sans quitter la page.
  Future<void> changerMotDePasse({required String actuel, required String nouveau}) async {
    final s = await _api.changerMotDePasse(actuel: actuel, nouveau: nouveau);
    state = EtatSession(session: s, chargee: true);
    if (!modeDemo) await _stockage.ecrire(s);
  }

  /// Supprime le compte et ses données, puis ferme la session de l'appareil.
  Future<void> supprimerCompte() async {
    await _api.supprimerMonCompte();
    await _fermer();
  }

  /// Mode démo : session simulée pour le rôle choisi.
  Future<void> connecterDemo(Role role) async {
    final api = _api;
    if (api is! ApiSimulee) throw StateError('Mode démo indisponible avec une vraie passerelle');
    await _ouvrir(api.sessionDemo(role));
  }

  /// Renouvelle la session ; renvoie le nouveau jeton d'accès ou `null` si elle est perdue.
  Future<String?> rafraichir() async {
    final s = state.session;
    if (s == null) return null;
    try {
      final n = await _api.rafraichirSession(s.jetonRafraichissement);
      state = EtatSession(session: n, chargee: true);
      if (!modeDemo) await _stockage.ecrire(n);
      return n.jetonAcces;
    } catch (_) {
      await _fermer();
      return null;
    }
  }

  Future<void> deconnecter() async {
    final s = state.session;
    if (s != null) {
      await ref.read(enregistreurAppareilProvider).oublier(_api);
      try {
        await _api.deconnecter(s.jetonRafraichissement);
      } catch (_) {
        // La session locale est fermée même hors ligne.
      }
    }
    await _fermer();
  }

  Future<void> _fermer() async {
    state = const EtatSession(chargee: true);
    if (modeDemo) {
      await ref.read(preferencesProvider).ecrire(ClesPreferences.roleDemo, null);
    } else {
      await _stockage.ecrire(null);
    }
  }
}

final sessionProvider = NotifierProvider<ControleurSession, EtatSession>(ControleurSession.new);

class _JetonsSession implements FournisseurJetons {
  _JetonsSession(this.ref);
  final Ref ref;
  Future<String?>? _enCours;

  @override
  String? get jetonAcces => ref.read(sessionProvider.notifier).jetonAcces;

  /// Plusieurs requêtes en 401 en même temps partagent un seul renouvellement.
  @override
  Future<String?> rafraichir() =>
      _enCours ??= ref.read(sessionProvider.notifier).rafraichir().whenComplete(() => _enCours = null);
}
