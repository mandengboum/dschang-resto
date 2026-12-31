import 'dart:async';
import 'dart:convert';
import 'dart:math' show max, min;
import 'dart:typed_data';

import 'package:intl/intl.dart' show DateFormat;
import 'package:latlong2/latlong.dart' show Distance, LatLng;
import 'package:uuid/uuid.dart';

import 'api_dschang.dart';
import 'erreur_api.dart';
import 'modeles.dart';
import 'photos_demo.dart';
import 'modeles_retard.dart';
import 'modeles_sprint2.dart';
import 'rapport_demo.dart';
import 'trajet.dart';

const _uuid = Uuid();

/// Données de démonstration, utilisées tant que les services ne sont pas en ligne
/// (lancement sans `--dart-define=API_URL=...`). Même contrat que [ApiHttp].
class ApiSimulee implements ApiDschang {
  ApiSimulee({
    this.latence = const Duration(milliseconds: 350),
    this.pasSuivi = const Duration(seconds: 6),
    this.delaiProbleme = const Duration(minutes: 10),
    this.achatsAvantEspeces = 2,
  }) {
    _amorcer();
  }

  final Duration latence;

  /// Attente du client après un problème signalé par le livreur (10 minutes, comme le serveur).
  final Duration delaiProbleme;

  /// Achats payés en ligne avant chaque paiement en espèces, comme le serveur ; 0 : toujours permis.
  final int achatsAvantEspeces;

  /// Intervalle entre deux changements de statut simulés dans le suivi de commande.
  final Duration pasSuivi;

  Utilisateur? _utilisateur;
  final _restaurants = <String, Restaurant>{};
  final _commandes = <String, Commande>{};
  final _reservations = <String, Reservation>{};
  final _paiements = <String, Paiement>{};
  final _idempotence = <String, Object>{};

  /// Courses non remises dont le livreur a pourtant reçu les espèces.
  final _encaissees = <String>{};
  final _fluxCommandes = StreamController<Commande>.broadcast();

  Future<T> _attendre<T>(T Function() f) async {
    await Future<void>.delayed(latence);
    return f();
  }

  // ------------------------------------------------------------ données

  static const quartiers = [
    Categorie(code: 'foreke', libelleFr: 'Foréké', libelleEn: 'Foréké'),
    Categorie(code: 'centre', libelleFr: 'Centre', libelleEn: 'Town centre'),
    Categorie(code: 'ngui', libelleFr: 'Ngui', libelleEn: 'Ngui'),
    Categorie(code: 'paid-ground', libelleFr: 'Paid Ground', libelleEn: 'Paid Ground'),
    Categorie(code: 'tsinkop', libelleFr: 'Tsinkop', libelleEn: 'Tsinkop'),
    Categorie(code: 'universite', libelleFr: 'Université', libelleEn: 'University'),
  ];

  /// Repères approximatifs des quartiers, pour les adresses de démo sans position choisie.
  static const positionQuartierDemo = {
    'foreke': Position(5.4478, 10.0452),
    'centre': Position(5.4449, 10.0552),
    'ngui': Position(5.4365, 10.0594),
    'paid-ground': Position(5.4490, 10.0660),
    'tsinkop': Position(5.4523, 10.0590),
    'universite': Position(5.4381, 10.0690),
  };

  static const cuisines = [
    Categorie(code: 'local', libelleFr: 'Local', libelleEn: 'Local'),
    Categorie(code: 'grillades', libelleFr: 'Grillades', libelleEn: 'Grills'),
    Categorie(code: 'poisson', libelleFr: 'Poisson', libelleEn: 'Fish'),
    Categorie(code: 'poulet', libelleFr: 'Poulet', libelleEn: 'Chicken'),
    Categorie(code: 'sauces', libelleFr: 'Sauces', libelleEn: 'Stews'),
  ];

  void _amorcer() {
    Plat p(
      String rid,
      String id,
      String nom,
      int prix,
      String cat,
      String desc, {
      bool dispo = true,
      PhotoDemo? photo,
    }) => Plat(
      id: id,
      restaurantId: rid,
      nom: nom,
      prix: prix,
      disponible: dispo,
      categorie: cat,
      description: desc,
      photoUrl: photo?.chemin,
    );

    const h = [
      Horaire(jour: 1, ouverture: '10:00', fermeture: '22:30'),
      Horaire(jour: 2, ouverture: '10:00', fermeture: '22:30'),
      Horaire(jour: 3, ouverture: '10:00', fermeture: '22:30'),
      Horaire(jour: 4, ouverture: '10:00', fermeture: '22:30'),
      Horaire(jour: 5, ouverture: '10:00', fermeture: '23:30'),
      Horaire(jour: 6, ouverture: '11:00', fermeture: '23:30'),
    ];

    void ajouter(Restaurant r) => _restaurants[r.id] = r;

    const mama = 'a1b2c3d4-0000-4000-8000-000000000001';
    ajouter(
      Restaurant(
        id: mama,
        nom: 'Chez Mama Ngo',
        photoUrl: PhotosDemo.mamaNgo.chemin,
        photos: [PhotosDemo.mamaNgo.chemin],
        position: const Position(5.4462, 10.0478),
        quartier: 'foreke',
        cuisines: const ['local', 'sauces'],
        services: const Services(
          livraison: true,
          emporter: true,
          reservation: true,
          fraisLivraison: 500,
          zoneLivraison: ['foreke', 'centre', 'universite'],
          placesParCreneau: 28,
          dureeCreneauMinutes: 60,
          typesTable: [
            TypeTable(id: 'f1000000-0000-4000-8000-000000000001', nom: 'Standard', prix: 500, places: 20),
            TypeTable(id: 'f1000000-0000-4000-8000-000000000002', nom: 'VIP', prix: 2000, places: 8),
          ],
          tranchesReservation: _tranchesDemo,
          delaiPreparationMinutes: 25,
        ),
        ouvertMaintenant: true,
        prixMoyen: 2500,
        noteMoyenne: 4.7,
        nombreAvis: 128,
        description: 'Cuisine de l\'Ouest faite maison.',
        adresse: 'Foréké, près de la pharmacie',
        telephone: '+237677000001',
        horaires: h,
        statut: StatutRestaurant.valide,
        carte: [
          p(
            mama,
            'b0000000-0000-4000-8000-000000000101',
            'Ndolé crevettes',
            2500,
            'plat',
            'Ndolé, crevettes, plantain mûr',
            photo: PhotosDemo.ndoleCrevettes,
          ),
          p(
            mama,
            'b0000000-0000-4000-8000-000000000102',
            'Achu sauce jaune',
            2000,
            'plat',
            'Taro pilé, sauce jaune, peau de bœuf',
            photo: PhotosDemo.achu,
          ),
          p(
            mama,
            'b0000000-0000-4000-8000-000000000103',
            'Eru et water fufu',
            2200,
            'plat',
            'Eru, waterleaf, viande fumée',
            photo: PhotosDemo.eru,
          ),
          p(
            mama,
            'b0000000-0000-4000-8000-000000000104',
            'Koki maïs',
            1000,
            'entree',
            'Koki de niébé, feuille de bananier',
            dispo: false,
            photo: PhotosDemo.koki,
          ),
          p(mama, 'b0000000-0000-4000-8000-000000000105', 'Jus de foléré', 500, 'boisson', 'Bissap maison, bien frais'),
          p(mama, 'b0000000-0000-4000-8000-000000000106', 'Top Pamplemousse', 600, 'boisson', '65 cl'),
        ],
      ),
    );

    const menoua = 'a1b2c3d4-0000-4000-8000-000000000002';
    ajouter(
      Restaurant(
        id: menoua,
        nom: 'Le Menoua Grill',
        photoUrl: PhotosDemo.menouaGrill.chemin,
        photos: [PhotosDemo.menouaGrill.chemin],
        position: const Position(5.4441, 10.0541),
        quartier: 'centre',
        cuisines: const ['grillades', 'poisson'],
        services: const Services(
          livraison: true,
          emporter: true,
          reservation: true,
          fraisLivraison: 700,
          zoneLivraison: ['centre', 'foreke', 'ngui'],
          placesParCreneau: 34,
          dureeCreneauMinutes: 60,
          typesTable: [
            TypeTable(id: 'f2000000-0000-4000-8000-000000000001', nom: 'Standard', prix: 1000, places: 20),
            TypeTable(id: 'f2000000-0000-4000-8000-000000000002', nom: 'Terrasse', prix: 1500, places: 10),
            TypeTable(id: 'f2000000-0000-4000-8000-000000000003', nom: 'VIP', prix: 3000, places: 4),
          ],
          tranchesReservation: _tranchesDemo,
        ),
        ouvertMaintenant: true,
        prixMoyen: 4000,
        noteMoyenne: 4.5,
        description: 'Grillades au feu de bois et poisson braisé.',
        adresse: 'Centre-ville, face au marché A',
        telephone: '+237677000002',
        horaires: h,
        statut: StatutRestaurant.valide,
        carte: [
          p(
            menoua,
            'b0000000-0000-4000-8000-000000000201',
            'Poisson braisé',
            4500,
            'grillades',
            'Bar braisé, bâton de manioc',
            photo: PhotosDemo.poissonBraise,
          ),
          p(
            menoua,
            'b0000000-0000-4000-8000-000000000202',
            'Soya de bœuf',
            1500,
            'grillades',
            'Brochettes épicées, oignons',
            photo: PhotosDemo.soya,
          ),
          p(
            menoua,
            'b0000000-0000-4000-8000-000000000203',
            'Poulet DG',
            5000,
            'plat',
            'Poulet, plantain, légumes sautés',
            photo: PhotosDemo.pouletDg,
          ),
          p(
            menoua,
            'b0000000-0000-4000-8000-000000000204',
            'Ndolé viande',
            3000,
            'plat',
            'Ndolé, bœuf, miondo',
            photo: PhotosDemo.ndole,
          ),
          p(menoua, 'b0000000-0000-4000-8000-000000000205', 'Eau minérale', 400, 'boisson', '1,5 L'),
        ],
      ),
    );

    const saveurs = 'a1b2c3d4-0000-4000-8000-000000000003';
    ajouter(
      Restaurant(
        id: saveurs,
        nom: 'Saveurs de la Menoua',
        photoUrl: PhotosDemo.saveursMenoua.chemin,
        photos: [PhotosDemo.saveursMenoua.chemin],
        position: const Position(5.4392, 10.0668),
        quartier: 'universite',
        cuisines: const ['local', 'poulet'],
        services: const Services(
          livraison: true,
          emporter: true,
          fraisLivraison: 300,
          zoneLivraison: ['universite', 'ngui'],
        ),
        ouvertMaintenant: true,
        prixMoyen: 1500,
        noteMoyenne: 4.2,
        description: 'Plats copieux à petits prix, près du campus.',
        adresse: 'Université, entrée principale',
        telephone: '+237677000003',
        horaires: h,
        statut: StatutRestaurant.valide,
        carte: [
          p(
            saveurs,
            'b0000000-0000-4000-8000-000000000301',
            'Ndolé simple',
            1500,
            'plat',
            'Ndolé, plantain ou riz',
            photo: PhotosDemo.ndole,
          ),
          p(
            saveurs,
            'b0000000-0000-4000-8000-000000000302',
            'Poulet pané',
            2000,
            'plat',
            'Poulet croustillant, frites de plantain',
            photo: PhotosDemo.pouletPane,
          ),
          p(
            saveurs,
            'b0000000-0000-4000-8000-000000000303',
            'Omelette spaghetti',
            800,
            'plat',
            'Le classique du campus',
            photo: PhotosDemo.omelette,
          ),
        ],
      ),
    );

    const grill = 'a1b2c3d4-0000-4000-8000-000000000004';
    ajouter(
      Restaurant(
        id: grill,
        nom: 'Tsinkop Braise',
        photoUrl: PhotosDemo.tsinkopBraise.chemin,
        photos: [PhotosDemo.tsinkopBraise.chemin],
        position: const Position(5.4515, 10.0602),
        quartier: 'tsinkop',
        cuisines: const ['grillades', 'poulet'],
        services: const Services(emporter: true, reservation: true, placesParCreneau: 12, dureeCreneauMinutes: 90),
        ouvertMaintenant: false,
        prixMoyen: 3000,
        noteMoyenne: 4.0,
        adresse: 'Carrefour Tsinkop',
        horaires: h,
        statut: StatutRestaurant.valide,
        carte: [
          p(
            grill,
            'b0000000-0000-4000-8000-000000000401',
            'Poulet braisé',
            3500,
            'grillades',
            'Demi-poulet, miondo',
            photo: PhotosDemo.pouletBraise,
          ),
          p(
            grill,
            'b0000000-0000-4000-8000-000000000402',
            'Ndolé du dimanche',
            2500,
            'plat',
            'Ndolé, viande, crevettes',
            photo: PhotosDemo.ndoleCrevettes,
          ),
        ],
      ),
    );

    ajouter(
      Restaurant(
        id: 'a1b2c3d4-0000-4000-8000-000000000005',
        nom: 'Le Bon Coin de Ngui',
        photoUrl: PhotosDemo.bonCoinNgui.chemin,
        photos: [PhotosDemo.bonCoinNgui.chemin],
        position: Position(5.4372, 10.0581),
        quartier: 'ngui',
        cuisines: ['local'],
        services: Services(livraison: true, fraisLivraison: 500, zoneLivraison: ['ngui']),
        ouvertMaintenant: true,
        statut: StatutRestaurant.enAttente,
        adresse: 'Ngui, derrière l\'église',
        telephone: '+237677000005',
      ),
    );
    ajouter(
      Restaurant(
        id: 'a1b2c3d4-0000-4000-8000-000000000006',
        nom: 'Snack Paid Ground',
        photoUrl: PhotosDemo.snackPaidGround.chemin,
        photos: [PhotosDemo.snackPaidGround.chemin],
        position: Position(5.4483, 10.0652),
        quartier: 'paid-ground',
        cuisines: ['poulet', 'grillades'],
        services: Services(emporter: true, livraison: true, fraisLivraison: 400, zoneLivraison: ['paid-ground']),
        ouvertMaintenant: true,
        statut: StatutRestaurant.enAttente,
        adresse: 'Paid Ground, face à la station',
        telephone: '+237677000006',
      ),
    );
    _amorcerPro();
    _amorcerNotifications();
  }

  // ------------------------------------------------------------ comptes

  Session _ouvrir(Utilisateur u) {
    _utilisateur = u;
    return Session(
      jetonAcces: 'demo-${u.rolePrincipal.valeur}',
      jetonRafraichissement: 'demo-r',
      expireDans: 900,
      utilisateur: u,
    );
  }

  /// Ouvre directement une session de démonstration pour [role].
  Session sessionDemo(Role role) {
    final noms = {
      Role.client: 'Ange',
      Role.restaurateur: 'Chez Mama Ngo',
      Role.livreur: 'Paul T.',
      Role.admin: 'Admin Dschang',
    };
    return _ouvrir(
      Utilisateur(
        id: 'c0000000-0000-4000-8000-00000000000${role.index + 1}',
        nom: noms[role]!,
        roles: Role.avecClient([role]),
        langue: Langue.fr,
        telephone: '+237690123441',
        email: '${role.valeur}@dschangsaveurs.cm',
        conditionsVersion: versionConditions,
      ),
    );
  }

  /// Comme le serveur : aucun compte ne se crée sans accord à la version en vigueur.
  static String _accord(String? version) =>
      version == versionConditions ? version! : throw const ErreurApi('CONDITIONS_REQUISES', statutHttp: 400);

  Role _roleDepuisEmail(String email) {
    final debut = email.split('@').first.toLowerCase();
    return Role.values.firstWhere((r) => r.valeur == debut, orElse: () => Role.client);
  }

  @override
  Future<void> demanderCodeSms(String telephone) => _attendre(() {});

  @override
  Future<Session> verifierCodeSms(
    String telephone,
    String code, {
    String? nom,
    Role? role,
    String? conditionsVersion,
  }) => _attendre(() {
    if (code != '123456') throw const ErreurApi('CODE_INVALIDE', statutHttp: 401);
    final s = sessionDemo(role ?? Role.client);
    return s;
  });

  @override
  Future<Session> inscrire({
    required String email,
    required String motDePasse,
    required String nom,
    String? telephone,
    Role? role,
    String? conditionsVersion,
  }) => _attendre(
    () => _ouvrir(
      Utilisateur(
        id: _uuid.v4(),
        nom: nom,
        // Comme le serveur : un restaurateur garde aussi l'espace client.
        roles: role == Role.restaurateur ? const [Role.client, Role.restaurateur] : const [Role.client],
        langue: Langue.fr,
        email: email,
        telephone: telephone,
        conditionsVersion: _accord(conditionsVersion),
      ),
    ),
  );

  @override
  Future<Session> connecter(String email, String motDePasse) => _attendre(() {
    if (motDePasse.length < 4) throw const ErreurApi('IDENTIFIANTS_INVALIDES', statutHttp: 401);
    return sessionDemo(_roleDepuisEmail(email));
  });

  /// Démo : le code reçu par e-mail est toujours 123456 (comme le SMS).
  @override
  Future<void> demanderCodeEmail(String email) => _attendre(() {
    if (email.toLowerCase() == 'admin@gmail.com') return; // l'admin se connecte par mot de passe
  });

  final _comptesEmail = <String, Utilisateur>{};

  @override
  Future<Session> verifierCodeEmail(
    String email,
    String code, {
    String? nom,
    String? telephone,
    Role? role,
    String? conditionsVersion,
  }) => _attendre(() {
    if (code != '123456') throw const ErreurApi('CODE_INVALIDE', statutHttp: 401);
    final cle = email.trim().toLowerCase();
    if (cle == 'admin@gmail.com') throw const ErreurApi('MOT_DE_PASSE_REQUIS', statutHttp: 403);
    final existant = _comptesEmail[cle];
    if (existant != null) return _ouvrir(existant);
    // Adresses de démo « client@dschangsaveurs.cm », « livreur@dschangsaveurs.cm »… : comptes de démo existants.
    if (cle.endsWith('@dschangsaveurs.cm')) return sessionDemo(_roleDepuisEmail(cle));
    if (nom == null || nom.trim().isEmpty) throw const ErreurApi('NOM_REQUIS', statutHttp: 400);
    final u = Utilisateur(
      id: _uuid.v4(),
      nom: nom,
      roles: role == Role.restaurateur ? const [Role.client, Role.restaurateur] : const [Role.client],
      langue: Langue.fr,
      email: cle,
      telephone: telephone,
      conditionsVersion: _accord(conditionsVersion),
    );
    _comptesEmail[cle] = u;
    return _ouvrir(u);
  });

  /// Démo : tout jeton Google ouvre un compte client « Utilisateur Google » (créé au premier passage).
  @override
  Future<Session> connecterGoogle(String idToken, {Role? role, String? conditionsVersion}) => _attendre(() {
    const cle = 'google@dschangsaveurs.cm';
    final u =
        _comptesEmail[cle] ??
        Utilisateur(
          id: _uuid.v4(),
          nom: 'Utilisateur Google',
          roles: role == Role.restaurateur ? const [Role.client, Role.restaurateur] : const [Role.client],
          langue: Langue.fr,
          email: cle,
          conditionsVersion: _accord(conditionsVersion),
        );
    _comptesEmail[cle] = u;
    return _ouvrir(u);
  });

  @override
  Future<Session> rafraichirSession(String jetonRafraichissement) => _attendre(() {
    final u = _utilisateur;
    if (u == null) throw const ErreurApi('JETON_INVALIDE', statutHttp: 401);
    return _ouvrir(u);
  });

  @override
  Future<void> deconnecter(String jetonRafraichissement) => _attendre(() => _utilisateur = null);

  Utilisateur get _moi => _utilisateur ?? (throw const ErreurApi('NON_AUTHENTIFIE', statutHttp: 401));

  @override
  Future<Utilisateur> lireProfil() => _attendre(() => _moi);

  @override
  Future<Utilisateur> modifierProfil({
    String? nom,
    Langue? langue,
    String? telephone,
    String? photoUrl,
    String? quartier,
    String? adresse,
  }) => _attendre(() {
    final u = _moi.avec(
      nom: nom,
      langue: langue,
      telephone: telephone,
      photoUrl: photoUrl,
      quartier: quartier,
      adresse: adresse,
    );
    if (u.email != null && _comptesEmail.containsKey(u.email)) _comptesEmail[u.email!] = u;
    return _utilisateur = u;
  });

  @override
  Future<Utilisateur> accepterConditions(String conditionsVersion) =>
      _attendre(() => _utilisateur = _moi.avec(conditionsVersion: _accord(conditionsVersion)));

  /// Démo : même règle qu'à la connexion, tout mot de passe d'au moins 4 caractères est accepté.
  @override
  Future<Session> changerMotDePasse({required String actuel, required String nouveau}) => _attendre(() {
    if (actuel.length < 4) throw const ErreurApi('MOT_DE_PASSE_INCORRECT', statutHttp: 403);
    return sessionDemo(_moi.rolePrincipal);
  });

  @override
  Future<void> supprimerMonCompte() => _attendre(() {
    final u = _moi;
    refus(String raison) => ErreurApi('SUPPRESSION_IMPOSSIBLE', statutHttp: 409, details: {'raison': raison});
    if (u.roles.contains(Role.admin)) throw refus('administrateur');
    if (_commandes.values.any((c) => c.clientId == u.id && !c.statut.estFinal)) throw refus('commandes_en_cours');
    _comptesEmail.remove(u.email);
    _reservations.removeWhere((_, r) => r.clientId == u.id);
    _boites.remove(u.id);
    _utilisateur = null;
  });

  /// Démo : l'image reste dans l'app, sous forme d'adresse `data:` (rien n'est envoyé).
  @override
  Future<String> envoyerImage(Uint8List octets, {required String type, bool privee = false}) => _attendre(() {
    _moi;
    if (octets.length > 2 * 1024 * 1024) {
      throw const ErreurApi(
        'VALIDATION',
        statutHttp: 400,
        details: {
          'champs': {'contenu': 'TROP_LOURD'},
        },
      );
    }
    return 'data:$type;base64,${base64Encode(octets)}';
  });

  /// Démo : la vidéo aussi reste dans l'app.
  @override
  Future<String> envoyerVideo(Uint8List octets, {required String type, void Function(double)? onProgres}) =>
      _attendre(() {
        _moi;
        onProgres?.call(1);
        return 'data:$type;base64,${base64Encode(octets)}';
      });

  @override
  Future<Uint8List> lireImage(String url) => _attendre(() => base64Decode(url.substring(url.indexOf(',') + 1)));

  @override
  Future<Session> ajouterMonRole(Role role) => _attendre(() {
    if (role != Role.client && role != Role.restaurateur) throw const ErreurApi('VALIDATION', statutHttp: 400);
    final u = _moi;
    return _ouvrir(u.avec(roles: [...u.roles, if (!u.roles.contains(role)) role]));
  });

  // -------------------------------------------------------- restaurants

  Iterable<Restaurant> get _valides => _restaurants.values.where((r) => r.statut == StatutRestaurant.valide);

  Restaurant _resto(String id) =>
      _restaurants[id] ?? (throw const ErreurApi('RESTAURANT_INTROUVABLE', statutHttp: 404));

  PageResultat<T> _paginer<T>(List<T> tout, int page, int taillePage) => PageResultat(
    elements: tout.skip((page - 1) * taillePage).take(taillePage).toList(),
    page: page,
    taillePage: taillePage,
    total: tout.length,
  );

  @override
  Future<Categories> listerCategories() => _attendre(() {
    // Quartiers écrits à la main, connus une fois le restaurant validé (ou pour son propriétaire).
    final libres = {
      for (final r in _restaurants.values)
        if ((r.statut == StatutRestaurant.valide || r.proprietaireId == _utilisateur?.id) &&
            !quartiers.any((q) => q.code == r.quartier))
          r.quartier,
    };
    return Categories(
      quartiers: [
        ...quartiers,
        for (final q in libres) Categorie(code: q, libelleFr: q, libelleEn: q),
      ],
      cuisines: [...cuisines, ..._cuisinesAjoutees],
    );
  });

  /// Types de cuisine ajoutés pendant la démo.
  final _cuisinesAjoutees = <Categorie>[];

  @override
  Future<Categorie> ajouterCuisine(String libelle) => _attendre(() {
    _moi;
    final nom = libelle.trim();
    if (nom.length < 2 || nom.length > 40) throw const ErreurApi('VALIDATION', statutHttp: 400);
    final cle = normaliser(nom);
    final connue = [
      ...cuisines,
      ..._cuisinesAjoutees,
    ].where((c) => normaliser(c.libelleFr) == cle || normaliser(c.libelleEn) == cle).firstOrNull;
    if (connue != null) return connue;
    final titre = nom[0].toUpperCase() + nom.substring(1);
    final c = Categorie(code: cle.replaceAll(RegExp('[^a-z0-9]+'), '-'), libelleFr: titre, libelleEn: titre);
    _cuisinesAjoutees.add(c);
    return c;
  });

  @override
  Future<PageResultat<RestaurantResume>> listerRestaurants({
    String? quartier,
    String? cuisine,
    int? prixMax,
    bool? livraison,
    bool? ouvertMaintenant,
    int page = 1,
    int taillePage = 20,
  }) => _attendre(() {
    final l = _valides.where((r) {
      if (quartier != null && r.quartier != quartier) return false;
      if (cuisine != null && !r.cuisines.contains(cuisine)) return false;
      if (prixMax != null && (r.prixMoyen ?? 0) > prixMax) return false;
      if (livraison == true && !r.services.livraison) return false;
      if (ouvertMaintenant == true && !r.ouvertMaintenant) return false;
      return true;
    }).toList()..sort((a, b) => (b.noteMoyenne ?? 0).compareTo(a.noteMoyenne ?? 0));
    return _paginer<RestaurantResume>(l, page, taillePage);
  });

  @override
  Future<Restaurant> inscrireRestaurant(Json saisie) => _attendre(() {
    final u = _moi;
    final id = _uuid.v4();
    _notifier(
      _idDemo(Role.admin),
      'restaurant_a_valider',
      fr: ('Restaurant à valider', '${saisie['nom']} attend votre validation.'),
      en: ('Restaurant to review', '${saisie['nom']} is awaiting your approval.'),
      lien: '/restaurants/$id',
    );
    return _restaurants[id] = Restaurant.fromJson({
      ...saisie,
      'id': id,
      'ouvertMaintenant': false,
      'statut': StatutRestaurant.enAttente.valeur,
      'proprietaireId': u.id,
    });
  });

  /// Identifiant du restaurant de la session restaurateur de démo (Chez Mama Ngo).
  static const restaurantDemo = 'a1b2c3d4-0000-4000-8000-000000000001';

  @override
  Future<List<Restaurant>> listerMesRestaurants() => _attendre(() {
    final u = _moi;
    // La session restaurateur de démo gère « Chez Mama Ngo » ; un compte créé dans la démo, les siens.
    if (u.id == 'c0000000-0000-4000-8000-00000000000${Role.restaurateur.index + 1}') {
      return [_restaurants[restaurantDemo]!];
    }
    return _restaurants.values.where((r) => r.proprietaireId == u.id).toList();
  });

  @override
  Future<Restaurant> lireRestaurant(String restaurantId) => _attendre(() => _resto(restaurantId));

  @override
  Future<Restaurant> modifierRestaurant(String restaurantId, Json saisie) => _attendre(() {
    final r = _resto(restaurantId);
    T champ<T>(String cle, T actuel) => saisie.containsKey(cle) ? saisie[cle] as T : actuel;
    List<String> liste(String cle, List<String> actuel) => (saisie[cle] as List?)?.cast<String>() ?? actuel;
    final photos = liste('photos', r.photos);
    final responsable = saisie['responsable'] as Json?;
    final papiers = saisie['infosLegales'] as Json?;
    return _restaurants[r.id] = Restaurant(
      id: r.id,
      nom: champ('nom', r.nom),
      quartier: champ('quartier', r.quartier),
      cuisines: liste('cuisines', r.cuisines),
      services: saisie['services'] == null
          ? r.services
          : Services.fromJson({...r.services.toJson(), ...saisie['services'] as Json}),
      ouvertMaintenant: r.ouvertMaintenant,
      photoUrl: saisie['photos'] == null ? r.photoUrl : photos.firstOrNull,
      prixMoyen: r.prixMoyen,
      noteMoyenne: r.noteMoyenne,
      nombreAvis: r.nombreAvis,
      description: champ('description', r.description),
      adresse: champ('adresse', r.adresse),
      telephone: champ('telephone', r.telephone),
      position: saisie.containsKey('position') ? _positionDepuis(saisie['position']) : r.position,
      photos: photos,
      videoUrl: champ('videoUrl', r.videoUrl),
      horaires: saisie['horaires'] == null
          ? r.horaires
          : [for (final h in saisie['horaires'] as List) Horaire.fromJson(h as Json)],
      statut: r.statut,
      proprietaireId: r.proprietaireId,
      carte: r.carte,
      logoUrl: champ('logoUrl', r.logoUrl),
      whatsapp: champ('whatsapp', r.whatsapp),
      email: champ('email', r.email),
      responsable: responsable == null ? r.responsable : ResponsableRestaurant.fromJson(responsable),
      niu: papiers == null ? r.niu : papiers['niu'] as String?,
      rccm: papiers == null ? r.rccm : papiers['rccm'] as String?,
      encaissement: !saisie.containsKey('encaissement')
          ? r.encaissement
          : saisie['encaissement'] == null
          ? null
          : CompteMobileMoney.fromJson(saisie['encaissement'] as Json),
    );
  });

  static Position? _positionDepuis(Object? v) => v == null ? null : Position.fromJson(v as Json);

  /// Copie d'un restaurant avec une autre carte ou un autre statut (les modèles sont immuables).
  Restaurant _copieResto(Restaurant r, {List<Plat>? carte, StatutRestaurant? statut}) => Restaurant(
    id: r.id,
    nom: r.nom,
    quartier: r.quartier,
    cuisines: r.cuisines,
    services: r.services,
    ouvertMaintenant: r.ouvertMaintenant,
    photoUrl: r.photoUrl,
    prixMoyen: r.prixMoyen,
    noteMoyenne: r.noteMoyenne,
    nombreAvis: r.nombreAvis,
    position: r.position,
    description: r.description,
    adresse: r.adresse,
    telephone: r.telephone,
    photos: r.photos,
    videoUrl: r.videoUrl,
    horaires: r.horaires,
    statut: statut ?? r.statut,
    proprietaireId: r.proprietaireId,
    carte: carte ?? r.carte,
    logoUrl: r.logoUrl,
    whatsapp: r.whatsapp,
    email: r.email,
    responsable: r.responsable,
    niu: r.niu,
    rccm: r.rccm,
    encaissement: r.encaissement,
  );

  Plat _platDepuis(String restaurantId, String id, Json saisie, [Plat? base]) {
    final nom = (saisie['nom'] as String? ?? base?.nom ?? '').trim();
    final prix = saisie['prix'] as int? ?? base?.prix ?? 0;
    if (nom.isEmpty || prix <= 0) throw const ErreurApi('VALIDATION', statutHttp: 400);
    return Plat(
      id: id,
      restaurantId: restaurantId,
      nom: nom,
      prix: prix,
      disponible: saisie['disponible'] as bool? ?? base?.disponible ?? true,
      description: saisie.containsKey('description') ? saisie['description'] as String? : base?.description,
      categorie: saisie['categorie'] as String? ?? base?.categorie,
      photoUrl: saisie.containsKey('photoUrl') ? saisie['photoUrl'] as String? : base?.photoUrl,
    );
  }

  @override
  Future<Plat> creerPlat(String restaurantId, Json saisie) => _attendre(() {
    final r = _resto(restaurantId);
    final p = _platDepuis(r.id, _uuid.v4(), saisie);
    _restaurants[r.id] = _copieResto(r, carte: [...r.carte, p]);
    return p;
  });

  @override
  Future<Plat> modifierPlat(String restaurantId, String platId, Json saisie) => _attendre(() {
    final r = _resto(restaurantId);
    final i = r.carte.indexWhere((p) => p.id == platId);
    if (i < 0) throw const ErreurApi('PLAT_INTROUVABLE', statutHttp: 404);
    final p = _platDepuis(r.id, platId, saisie, r.carte[i]);
    _restaurants[r.id] = _copieResto(r, carte: [...r.carte]..[i] = p);
    return p;
  });

  @override
  Future<void> supprimerPlat(String restaurantId, String platId) => _attendre(() {
    final r = _resto(restaurantId);
    if (!r.carte.any((p) => p.id == platId)) throw const ErreurApi('PLAT_INTROUVABLE', statutHttp: 404);
    _restaurants[r.id] = _copieResto(r, carte: r.carte.where((p) => p.id != platId).toList());
  });

  /// Comparaison insensible aux accents et à la casse, comme le service Restaurants.
  static String normaliser(String s) {
    const accents = {
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'ô': 'o',
      'ö': 'o',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
    };
    return s.toLowerCase().split('').map((c) => accents[c] ?? c).join();
  }

  @override
  Future<PageResultat<ResultatPlat>> rechercherPlats(
    String q, {
    String? quartier,
    bool? livraison,
    int? prixMax,
    int page = 1,
    int taillePage = 20,
  }) => _attendre(() {
    if (q.trim().length < 2) throw const ErreurApi('VALIDATION', statutHttp: 400);
    final n = normaliser(q.trim());
    final res = <ResultatPlat>[];
    for (final r in _valides) {
      if (quartier != null && r.quartier != quartier) continue;
      if (livraison == true && !r.services.livraison) continue;
      for (final p in r.carte) {
        if (!normaliser(p.nom).contains(n)) continue;
        if (prixMax != null && p.prix > prixMax) continue;
        res.add(ResultatPlat(plat: p, restaurant: r));
      }
    }
    res.sort((a, b) => a.plat.prix.compareTo(b.plat.prix));
    return _paginer(res, page, taillePage);
  });

  // ---------------------------------------------------------- commandes

  T _idem<T>(String cle, T Function() creer) {
    final deja = _idempotence[cle];
    if (deja != null) return deja as T;
    final v = creer();
    _idempotence[cle] = v as Object;
    return v;
  }

  int _numero = 41;

  @override
  Future<Commande> passerCommande(CommandeSaisie saisie, {required String cleIdempotence}) => _attendre(() {
    return _idem(cleIdempotence, () {
      final r = _resto(saisie.restaurantId);
      final signalements = _signalements(_moi.id);
      if (signalements >= 3) throw const ErreurApi('CLIENT_BLOQUE', statutHttp: 403);
      if (signalements >= 2 && saisie.modePaiement == ModePaiement.especes) {
        throw const ErreurApi('ESPECES_REFUSEES', statutHttp: 403);
      }
      final manquants = _achatsManquants();
      if (manquants > 0 && saisie.modePaiement == ModePaiement.especes) {
        throw ErreurApi('ESPECES_APRES_ACHATS', statutHttp: 403, details: {'achatsManquants': manquants});
      }
      if (!r.ouvertMaintenant) throw const ErreurApi('RESTAURANT_FERME', statutHttp: 422);
      final proposes = {
        ModeCommande.livraison: r.services.livraison,
        ModeCommande.emporter: r.services.emporter,
        ModeCommande.surPlace: true,
      };
      if (proposes[saisie.mode] != true) throw const ErreurApi('MODE_NON_PROPOSE', statutHttp: 422);
      final lignes = saisie.lignes.map((l) {
        final p = r.carte.firstWhere(
          (p) => p.id == l.platId,
          orElse: () => throw const ErreurApi('PLAT_INDISPONIBLE', statutHttp: 422),
        );
        if (!p.disponible) throw const ErreurApi('PLAT_INDISPONIBLE', statutHttp: 422);
        return LigneCommande(platId: p.id, nom: p.nom, prixUnitaire: p.prix, quantite: l.quantite, note: l.note);
      }).toList();
      final sousTotal = lignes.fold(0, (s, l) => s + l.total);
      final bon = saisie.bonId == null ? null : _bons[saisie.bonId];
      if (saisie.bonId != null &&
          (bon?.statut != StatutBon.disponible || saisie.modePaiement != ModePaiement.mobileMoney)) {
        throw const ErreurApi('BON_INVALIDE', statutHttp: 422);
      }
      final frais = saisie.mode == ModeCommande.livraison ? r.services.fraisLivraison : 0;
      final reduction = bon?.reductionSur(sousTotal + frais) ?? 0;
      final c = Commande(
        id: _uuid.v4(),
        numero: 'DR-${(++_numero).toString().padLeft(4, '0')}',
        restaurantId: r.id,
        restaurantNom: r.nom,
        clientId: _moi.id,
        mode: saisie.mode,
        modePaiement: saisie.modePaiement,
        statutPaiement: saisie.modePaiement == ModePaiement.especes
            ? StatutPaiementCommande.aEncaisser
            : StatutPaiementCommande.enAttente,
        statut: StatutCommande.recue,
        lignes: lignes,
        sousTotal: sousTotal,
        fraisLivraison: frais,
        reduction: reduction,
        total: sousTotal + frais - reduction,
        livraison: saisie.livraison,
        trajetMinutes: saisie.mode == ModeCommande.livraison
            ? minutesTrajet(r.position, saisie.livraison?.position)
            : null,
        creeLe: DateTime.now().toUtc(),
        historique: [EtapeCommande(statut: StatutCommande.recue, le: DateTime.now().toUtc())],
      );
      _commandes[c.id] = c;
      _fluxCommandes.add(c);
      if (bon != null) {
        _bons[bon.id] = bon.avec(StatutBon.utilise);
        _bonsUtilises[c.id] = bon.id;
      }
      _notifier(
        _proprietaire(c.restaurantId),
        'commande_nouvelle',
        fr: ('Nouvelle commande', 'Commande ${c.numero} de ${c.total} FCFA à traiter.'),
        en: ('New order', 'Order ${c.numero} of ${c.total} FCFA is waiting.'),
        lien: '/commandes/${c.id}',
      );
      return c;
    });
  });

  Commande _commande(String id) => _commandes[id] ?? (throw const ErreurApi('COMMANDE_INTROUVABLE', statutHttp: 404));

  Commande _avecStatut(
    Commande c,
    StatutCommande s, {
    StatutPaiementCommande? paiement,
    String? motif,
    int? preparation,
    int? ajout,
  }) {
    // Mêmes règles que le serveur : heure recalculée à l'acceptation, au temps ajouté, puis à chaque étape.
    final maintenant = DateTime.now().toUtc();
    final change = s != c.statut;
    final minutes = change && s == StatutCommande.acceptee
        ? preparation ?? _restaurants[c.restaurantId]?.services.delaiPreparationMinutes ?? 20
        : null;
    final base = c.preteVers == null || c.preteVers!.isBefore(maintenant) ? maintenant : c.preteVers!;
    final preteVers = minutes != null
        ? maintenant.add(Duration(minutes: minutes))
        : ajout != null
        ? base.add(Duration(minutes: ajout))
        : change && s == StatutCommande.prete
        ? maintenant
        : c.preteVers;
    final depart = minutes != null || ajout != null || (change && s == StatutCommande.prete)
        ? preteVers
        : change && s == StatutCommande.enRoute
        ? maintenant
        : null;
    final route = c.mode == ModeCommande.livraison ? c.trajetMinutes ?? trajetParDefautMinutes : 0;
    final arriveeVers = depart?.add(Duration(minutes: route + margeEstimationMinutes)) ?? c.arriveeVers;
    final n = Commande(
      id: c.id,
      numero: c.numero,
      restaurantId: c.restaurantId,
      restaurantNom: c.restaurantNom,
      clientId: c.clientId,
      mode: c.mode,
      modePaiement: c.modePaiement,
      statutPaiement: paiement ?? c.statutPaiement,
      statut: s,
      lignes: c.lignes,
      sousTotal: c.sousTotal,
      fraisLivraison: c.fraisLivraison,
      total: c.total,
      livraison: c.livraison,
      trajetMinutes: c.trajetMinutes,
      preparationMinutes: minutes ?? c.preparationMinutes,
      preteVers: preteVers,
      promiseLe: minutes != null ? arriveeVers : c.promiseLe,
      arriveeVers: arriveeVers,
      annulableLe: s != StatutCommande.acceptee
          ? null
          : minutes != null
          ? preteVers!.add(const Duration(minutes: 20))
          : c.annulableLe,
      retard: c.retard,
      reduction: c.reduction,
      creeLe: c.creeLe,
      historique: s == c.statut
          ? c.historique
          : [...c.historique, EtapeCommande(statut: s, le: DateTime.now().toUtc(), motif: motif)],
    );
    _commandes[n.id] = n;
    for (final k in _courses.values.where((k) => k.commandeId == n.id).toList()) {
      _courses[k.id] = k.avec(preteVers: n.preteVers, platPret: _platPret(n));
    }
    if (s == StatutCommande.refusee || s == StatutCommande.annulee) _rendreBon(n.id);
    _fluxCommandes.add(n);
    if (s != c.statut) _notifierStatut(n, s);
    if (paiement == StatutPaiementCommande.reussi && c.statutPaiement == StatutPaiementCommande.enAttente) {
      _notifier(
        c.clientId,
        'paiement_reussi',
        fr: ('Paiement reçu', '${c.restaurantNom} : votre paiement Mobile Money est confirmé.'),
        en: ('Payment received', '${c.restaurantNom}: your Mobile Money payment is confirmed.'),
        lien: '/commandes/${c.id}',
      );
    }
    if (paiement == StatutPaiementCommande.rembourse && c.statutPaiement == StatutPaiementCommande.reussi) {
      _notifier(
        _proprietaire(c.restaurantId),
        'commande_remboursee',
        fr: ('Commande remboursée', 'Le client a été remboursé en entier. Le détail est dans vos ventes.'),
        en: ('Order refunded', 'The customer has been refunded in full. Details are in your sales.'),
        lien: '/commandes/${c.id}',
      );
      _notifier(
        c.clientId,
        'paiement_rembourse',
        fr: ('Remboursement effectué', '${c.restaurantNom} : votre commande a été remboursée sur votre Mobile Money.'),
        en: ('Refund sent', '${c.restaurantNom}: your order has been refunded to your Mobile Money.'),
        lien: '/commandes/${c.id}',
      );
    }
    return n;
  }

  static bool _platPret(Commande c) => c.historique.any((e) => e.statut == StatutCommande.prete);

  /// Comme le service Commandes : achats en ligne reçus depuis la dernière commande en espèces.
  int _achatsManquants() {
    final miennes = _commandes.values.where((c) => c.clientId == _moi.id).toList();
    const sansSuite = {StatutCommande.refusee, StatutCommande.annulee};
    final especes = miennes.where((c) => c.modePaiement == ModePaiement.especes && !sansSuite.contains(c.statut));
    final derniere = especes.map((c) => c.creeLe).fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    bool recue(EtapeCommande e) =>
        (e.statut == StatutCommande.livree || e.statut == StatutCommande.servie) &&
        (derniere == null || e.le.isAfter(derniere));
    final achats = miennes.where(
      (c) =>
          c.modePaiement == ModePaiement.mobileMoney &&
          c.statutPaiement == StatutPaiementCommande.reussi &&
          c.historique.any(recue),
    );
    return max(0, achatsAvantEspeces - achats.length);
  }

  @override
  Future<EtatEspeces> lireEtatEspeces() => _attendre(() {
    if (_signalements(_moi.id) >= 2) {
      return EtatEspeces(disponible: false, achatsRequis: achatsAvantEspeces, nonRemises: true);
    }
    final manquants = _achatsManquants();
    return EtatEspeces(disponible: manquants == 0, achatsRequis: achatsAvantEspeces, achatsManquants: manquants);
  });

  @override
  Future<PageResultat<Commande>> listerMesCommandes({int page = 1, int taillePage = 20}) => _attendre(() {
    final l = _commandes.values.where((c) => c.clientId == _moi.id).toList()
      ..sort((a, b) => b.creeLe.compareTo(a.creeLe));
    return _paginer(l, page, taillePage);
  });

  @override
  Future<Commande> lireCommande(String commandeId) => _attendre(() => _commande(commandeId));

  @override
  Future<Commande> ajouterTempsPreparation(String commandeId, int minutes) => _attendre(() {
    final c = _commande(commandeId);
    if (c.statut != StatutCommande.acceptee && c.statut != StatutCommande.enPreparation) {
      throw const ErreurApi('TRANSITION_INTERDITE', statutHttp: 409);
    }
    final n = _avecStatut(c, c.statut, ajout: minutes);
    final heure = DateFormat.Hm().format(n.arriveeVers!.toLocal());
    _notifier(
      c.clientId,
      'commande_retard',
      fr: ('Nouvelle heure prévue', '${c.restaurantNom} : le restaurant a besoin de plus de temps. Comptez $heure.'),
      en: ('New expected time', '${c.restaurantNom}: the restaurant needs more time. Expect it by $heure.'),
      lien: '/commandes/${c.id}',
    );
    return n;
  });

  @override
  Future<Commande> changerStatutCommande(
    String commandeId,
    StatutCommande statut, {
    String? motif,
    int? preparationMinutes,
  }) => _attendre(() {
    final c = _commande(commandeId);
    // Comme le serveur : en route et livrée en livraison seulement, servie pour les autres modes.
    final livraison = c.mode == ModeCommande.livraison;
    final horsMode = livraison
        ? statut == StatutCommande.servie
        : statut == StatutCommande.enRoute || statut == StatutCommande.livree;
    if (c.statut.estFinal || horsMode) throw const ErreurApi('TRANSITION_INTERDITE', statutHttp: 409);
    // Commande payée puis refusée ou annulée : le client est remboursé.
    final rembourser =
        (statut == StatutCommande.refusee || statut == StatutCommande.annulee) &&
        c.statutPaiement == StatutPaiementCommande.reussi &&
        c.modePaiement == ModePaiement.mobileMoney;
    // Espèces : encaissées quand la commande est remise au client.
    final encaisser = statut == StatutCommande.servie && c.modePaiement == ModePaiement.especes;
    return _avecStatut(
      c,
      statut,
      motif: motif,
      preparation: preparationMinutes,
      paiement: rembourser
          ? StatutPaiementCommande.rembourse
          : encaisser
          ? StatutPaiementCommande.reussi
          : null,
    );
  });

  @override
  Future<List<Commande>> listerCommandesRestaurant(
    String restaurantId, {
    List<StatutCommande>? statuts,
    String? date,
  }) => _attendre(
    () =>
        _commandes.values
            .where(
              (c) =>
                  c.restaurantId == restaurantId &&
                  (statuts == null || statuts.contains(c.statut)) &&
                  (date == null || jourDe(c.creeLe) == date),
            )
            .toList()
          ..sort((a, b) => b.creeLe.compareTo(a.creeLe)),
  );

  /// Date « AAAA-MM-JJ » d'un instant, à l'heure locale.
  static String jourDe(DateTime d) => d.toLocal().toIso8601String().substring(0, 10);

  @override
  Stream<Commande> suivreCommandesRestaurant(String restaurantId) =>
      _fluxCommandes.stream.where((c) => c.restaurantId == restaurantId);

  /// Fait avancer la commande d'un statut toutes les [pasSuivi], comme le ferait le restaurant.
  @override
  Stream<Commande> suivreCommande(String commandeId) {
    Timer? minuteur;
    late StreamController<Commande> sortie;
    StreamSubscription<Commande>? abonnement;

    List<StatutCommande> parcours(Commande c) => c.mode == ModeCommande.livraison
        ? const [
            StatutCommande.acceptee,
            StatutCommande.enPreparation,
            StatutCommande.prete,
            StatutCommande.enRoute,
            StatutCommande.livree,
          ]
        : const [StatutCommande.acceptee, StatutCommande.enPreparation, StatutCommande.prete, StatutCommande.servie];

    sortie = StreamController<Commande>(
      onListen: () {
        abonnement = _fluxCommandes.stream.where((c) => c.id == commandeId).listen(sortie.add);
        final c = _commandes[commandeId];
        if (c == null) {
          sortie.addError(const ErreurApi('COMMANDE_INTROUVABLE', statutHttp: 404));
          return;
        }
        sortie.add(c);
        var pasEnRoute = 0;
        minuteur = Timer.periodic(pasSuivi, (_) {
          final actuelle = _commandes[commandeId]!;
          if (actuelle.statut == StatutCommande.enRoute && ++pasEnRoute < pasTrajet) return;
          if (actuelle.statut.estFinal) {
            minuteur?.cancel();
            return;
          }
          // Mobile Money : le restaurant n'accepte qu'une fois le paiement réussi.
          if (actuelle.statutPaiement == StatutPaiementCommande.enAttente) return;
          final etapes = parcours(actuelle);
          final i = etapes.indexOf(actuelle.statut);
          _avecStatut(actuelle, etapes[i + 1]);
        });
      },
      onCancel: () {
        minuteur?.cancel();
        abonnement?.cancel();
      },
    );
    return sortie.stream;
  }

  // ------------------------------------------------------- réservations

  /// Types de table et tranches d'un restaurant de démo, avec les valeurs par défaut du serveur.
  static const _tranchesDemo = [
    TrancheReservation(jours: [1, 2, 3, 4, 5, 6, 7], debut: '12:00', fin: '13:00'),
    TrancheReservation(jours: [1, 2, 3, 4, 5, 6, 7], debut: '13:00', fin: '15:00'),
    TrancheReservation(jours: [1, 2, 3, 4, 5, 6, 7], debut: '19:00', fin: '20:00'),
    TrancheReservation(jours: [1, 2, 3, 4, 5, 6, 7], debut: '20:00', fin: '21:00'),
    TrancheReservation(jours: [1, 2, 3, 4, 5, 6, 7], debut: '21:00', fin: '23:00'),
  ];

  List<TypeTable> _typesTable(Restaurant r) => r.services.typesTable.isNotEmpty
      ? r.services.typesTable
      : [TypeTable(id: r.id, nom: 'Standard', prix: prixReservationMin, places: r.services.placesParCreneau ?? 20)];

  List<Creneau> _creneaux(Restaurant r, String date) {
    if (!r.services.reservation) throw const ErreurApi('RESERVATIONS_FERMEES', statutHttp: 409);
    final jour = DateTime.parse(date).weekday;
    final tranches = r.services.tranchesReservation.isEmpty ? _tranchesDemo : r.services.tranchesReservation;
    final types = _typesTable(r);
    return [
      for (final t in tranches.where((t) => t.jours.contains(jour)))
        () {
          final restants = [
            for (final type in types)
              TypeTable(
                id: type.id,
                nom: type.nom,
                prix: type.prix,
                places: type.places,
                // Un créneau complet (19:00) et un presque plein (20:00) pour montrer ces états.
                placesRestantes: switch (t.debut) {
                  '19:00' => 0,
                  '20:00' => min(6, type.places),
                  _ => type.places,
                },
              ),
          ];
          return Creneau(
            heure: t.debut,
            fin: t.fin,
            placesRestantes: restants.fold(0, (m, x) => max(m, x.placesRestantes!)),
            typesTable: restants,
          );
        }(),
    ]..sort((a, b) => a.heure.compareTo(b.heure));
  }

  @override
  Future<List<Creneau>> listerCreneaux(String restaurantId, {required String date, int personnes = 2}) =>
      _attendre(() => _creneaux(_resto(restaurantId), date));

  @override
  Future<Reservation> reserver(ReservationSaisie saisie, {required String cleIdempotence}) => _attendre(() {
    return _idem(cleIdempotence, () {
      final r = _resto(saisie.restaurantId);
      final creneau = _creneaux(r, saisie.date).where((c) => c.heure == saisie.heure).firstOrNull;
      if (creneau == null) throw const ErreurApi('CRENEAU_INVALIDE', statutHttp: 422);
      final type = saisie.typeTableId == null
          ? creneau.typesTable.first
          : creneau.typesTable.where((t) => t.id == saisie.typeTableId).firstOrNull;
      if (type == null) throw const ErreurApi('TYPE_TABLE_INVALIDE', statutHttp: 422);
      if (type.placesRestantes! < saisie.personnes) throw const ErreurApi('CRENEAU_COMPLET', statutHttp: 409);
      final res = Reservation(
        id: _uuid.v4(),
        restaurantId: r.id,
        restaurantNom: r.nom,
        clientId: _moi.id,
        date: saisie.date,
        heure: saisie.heure,
        personnes: saisie.personnes,
        clientNom: saisie.clientNom,
        clientTelephone: saisie.clientTelephone,
        note: saisie.note,
        statut: StatutReservation.demandee,
        creeLe: DateTime.now().toUtc(),
        typeTable: type.nom,
        prix: type.prix,
        commission: commissionReservation,
        statutPaiement: StatutPaiement.enAttente,
        payerAvant: DateTime.now().toUtc().add(const Duration(minutes: 30)),
      );
      return _reservations[res.id] = res;
    });
  });

  /// Paiement reçu : le restaurant voit la demande et « confirme » la table quelques secondes après.
  void _reservationPayee(String id) {
    final r = _reservations[id];
    if (r == null || !r.aPayer) return;
    _reservations[id] = r.avecStatut(r.statut, paiement: StatutPaiement.reussi);
    _notifier(
      _proprietaire(r.restaurantId),
      'reservation_nouvelle',
      fr: ('Nouvelle réservation', 'Table pour ${r.personnes} le ${r.date} à ${r.heure}, à confirmer.'),
      en: ('New booking', 'Table for ${r.personnes} on ${r.date} at ${r.heure}, awaiting confirmation.'),
      lien: '/reservations/${r.id}',
    );
    Timer(const Duration(seconds: 5), () {
      final r = _reservations[id];
      if (r != null && r.statut == StatutReservation.demandee) {
        _reservations[id] = r.avecStatut(StatutReservation.confirmee, table: 'Table 4');
        _notifierReservation(r, StatutReservation.confirmee);
      }
    });
  }

  @override
  Future<List<Reservation>> listerMesReservations() =>
      _attendre(() => _reservations.values.where((r) => r.clientId == _moi.id).toList());

  @override
  Future<Reservation> changerStatutReservation(
    String reservationId,
    StatutReservation statut, {
    String? table,
    String? message,
  }) => _attendre(() {
    final r = _reservations[reservationId] ?? (throw const ErreurApi('RESERVATION_INTROUVABLE', statutHttp: 404));
    _notifierReservation(r, statut);
    if (!r.aPayer) _notifierReservation(r, statut);
    // Le client qui annule n'est pas remboursé ; le restaurant qui refuse ou annule rembourse tout.
    final rembourser =
        r.payee &&
        r.clientId != _moi.id &&
        (statut == StatutReservation.refusee || statut == StatutReservation.annulee);
    return _reservations[r.id] = r.avecStatut(
      statut,
      table: table,
      message: message,
      paiement: rembourser ? StatutPaiement.rembourse : null,
    );
  });

  @override
  Future<List<Reservation>> listerReservationsRestaurant(String restaurantId, {String? date}) => _attendre(
    () =>
        // Une demande non payée n'est pas montrée au restaurant.
        _reservations.values
            .where(
              (r) =>
                  r.restaurantId == restaurantId &&
                  (date == null || r.date == date) &&
                  r.statutPaiement != StatutPaiement.enAttente &&
                  r.statutPaiement != StatutPaiement.echoue,
            )
            .toList()
          ..sort((a, b) => '${a.date} ${a.heure}'.compareTo('${b.date} ${b.heure}')),
  );

  // ---------------------------------------------------------- paiements

  @override
  Future<Paiement> initierPaiement({
    String? commandeId,
    String? reservationId,
    required Operateur operateur,
    required String telephone,
    required String cleIdempotence,
  }) => _attendre(() {
    return _idem(cleIdempotence, () {
      final c = commandeId == null ? null : _commande(commandeId);
      final resa = c != null ? null : _reservations[reservationId];
      if (c == null && resa == null) throw const ErreurApi('RESERVATION_INTROUVABLE', statutHttp: 404);
      if (resa != null && !resa.aPayer) throw const ErreurApi('RESERVATION_NON_PAYABLE', statutHttp: 409);
      final p = Paiement(
        id: _uuid.v4(),
        commandeId: c?.id,
        reservationId: resa?.id,
        montant: c?.total ?? resa!.prix,
        operateur: operateur,
        statut: StatutPaiement.enAttente,
        telephoneMasque: '${telephone.substring(4, 5)}****${telephone.substring(telephone.length - 4)}',
      );
      _paiements[p.id] = p;
      // Le client « valide sur son téléphone » au bout de 3 s.
      Timer(const Duration(seconds: 3), () {
        _paiements[p.id] = Paiement(
          id: p.id,
          commandeId: p.commandeId,
          reservationId: p.reservationId,
          montant: p.montant,
          operateur: p.operateur,
          statut: StatutPaiement.reussi,
          telephoneMasque: p.telephoneMasque,
        );
        if (resa != null) return _reservationPayee(resa.id);
        final actuelle = _commandes[c!.id];
        if (actuelle != null) _avecStatut(actuelle, actuelle.statut, paiement: StatutPaiementCommande.reussi);
      });
      return p;
    });
  });

  @override
  Future<Paiement> lirePaiement(String paiementId) =>
      _attendre(() => _paiements[paiementId] ?? (throw const ErreurApi('INTROUVABLE', statutHttp: 404)));

  // -------------------------------------------------------------- admin

  @override
  Future<List<Restaurant>> listerRestaurantsAdmin({StatutRestaurant? statut}) =>
      _attendre(() => _restaurants.values.where((r) => statut == null || r.statut == statut).toList());

  @override
  Future<Restaurant> deciderRestaurant(String restaurantId, StatutRestaurant decision, {String? motif}) =>
      _attendre(() {
        final r = _resto(restaurantId);
        if (decision == StatutRestaurant.enAttente) throw const ErreurApi('VALIDATION', statutHttp: 400);
        if (decision != StatutRestaurant.valide && (motif == null || motif.trim().isEmpty)) {
          throw const ErreurApi('MOTIF_REQUIS', statutHttp: 400);
        }
        final (tFr, tEn) = switch (decision) {
          StatutRestaurant.valide => (
            ('Restaurant validé', 'votre restaurant est validé et visible des clients.'),
            ('Restaurant approved', 'your restaurant is approved and visible to customers.'),
          ),
          StatutRestaurant.suspendu => (
            ('Restaurant suspendu', 'votre restaurant est suspendu. Motif : $motif'),
            ('Restaurant suspended', 'your restaurant is suspended. Reason: $motif'),
          ),
          _ => (
            ('Restaurant refusé', 'votre restaurant n’a pas été validé. Motif : $motif'),
            ('Restaurant declined', 'your restaurant was not approved. Reason: $motif'),
          ),
        };
        _notifier(
          _proprietaire(r.id),
          'restaurant_decide',
          fr: (tFr.$1, '${r.nom} : ${tFr.$2}'),
          en: (tEn.$1, '${r.nom}: ${tEn.$2}'),
          lien: '/restaurants/${r.id}',
        );
        return _restaurants[r.id] = _copieResto(r, statut: decision);
      });

  // ------------------------------------------- comptes et commandes (admin)

  /// Comptes de démo : les 4 comptes de rôle, les clients des commandes et des avis, les livreurs.
  late final Map<String, UtilisateurAdmin> _comptes = _amorcerComptes();

  Map<String, UtilisateurAdmin> _amorcerComptes() {
    final maintenant = DateTime.now().toUtc();
    final m = <String, UtilisateurAdmin>{};
    var n = 0;
    void ajouter(
      String id,
      String nom,
      Role role, {
      String? tel,
      String? email,
      int jours = 30,
      bool suspendu = false,
    }) {
      n++;
      m[id] = UtilisateurAdmin(
        utilisateur: Utilisateur(
          id: id,
          nom: nom,
          roles: Role.avecClient([role]),
          langue: n.isEven ? Langue.en : Langue.fr,
          telephone: tel ?? '+2376901234${(n + 20).toString().padLeft(2, '0')}',
          email: email,
        ),
        statut: suspendu ? StatutCompte.suspendu : StatutCompte.actif,
        creeLe: maintenant.subtract(Duration(days: jours, hours: n * 3)),
      );
    }

    final courant = _utilisateur;
    for (final r in Role.values) {
      final s = sessionDemo(r).utilisateur;
      ajouter(s.id, s.nom, r, tel: s.telephone, email: s.email, jours: 60 - r.index * 5);
    }
    _utilisateur = courant; // sessionDemo ouvre une session : on remet celle en cours.
    const clients = ['Brice K.', 'Carine T.', 'Dieudonné F.', 'Estelle N.', 'Fabrice M.'];
    for (var i = 0; i < clients.length; i++) {
      ajouter('c0000000-0000-4000-8000-0000000000${10 + i}', clients[i], Role.client, jours: 2 + i * 6);
    }
    for (final a in _avis.values) {
      if (a.clientNom != null && !m.containsKey(a.clientId)) {
        ajouter(a.clientId, a.clientNom!, Role.client, jours: 12, suspendu: a.note <= 1);
      }
    }
    for (final lv in _livreurs.values) {
      if (!m.containsKey(lv.id)) {
        ajouter(
          lv.id,
          lv.nom,
          Role.livreur,
          tel: lv.telephone,
          jours: 20,
          suspendu: lv.statut == StatutLivreur.suspendu,
        );
      }
    }
    ajouter('c0000000-0000-4000-8000-000000000050', 'Gaëlle S.', Role.client, jours: 1, suspendu: true);
    return m;
  }

  @override
  Future<PageResultat<UtilisateurAdmin>> listerUtilisateursAdmin({
    Role? role,
    StatutCompte? statut,
    String? q,
    int page = 1,
    int taillePage = 20,
  }) => _attendre(() {
    final recherche = q?.trim().toLowerCase() ?? '';
    bool trouve(Utilisateur u) =>
        recherche.isEmpty ||
        u.nom.toLowerCase().contains(recherche) ||
        (u.telephone ?? '').contains(recherche) ||
        (u.email ?? '').toLowerCase().contains(recherche);
    final l =
        _comptes.values
            .where(
              (c) =>
                  (role == null || c.utilisateur.roles.contains(role)) &&
                  (statut == null || c.statut == statut) &&
                  trouve(c.utilisateur),
            )
            .toList()
          ..sort((a, b) => b.creeLe.compareTo(a.creeLe));
    return _paginer(l, page, taillePage);
  });

  void _contactLibre(String? id, String? telephone, String? email) {
    if (telephone == null && email == null) {
      throw const ErreurApi('VALIDATION', statutHttp: 400, details: {'champ': 'telephone'});
    }
    for (final c in _comptes.values.where((c) => c.id != id)) {
      if (email != null && c.utilisateur.email == email) throw const ErreurApi('EMAIL_DEJA_UTILISE', statutHttp: 409);
      if (telephone != null && c.utilisateur.telephone == telephone) {
        throw const ErreurApi('TELEPHONE_DEJA_UTILISE', statutHttp: 409);
      }
    }
  }

  @override
  Future<UtilisateurAdmin> creerUtilisateurAdmin({
    required String nom,
    required List<Role> roles,
    required Langue langue,
    String? telephone,
    String? email,
    String? motDePasse,
  }) => _attendre(() {
    _contactLibre(null, telephone, email);
    if (roles.isEmpty || (roles.contains(Role.admin) && (email == null || motDePasse == null))) {
      throw const ErreurApi('VALIDATION', statutHttp: 400);
    }
    final id = _uuid.v4();
    return _comptes[id] = UtilisateurAdmin(
      utilisateur: Utilisateur(
        id: id,
        nom: nom,
        roles: Role.avecClient(roles),
        langue: langue,
        telephone: telephone,
        email: email,
      ),
      statut: StatutCompte.actif,
      creeLe: DateTime.now().toUtc(),
    );
  });

  @override
  Future<UtilisateurAdmin> modifierUtilisateurAdmin(
    String utilisateurId, {
    required String nom,
    required Langue langue,
    required String? telephone,
    required String? email,
  }) => _attendre(() {
    final c = _comptes[utilisateurId] ?? (throw const ErreurApi('UTILISATEUR_INTROUVABLE', statutHttp: 404));
    _contactLibre(utilisateurId, telephone, email);
    final u = c.utilisateur;
    return _comptes[utilisateurId] = UtilisateurAdmin(
      utilisateur: Utilisateur(
        id: u.id,
        nom: nom,
        roles: u.roles,
        langue: langue,
        telephone: telephone,
        email: email,
        photoUrl: u.photoUrl,
        quartier: u.quartier,
        adresse: u.adresse,
        conditionsVersion: u.conditionsVersion,
      ),
      statut: c.statut,
      creeLe: c.creeLe,
    );
  });

  @override
  Future<void> supprimerUtilisateurAdmin(String utilisateurId) => _attendre(() {
    final c = _comptes[utilisateurId] ?? (throw const ErreurApi('UTILISATEUR_INTROUVABLE', statutHttp: 404));
    refus(String raison) => ErreurApi('SUPPRESSION_IMPOSSIBLE', statutHttp: 409, details: {'raison': raison});
    if (c.utilisateur.roles.contains(Role.admin)) throw refus('administrateur');
    if (_commandes.values.any((x) => x.clientId == c.id && !x.statut.estFinal)) throw refus('commandes_en_cours');
    _comptes.remove(utilisateurId);
  });

  @override
  Future<UtilisateurAdmin> changerStatutUtilisateur(String utilisateurId, StatutCompte statut, {String? motif}) =>
      _attendre(() {
        final c = _comptes[utilisateurId] ?? (throw const ErreurApi('UTILISATEUR_INTROUVABLE', statutHttp: 404));
        if (statut == StatutCompte.suspendu && (motif == null || motif.trim().isEmpty)) {
          throw const ErreurApi('MOTIF_REQUIS', statutHttp: 400);
        }
        return _comptes[utilisateurId] = c.avec(statut: statut);
      });

  @override
  Future<UtilisateurAdmin> changerRolesUtilisateur(String utilisateurId, List<Role> roles) => _attendre(() {
    final c = _comptes[utilisateurId] ?? (throw const ErreurApi('UTILISATEUR_INTROUVABLE', statutHttp: 404));
    if (roles.isEmpty) throw const ErreurApi('VALIDATION', statutHttp: 400);
    if (utilisateurId == _utilisateur?.id && !roles.contains(Role.admin)) {
      throw const ErreurApi('VALIDATION', statutHttp: 400);
    }
    return _comptes[utilisateurId] = c.avec(roles: Role.avecClient(roles));
  });

  @override
  Future<PageResultat<Commande>> listerCommandesAdmin({
    List<StatutCommande>? statuts,
    String? restaurantId,
    String? du,
    String? au,
    int page = 1,
    int taillePage = 20,
  }) => _attendre(() {
    final l = _commandes.values.where((c) {
      final j = jourDe(c.creeLe);
      return (statuts == null || statuts.isEmpty || statuts.contains(c.statut)) &&
          (restaurantId == null || c.restaurantId == restaurantId) &&
          (du == null || j.compareTo(du) >= 0) &&
          (au == null || j.compareTo(au) <= 0);
    }).toList()..sort((a, b) => b.creeLe.compareTo(a.creeLe));
    return _paginer(l, page, taillePage);
  });

  // ------------------------------------------------- livraisons (sprint 2)

  final _livreurs = <String, Livreur>{};
  final _collaborations = <String, Collaboration>{};
  final _courses = <String, Course>{};

  /// Boîte de chaque utilisateur de la démo, plus récentes d'abord.
  final _boites = <String, List<NotificationApp>>{};
  List<NotificationApp> get _notifications => _boites[_utilisateur?.id ?? ''] ??= [];

  static String _idDemo(Role r) => 'c0000000-0000-4000-8000-00000000000${r.index + 1}';

  /// Mêmes types, textes et liens que le service Notifications.
  void _notifier(
    String? utilisateurId,
    String type, {
    required (String, String) fr,
    required (String, String) en,
    String? lien,
    Duration ilYA = Duration.zero,
    bool lue = false,
  }) {
    if (utilisateurId == null) return;
    final (titre, texte) = _utilisateur?.langue == Langue.en ? en : fr;
    (_boites[utilisateurId] ??= []).insert(
      0,
      NotificationApp(
        id: _uuid.v4(),
        type: type,
        titre: titre,
        texte: texte,
        lien: lien,
        lue: lue,
        creeLe: DateTime.now().toUtc().subtract(ilYA),
      ),
    );
  }

  String? _proprietaire(String restaurantId) =>
      restaurantId == restaurantDemo ? _idDemo(Role.restaurateur) : _restaurants[restaurantId]?.proprietaireId;

  static const _textesStatut = {
    StatutCommande.acceptee: ('votre commande a été acceptée.', 'your order has been accepted.'),
    StatutCommande.refusee: ('votre commande a été refusée.', 'your order has been declined.'),
    StatutCommande.enPreparation: ('votre commande est en préparation.', 'your order is being prepared.'),
    StatutCommande.prete: ('votre commande est prête.', 'your order is ready.'),
    StatutCommande.enRoute: ('votre commande est en route.', 'your order is on its way.'),
    StatutCommande.livree: (
      'votre commande a été livrée. Bon appétit !',
      'your order has been delivered. Enjoy your meal!',
    ),
    StatutCommande.servie: (
      'votre commande a été servie. Bon appétit !',
      'your order has been served. Enjoy your meal!',
    ),
    StatutCommande.annulee: ('votre commande a été annulée.', 'your order has been cancelled.'),
  };

  void _notifierStatut(Commande c, StatutCommande s) {
    final lien = '/commandes/${c.id}';
    if (s == StatutCommande.annulee && c.clientId == _utilisateur?.id) {
      return _notifier(
        _proprietaire(c.restaurantId),
        'commande_annulee_client',
        fr: ('Commande annulée', 'Le client a annulé sa commande.'),
        en: ('Order cancelled', 'The customer cancelled their order.'),
        lien: lien,
      );
    }
    final t = s == StatutCommande.servie && c.mode == ModeCommande.emporter
        ? ('vous avez récupéré votre commande. Bon appétit !', 'you have picked up your order. Enjoy your meal!')
        : _textesStatut[s];
    if (t == null) return;
    _notifier(
      c.clientId,
      'commande_statut',
      fr: ('Suivi de commande', '${c.restaurantNom} : ${t.$1}'),
      en: ('Order update', '${c.restaurantNom}: ${t.$2}'),
      lien: lien,
    );
  }

  void _notifierReservation(Reservation r, StatutReservation s) {
    final lien = '/reservations/${r.id}';
    if (s == StatutReservation.annulee && r.clientId == _utilisateur?.id) {
      return _notifier(
        _proprietaire(r.restaurantId),
        'reservation_annulee_client',
        fr: ('Réservation annulée', 'Le client a annulé sa réservation (${r.date} à ${r.heure}).'),
        en: ('Booking cancelled', 'The customer cancelled their booking (${r.date} at ${r.heure}).'),
        lien: lien,
      );
    }
    final t = switch (s) {
      StatutReservation.confirmee => (
        ('Réservation confirmée', 'votre réservation est confirmée'),
        ('Booking confirmed', 'your booking is confirmed'),
      ),
      StatutReservation.refusee => (
        ('Réservation refusée', 'votre réservation n’a pas pu être acceptée'),
        ('Booking declined', 'your booking could not be accepted'),
      ),
      StatutReservation.annulee => (
        ('Réservation annulée', 'votre réservation a été annulée'),
        ('Booking cancelled', 'your booking has been cancelled'),
      ),
      _ => null,
    };
    if (t == null) return;
    _notifier(
      r.clientId,
      'reservation_statut',
      fr: (t.$1.$1, '${r.restaurantNom} : ${t.$1.$2} (${r.date} à ${r.heure}).'),
      en: (t.$2.$1, '${r.restaurantNom}: ${t.$2.$2} (${r.date} at ${r.heure}).'),
      lien: lien,
    );
  }

  /// Quelques notifications dans chaque espace, pour que la démo ne s'ouvre pas sur une boîte vide.
  void _amorcerNotifications() {
    _notifier(
      _idDemo(Role.client),
      'annonce',
      fr: ('Bienvenue sur Dschang Saveurs', 'Commandez ou réservez dans les restaurants de la ville.'),
      en: ('Welcome to Dschang Saveurs', 'Order from or book the restaurants in town.'),
      ilYA: const Duration(days: 1),
    );
    _notifier(
      _idDemo(Role.restaurateur),
      'reservation_nouvelle',
      fr: ('Nouvelle réservation', 'Table pour 6 aujourd’hui à 20:00, à confirmer.'),
      en: ('New booking', 'Table for 6 today at 20:00, awaiting confirmation.'),
      ilYA: const Duration(hours: 3),
    );
    _notifier(
      _idDemo(Role.restaurateur),
      'collaboration_demandee',
      fr: ('Demande de collaboration', 'Un livreur indépendant souhaite livrer pour votre restaurant.'),
      en: ('Partnership request', 'An independent rider would like to deliver for your restaurant.'),
      ilYA: const Duration(hours: 2),
    );
    _notifier(
      _idDemo(Role.livreur),
      'course_proposee',
      fr: ('Nouvelle course', 'Le Menoua Grill : une livraison vous est proposée.'),
      en: ('New delivery', 'Le Menoua Grill: a delivery is offered to you.'),
      ilYA: const Duration(minutes: 4),
    );
    _notifier(
      _idDemo(Role.admin),
      'livreur_a_valider',
      fr: ('Livreur à valider', 'Un nouveau livreur attend votre validation.'),
      en: ('Rider to review', 'A new rider is awaiting your approval.'),
      ilYA: const Duration(hours: 5),
    );
  }

  final _avis = <String, Avis>{};

  Livreur _livreur(String id) => _livreurs[id] ?? (throw const ErreurApi('LIVREUR_INTROUVABLE', statutHttp: 404));

  @override
  Future<Livreur> inscrireLivreur(InscriptionLivreur saisie) => _attendre(() {
    final u = _moi;
    if (_livreurs.containsKey(u.id)) throw const ErreurApi('LIVREUR_DEJA_INSCRIT', statutHttp: 409);
    if (!u.roles.contains(Role.livreur)) {
      _utilisateur = u.avec(roles: [...u.roles, Role.livreur]);
    }
    _notifier(
      _idDemo(Role.admin),
      'livreur_a_valider',
      fr: ('Livreur à valider', 'Un nouveau livreur attend votre validation.'),
      en: ('Rider to review', 'A new rider is awaiting your approval.'),
      lien: '/livreurs/${u.id}',
    );
    return _livreurs[u.id] = Livreur(
      id: u.id,
      nom: saisie.nom,
      telephone: saisie.telephone,
      type: TypeLivreur.independant,
      statut: StatutLivreur.enAttente,
      disponible: false,
      moyen: saisie.moyen?.valeur,
      photoUrl: saisie.photoUrl,
      zones: saisie.zones,
      pieceIdentiteUrl: saisie.pieceIdentiteUrl,
      dossier: saisie.dossier,
    );
  });

  @override
  Future<Livreur> modifierMonProfilLivreur(Json champs) => _attendre(() {
    final l = _livreur(_moi.id);
    final d = DossierLivreur.fromJson({...l.dossier.toJson(), ...champs});
    return _livreurs[l.id] = Livreur(
      id: l.id,
      nom: champs['nom'] as String? ?? l.nom,
      telephone: l.telephone,
      type: l.type,
      statut: l.statut,
      disponible: l.disponible,
      moyen: champs['moyen'] as String? ?? l.moyen,
      restaurants: l.restaurants,
      photoUrl: champs['photoUrl'] as String? ?? l.photoUrl,
      zones: (champs['zones'] as List?)?.cast<String>() ?? l.zones,
      pieceIdentiteUrl: champs['pieceIdentiteUrl'] as String? ?? l.pieceIdentiteUrl,
      dossier: d,
    );
  });

  @override
  Future<Livreur> lireMonProfilLivreur() => _attendre(() => _livreur(_moi.id));

  @override
  Future<Livreur> changerDisponibilite(bool disponible) =>
      _attendre(() => _livreurs[_moi.id] = _livreur(_moi.id).avec(disponible: disponible));

  @override
  Future<List<Collaboration>> listerMesCollaborations() =>
      _attendre(() => _collaborations.values.where((c) => c.livreurId == _moi.id).toList());

  @override
  Future<Collaboration> demanderCollaboration(String restaurantId, {String? message}) => _attendre(() {
    final l = _livreur(_moi.id);
    if (l.statut != StatutLivreur.valide) throw const ErreurApi('LIVREUR_NON_VALIDE', statutHttp: 409);
    if (_collaborations.values.any((c) => c.livreurId == l.id && c.restaurantId == restaurantId)) {
      throw const ErreurApi('COLLABORATION_EXISTANTE', statutHttp: 409);
    }
    final c = Collaboration(
      id: _uuid.v4(),
      livreurId: l.id,
      livreurNom: l.nom,
      restaurantId: restaurantId,
      restaurantNom: _resto(restaurantId).nom,
      statut: StatutCollaboration.demandee,
      message: message,
      creeLe: DateTime.now().toUtc(),
    );
    _notifier(
      _proprietaire(restaurantId),
      'collaboration_demandee',
      fr: ('Demande de collaboration', 'Un livreur indépendant souhaite livrer pour votre restaurant.'),
      en: ('Partnership request', 'An independent rider would like to deliver for your restaurant.'),
      lien: '/collaborations/${c.id}',
    );
    return _collaborations[c.id] = c;
  });

  @override
  Future<List<Course>> listerMesCourses({String? restaurantId, bool? enCours}) => _attendre(() {
    _cloreEcheances();
    return _courses.values
        .where((c) {
          if (c.livreurId != _moi.id) return false;
          if (restaurantId != null && c.restaurantId != restaurantId) return false;
          final fini = const {StatutCourse.livree, StatutCourse.annulee, StatutCourse.nonRemise}.contains(c.statut);
          return enCours == null || enCours != fini;
          // Comme le service Livraisons : le téléphone du client n'est montré qu'une fois la course acceptée.
        })
        .map((c) => c.avec(sansTelephoneClient: c.statut == StatutCourse.proposee))
        .toList();
  });

  @override
  Future<Gains> lireMesGains({required String du, required String au}) => _attendre(() {
    _cloreEcheances();
    final payees = _coursesPayees(du, au).where((c) => c.livreurId == _moi.id);
    final parResto = <String, GainsRestaurant>{};
    for (final c in payees) {
      final g = parResto[c.restaurantId];
      parResto[c.restaurantId] = GainsRestaurant(
        restaurantId: c.restaurantId,
        restaurantNom: c.restaurantNom,
        courses: (g?.courses ?? 0) + 1,
        gains: (g?.gains ?? 0) + (c.fraisLivraison ?? 0),
        especesARemettre: (g?.especesARemettre ?? 0) + _aRemettre(c),
      );
    }
    int verses(bool Function(StatutVersement) si) =>
        payees.fold(0, (s, c) => s + (c.gain != null && si(c.gain!.versement) ? c.gain!.aVerser : 0));
    return Gains(
      total: parResto.values.fold(0, (s, g) => s + g.gains),
      especesEncaissees: payees.fold(0, (s, c) => s + _especes(c)),
      especesARemettre: payees.fold(0, (s, c) => s + _aRemettre(c)),
      verse: verses((s) => s == StatutVersement.verse),
      enAttente: verses((s) => s != StatutVersement.verse && s != StatutVersement.annule),
      parRestaurant: parResto.values.toList(),
    );
  });

  @override
  Future<List<Livreur>> listerLivreursRestaurant(String restaurantId) =>
      _attendre(() => _livreurs.values.where((l) => l.restaurants.any((r) => r.restaurantId == restaurantId)).toList());

  @override
  Future<Livreur> ajouterLivreurRestaurant(String restaurantId, {required String nom, required String telephone}) =>
      _attendre(() {
        final l = Livreur(
          id: _uuid.v4(),
          nom: nom,
          telephone: telephone,
          type: TypeLivreur.restaurant,
          statut: StatutLivreur.valide,
          disponible: true,
          restaurants: [RestaurantDuLivreur(restaurantId: restaurantId, restaurantNom: _resto(restaurantId).nom)],
        );
        return _livreurs[l.id] = l;
      });

  @override
  Future<List<Collaboration>> listerCollaborationsRestaurant(String restaurantId, {StatutCollaboration? statut}) =>
      _attendre(
        () => _collaborations.values
            .where((c) => c.restaurantId == restaurantId && (statut == null || c.statut == statut))
            .toList(),
      );

  @override
  Future<Collaboration> changerStatutCollaboration(
    String collaborationId,
    StatutCollaboration statut, {
    String? motif,
  }) => _attendre(() {
    final c = _collaborations[collaborationId] ?? (throw const ErreurApi('COLLABORATION_INTROUVABLE', statutHttp: 404));
    final lv = _livreurs[c.livreurId];
    if (statut == StatutCollaboration.acceptee &&
        lv != null &&
        !lv.restaurants.any((r) => r.restaurantId == c.restaurantId)) {
      _livreurs[lv.id] = Livreur(
        id: lv.id,
        nom: lv.nom,
        type: lv.type,
        statut: lv.statut,
        disponible: lv.disponible,
        telephone: lv.telephone,
        moyen: lv.moyen,
        dossier: lv.dossier,
        restaurants: [
          ...lv.restaurants,
          RestaurantDuLivreur(restaurantId: c.restaurantId, restaurantNom: c.restaurantNom),
        ],
      );
    }
    if (statut == StatutCollaboration.acceptee || statut == StatutCollaboration.refusee) {
      final ok = statut == StatutCollaboration.acceptee;
      _notifier(
        c.livreurId,
        'collaboration_decidee',
        fr: (
          ok ? 'Collaboration acceptée' : 'Collaboration refusée',
          '${c.restaurantNom} : votre demande de collaboration est ${ok ? 'acceptée' : 'refusée'}.',
        ),
        en: (
          ok ? 'Partnership accepted' : 'Partnership declined',
          '${c.restaurantNom}: your partnership request was ${ok ? 'accepted' : 'declined'}.',
        ),
        lien: '/collaborations/${c.id}',
      );
    }
    return _collaborations[c.id] = Collaboration(
      id: c.id,
      livreurId: c.livreurId,
      livreurNom: c.livreurNom,
      restaurantId: c.restaurantId,
      restaurantNom: c.restaurantNom,
      statut: statut,
      message: c.message,
      creeLe: c.creeLe,
    );
  });

  /// Course d'une commande en livraison, créée à la première lecture (code de remise à 4 chiffres).
  Course _courseDe(Commande c) => _courses.values.firstWhere(
    (k) => k.commandeId == c.id,
    orElse: () {
      final k = Course(
        id: _uuid.v4(),
        commandeId: c.id,
        numeroCommande: c.numero,
        restaurantId: c.restaurantId,
        restaurantNom: c.restaurantNom,
        statut: StatutCourse.aAttribuer,
        adresse: c.livraison?.adresse,
        quartier: c.livraison?.quartier,
        indications: c.livraison?.indications,
        telephoneClient: c.livraison?.telephone,
        position: c.livraison?.position,
        aEncaisser: c.modePaiement == ModePaiement.especes ? c.total : 0,
        fraisLivraison: c.fraisLivraison,
        preteVers: c.preteVers,
        platPret: _platPret(c),
        articles: [for (final x in c.lignes) ArticleCourse(nom: x.nom, quantite: x.quantite)],
        codeRemise: (1000 + c.numero.hashCode.abs() % 9000).toString(),
        essaisCodeRestants: 5,
      );
      return _courses[k.id] = k;
    },
  );

  Course _course(String id) => _courses[id] ?? (throw const ErreurApi('COURSE_INTROUVABLE', statutHttp: 404));

  Course _majCourse(
    Course k, {
    StatutCourse? statut,
    String? livreurId,
    int? essais,
    PositionLivreur? positionLivreur,
    Probleme? probleme,
    GainCourse? gain,
  }) {
    final historique = statut == null
        ? null
        : [...k.historique, EtapeCourse(statut: statut, le: DateTime.now().toUtc())];
    // Course refusée par le livreur : elle redevient à attribuer, sans livreur.
    if (statut == StatutCourse.aAttribuer) {
      return _courses[k.id] = Course(
        id: k.id,
        commandeId: k.commandeId,
        numeroCommande: k.numeroCommande,
        restaurantId: k.restaurantId,
        restaurantNom: k.restaurantNom,
        statut: statut!,
        adresse: k.adresse,
        quartier: k.quartier,
        indications: k.indications,
        telephoneClient: k.telephoneClient,
        position: k.position,
        preteVers: k.preteVers,
        platPret: k.platPret,
        // Un nouveau livreur n'a pas encore reçu le plat.
        platRemisLe: statut == StatutCourse.aAttribuer || statut == StatutCourse.proposee ? null : k.platRemisLe,
        aEncaisser: k.aEncaisser,
        fraisLivraison: k.fraisLivraison,
        articles: k.articles,
        codeRemise: k.codeRemise,
        essaisCodeRestants: k.essaisCodeRestants,
        historique: historique!,
      );
    }
    return _courses[k.id] = k.avec(
      statut: statut,
      livreur: livreurId == null ? null : _livreurs[livreurId],
      positionLivreur: positionLivreur,
      // Comme le service Livraisons : effacée dès que la course n'est plus en cours.
      sansPositionLivreur: !const {StatutCourse.acceptee, StatutCourse.recuperee}.contains(statut ?? k.statut),
      essaisCodeRestants: essais,
      probleme: probleme,
      gain: gain,
      historique: historique,
    );
  }

  /// Gain d'une course finie, comme le service Livraisons : gardé sur les espèces, sinon versé par la
  /// plateforme (tout de suite après la remise, 7 jours après une course non remise).
  GainCourse _gain(Course k, {required bool remise, bool encaisse = false}) {
    final frais = k.fraisLivraison ?? 0;
    final especes = (k.aEncaisser ?? 0) > 0 && (remise || encaisse) ? frais : 0;
    final aVerser = frais - especes;
    return GainCourse(
      especes: especes,
      aVerser: aVerser,
      versement: aVerser == 0
          ? StatutVersement.aucun
          : remise
          ? StatutVersement.verse
          : StatutVersement.retenu,
    );
  }

  @override
  Future<Course> lireCourseCommande(String commandeId) => _attendre(() {
    final c = _commande(commandeId);
    if (c.mode != ModeCommande.livraison) throw const ErreurApi('COURSE_INTROUVABLE', statutHttp: 404);
    _cloreEcheances();
    final k = _courseDe(c);
    if (c.statut == StatutCommande.enRoute && k.livreurId == null) return _courseEnRoute(c, k);
    // Commande du client de démo, dont seul le statut avance : la course la suit.
    return c.statut == StatutCommande.livree && k.livreurId == null ? k.avec(statut: StatutCourse.livree) : k;
  });

  /// Nombre de pas de suivi que dure le trajet simulé, pour voir le livreur avancer sur la carte.
  static const pasTrajet = 5;

  /// Commande du client de démo en route : le livreur avance en ligne droite du restaurant vers le client.
  Course _courseEnRoute(Commande c, Course k) {
    final depart = _restaurants[c.restaurantId]?.position;
    final arrivee = c.livraison?.position ?? positionQuartierDemo[c.livraison?.quartier];
    final l = _livreurs[livreurDemo]!;
    final maintenant = DateTime.now().toUtc();
    final duree = pasSuivi.inMilliseconds * pasTrajet;
    final f = duree == 0 ? 1.0 : (maintenant.difference(c.historique.last.le).inMilliseconds / duree).clamp(0.0, 1.0);
    return k.avec(
      statut: StatutCourse.recuperee,
      livreur: l,
      position: arrivee,
      positionLivreur: depart == null || arrivee == null
          ? null
          : PositionLivreur(
              depart.lat + (arrivee.lat - depart.lat) * f,
              depart.lng + (arrivee.lng - depart.lng) * f,
              maintenant,
            ),
    );
  }

  @override
  Future<Course> attribuerCourse(String courseId, String livreurId) => _attendre(() {
    final l = _livreur(livreurId);
    if (!l.disponible) throw const ErreurApi('LIVREUR_INDISPONIBLE', statutHttp: 409);
    final k = _course(courseId);
    _notifier(
      l.id,
      'course_proposee',
      fr: ('Nouvelle course', '${k.restaurantNom} : une livraison vous est proposée.'),
      en: ('New delivery', '${k.restaurantNom}: a delivery is offered to you.'),
      lien: '/commandes/${k.commandeId}/course',
    );
    return _majCourse(k, statut: StatutCourse.proposee, livreurId: l.id);
  });

  @override
  Future<Course> confirmerRemiseLivreur(String courseId) => _attendre(() {
    final k = _course(courseId);
    if ((k.statut != StatutCourse.acceptee && k.statut != StatutCourse.recuperee) || k.platPret == false) {
      throw const ErreurApi('TRANSITION_INTERDITE', statutHttp: 409);
    }
    if (k.platRemisLe != null) return k;
    if (k.statut == StatutCourse.acceptee) {
      _notifier(
        k.livreurId!,
        'plat_remis',
        fr: (
          'Confirmez le plat',
          '${k.restaurantNom} : le restaurant indique vous avoir remis le plat. Confirmez que vous l’avez.',
        ),
        en: (
          'Confirm the meal',
          '${k.restaurantNom}: the restaurant says it handed you the meal. Confirm that you have it.',
        ),
        lien: '/commandes/${k.commandeId}/course',
      );
    }
    return _courses[k.id] = k.avec(platRemisLe: DateTime.now().toUtc());
  });

  @override
  Future<Course> changerStatutCourse(
    String courseId,
    StatutCourse statut, {
    String? codeRemise,
    int? especesEncaissees,
  }) => _attendre(() {
    final k = _course(courseId);
    if (statut == StatutCourse.recuperee && k.platPret == false) {
      throw const ErreurApi('TRANSITION_INTERDITE', statutHttp: 409);
    }
    if (statut == StatutCourse.livree) {
      final essais = k.essaisCodeRestants ?? 5;
      if (essais <= 0) throw const ErreurApi('TROP_D_ESSAIS_CODE', statutHttp: 429);
      if (codeRemise != k.codeRemise) {
        _majCourse(k, essais: essais - 1);
        throw const ErreurApi('CODE_REMISE_INVALIDE', statutHttp: 422);
      }
    }
    if (statut == StatutCourse.aAttribuer && k.livreurId == _moi.id) {
      _notifier(
        _proprietaire(k.restaurantId),
        'course_refusee',
        fr: ('Livreur indisponible', 'Le livreur a renoncé à la course. Choisissez un autre livreur.'),
        en: ('Rider unavailable', 'The rider gave up the delivery. Please choose another rider.'),
        lien: '/commandes/${k.commandeId}',
      );
    }
    final attente = k.probleme?.statut == StatutProbleme.attente;
    final gain = statut == StatutCourse.livree ? _gain(k, remise: true) : null;
    final n = _majCourse(
      k,
      statut: statut,
      gain: gain,
      probleme: statut == StatutCourse.livree && attente ? k.probleme!.avec(statut: StatutProbleme.resolu) : null,
    );
    if (gain != null && gain.versement == StatutVersement.verse && k.livreurId != null) {
      _notifier(
        k.livreurId!,
        'gain_verse',
        fr: ('Gain versé', '${gain.aVerser} FCFA envoyés sur votre compte Mobile Money.'),
        en: ('Earnings paid', '${gain.aVerser} FCFA sent to your Mobile Money account.'),
        lien: '/commandes/${k.commandeId}/course',
      );
    }
    // La commande suit sa course : récupérée = en route, livrée = livrée.
    final c = _commandes[k.commandeId];
    if (c != null && !c.statut.estFinal) {
      if (statut == StatutCourse.recuperee) _avecStatut(c, StatutCommande.enRoute);
      if (statut == StatutCourse.livree) {
        _avecStatut(
          c,
          StatutCommande.livree,
          paiement: c.modePaiement == ModePaiement.especes ? StatutPaiementCommande.reussi : null,
        );
        if (k.livreurId == livreurDemo) _compterALHeure();
      }
    }
    return n;
  });

  @override
  Future<void> envoyerPositionCourse(String courseId, Position position) => _attendre(() {
    final k = _course(courseId);
    if (k.statut != StatutCourse.acceptee && k.statut != StatutCourse.recuperee) {
      throw const ErreurApi('TRANSITION_INTERDITE', statutHttp: 409);
    }
    _majCourse(k, positionLivreur: PositionLivreur(position.lat, position.lng, DateTime.now().toUtc()));
  });

  @override
  Future<Course> reinitialiserCodeRemise(String courseId) => _attendre(() => _majCourse(_course(courseId), essais: 5));

  // ------------------------------------------ problèmes et réclamations

  /// Ferme la course et sa commande sans remise ; [encaisse] : le client a payé en espèces.
  Course _nonRemise(Course k, {bool encaisse = false}) {
    final c = _commandes[k.commandeId];
    if (c != null && !c.statut.estFinal) {
      _avecStatut(c, StatutCommande.nonRemise, paiement: encaisse ? StatutPaiementCommande.reussi : null);
    }
    if (encaisse) _encaissees.add(k.id);
    return _majCourse(
      k,
      statut: StatutCourse.nonRemise,
      gain: _gain(k, remise: false, encaisse: encaisse),
      probleme: k.probleme!.avec(statut: StatutProbleme.clos),
    );
  }

  /// Comme le service Livraisons : sans code à l'échéance, la course se ferme seule.
  void _cloreEcheances() {
    final maintenant = DateTime.now();
    for (final k in _courses.values.toList()) {
      final p = k.probleme;
      if (p?.statut == StatutProbleme.attente && !maintenant.isBefore(p!.echeance)) _nonRemise(k);
    }
  }

  /// Le contrôle de distance reste au serveur : la démo se joue aussi loin de Dschang.
  @override
  Future<Course> signalerProblemeCourse(
    String courseId, {
    required TypeProbleme type,
    required String photoUrl,
    required Position position,
    int? especesEncaissees,
  }) => _attendre(() {
    _cloreEcheances();
    final k = _course(courseId);
    if (k.statut != StatutCourse.recuperee) throw const ErreurApi('TRANSITION_INTERDITE', statutHttp: 409);
    final immediat = type == TypeProbleme.repasPris;
    if (k.probleme != null && !immediat) throw const ErreurApi('PROBLEME_DEJA_SIGNALE', statutHttp: 409);
    final maintenant = DateTime.now().toUtc();
    final n = _majCourse(
      k,
      probleme: Probleme(
        type: type,
        statut: StatutProbleme.attente,
        signaleLe: maintenant,
        echeance: maintenant.add(immediat ? Duration.zero : delaiProbleme),
        distanceMetres: k.position == null
            ? null
            : const Distance()
                  .distance(LatLng(position.lat, position.lng), LatLng(k.position!.lat, k.position!.lng))
                  .round(),
        photoUrl: photoUrl,
      ),
    );
    return immediat ? _nonRemise(n, encaisse: (especesEncaissees ?? 0) > 0) : n;
  });

  @override
  Future<Reclamation> reclamerCommande(
    String commandeId, {
    required MotifReclamation motif,
    String? description,
    String? photoUrl,
  }) => _attendre(() {
    final k = _courseDe(_commande(commandeId));
    if (k.reclamation != null) throw const ErreurApi('RECLAMATION_EXISTANTE', statutHttp: 409);
    final r = Reclamation(
      id: _uuid.v4(),
      courseId: k.id,
      motif: motif,
      statut: StatutReclamation.ouverte,
      creeLe: DateTime.now().toUtc(),
      description: description,
      photoUrl: photoUrl,
    );
    _courses[k.id] = k.avec(reclamation: r);
    return r;
  });

  /// Livraisons non remises retenues contre un client.
  int _signalements(String clientId) => _courses.values
      .where(
        (k) =>
            k.statut == StatutCourse.nonRemise &&
            k.probleme?.statut != StatutProbleme.annule &&
            _commandes[k.commandeId]?.clientId == clientId,
      )
      .length;

  int _nonRemises(String? livreurId) =>
      _courses.values.where((k) => k.livreurId == livreurId && k.statut == StatutCourse.nonRemise).length;

  ReclamationAdmin _pourAdmin(Course k) {
    final c = _commande(k.commandeId);
    return ReclamationAdmin(
      reclamation: k.reclamation!,
      course: c.statut == StatutCommande.livree ? k.avec(statut: StatutCourse.livree) : k,
      modePaiement: c.modePaiement,
      signalementsClient: _signalements(c.clientId),
      nonRemisesLivreur: _nonRemises(k.livreurId),
    );
  }

  @override
  Future<List<ReclamationAdmin>> listerReclamationsAdmin({StatutReclamation? statut}) => _attendre(
    () =>
        _courses.values
            .where((k) => k.reclamation != null && (statut == null || k.reclamation!.statut == statut))
            .map(_pourAdmin)
            .toList()
          ..sort((a, b) => b.reclamation.creeLe.compareTo(a.reclamation.creeLe)),
  );

  @override
  Future<ReclamationAdmin> trancherReclamation(
    String reclamationId, {
    required bool acceptee,
    String? reponse,
    bool rembourser = false,
    bool retirerGain = false,
  }) => _attendre(() {
    final k = _courses.values.firstWhere(
      (k) => k.reclamation?.id == reclamationId,
      orElse: () => throw const ErreurApi('RECLAMATION_INTROUVABLE', statutHttp: 404),
    );
    final r = k.reclamation!;
    if (r.statut != StatutReclamation.ouverte) throw const ErreurApi('TRANSITION_INTERDITE', statutHttp: 409);
    final c = _commande(k.commandeId);
    if (rembourser) _avecStatut(c, c.statut, paiement: StatutPaiementCommande.rembourse);
    return _pourAdmin(
      _courses[k.id] = k.avec(
        probleme: acceptee && k.statut == StatutCourse.nonRemise
            ? k.probleme?.avec(statut: StatutProbleme.annule)
            : null,
        gain: retirerGain && k.gain?.versement == StatutVersement.retenu
            ? GainCourse(especes: k.gain!.especes, aVerser: k.gain!.aVerser, versement: StatutVersement.annule)
            : null,
        reclamation: Reclamation(
          id: r.id,
          courseId: r.courseId,
          motif: r.motif,
          statut: acceptee ? StatutReclamation.acceptee : StatutReclamation.refusee,
          creeLe: r.creeLe,
          description: r.description,
          photoUrl: r.photoUrl,
          reponse: reponse,
          remboursee: rembourser,
          gainRetire: retirerGain,
          trancheeLe: DateTime.now().toUtc(),
        ),
      ),
    );
  });

  /// Courses terminées et payées au livreur entre deux dates.
  Iterable<Course> _coursesPayees(String du, String au) => _courses.values.where((c) {
    if (c.statut != StatutCourse.livree && c.statut != StatutCourse.nonRemise) return false;
    if (c.reclamation?.gainRetire ?? false) return false;
    final j = jourDe(c.historique.isEmpty ? DateTime.now() : c.historique.last.le);
    return j.compareTo(du) >= 0 && j.compareTo(au) <= 0;
  });

  int _especes(Course c) => c.statut == StatutCourse.livree || _encaissees.contains(c.id) ? c.aEncaisser ?? 0 : 0;

  /// Part de ces espèces due au restaurant.
  int _aRemettre(Course c) => max(0, _especes(c) - (c.gain?.especes ?? 0));

  @override
  Future<GainsLivreurs> lireGainsLivreursRestaurant(String restaurantId, {required String du, required String au}) =>
      _attendre(() {
        final par = <String, GainsLivreur>{};
        for (final c in _coursesPayees(du, au)) {
          final id = c.livreurId;
          if (id == null || c.restaurantId != restaurantId) continue;
          final g = par[id];
          par[id] = GainsLivreur(
            livreurId: id,
            livreurNom: c.livreurNom,
            livreurTelephone: c.livreurTelephone,
            courses: (g?.courses ?? 0) + 1,
            nonRemises: (g?.nonRemises ?? 0) + (c.statut == StatutCourse.nonRemise ? 1 : 0),
            gains: (g?.gains ?? 0) + (c.fraisLivraison ?? 0),
            especesEncaissees: (g?.especesEncaissees ?? 0) + _especes(c),
            especesARemettre: (g?.especesARemettre ?? 0) + _aRemettre(c),
          );
        }
        final l = par.values.toList()..sort((a, b) => b.gains.compareTo(a.gains));
        return GainsLivreurs(total: l.fold(0, (s, g) => s + g.gains), parLivreur: l);
      });

  @override
  Stream<Course> suivreCourse(String courseId) => Stream.fromFuture(_attendre(() => _course(courseId)));

  // --------------------------------- grands retards : bons, avertissements, primes

  static const _bonDemo = 'b1000000-0000-4000-8000-000000000001';

  /// Bons du client de démo, puis la commande qui a utilisé chacun.
  late final _bons = <String, Bon>{
    _bonDemo: Bon(
      id: _bonDemo,
      montant: 200,
      statut: StatutBon.disponible,
      commandeId: _bonDemo,
      restaurantNom: _restaurants[restaurantDemo]!.nom,
      expireLe: DateTime.now().toUtc().add(const Duration(days: 60)),
    ),
  };
  final _bonsUtilises = <String, String>{};

  /// Livraisons à l'heure de Paul (livreur de démo) : la prochaine lui donne une prime.
  int _aLHeure = 19;
  final _primes = <Prime>[];
  late final _avertissements = <String, Avertissement>{
    for (final a in [
      Avertissement(
        id: 'b2000000-0000-4000-8000-000000000001',
        commandeId: 'f0000000-0000-4000-8000-000000000001',
        minutes: 34,
        statut: StatutAvertissement.actif,
        contestable: true,
        creeLe: DateTime.now().toUtc().subtract(const Duration(days: 2)),
        livreurId: livreurDemo,
        livreurNom: 'Paul T.',
      ),
      Avertissement(
        id: 'b2000000-0000-4000-8000-000000000002',
        commandeId: 'f0000000-0000-4000-8000-000000000002',
        minutes: 41,
        statut: StatutAvertissement.conteste,
        motif: MotifExcuse.pluie,
        description: 'Route de Foréké inondée',
        creeLe: DateTime.now().toUtc().subtract(const Duration(days: 1)),
        livreurId: 'd0000000-0000-4000-8000-000000000002',
        livreurNom: 'Junior K.',
      ),
    ])
      a.id: a,
  };

  void _rendreBon(String commandeId) {
    final id = _bonsUtilises.remove(commandeId);
    if (id != null) _bons[id] = _bons[id]!.avec(StatutBon.disponible);
  }

  void _compterALHeure() {
    if (++_aLHeure < 20) return;
    _aLHeure = 0;
    _primes.insert(
      0,
      Prime(id: _uuid.v4(), montant: 500, livraisons: 20, statut: StatutPrime.enCours, creeLe: DateTime.now().toUtc()),
    );
    _notifier(
      livreurDemo,
      'prime_gagnee',
      fr: ('Prime de 500 FCFA', 'Bravo, 20 livraisons à l’heure ! La prime arrive sur votre Mobile Money.'),
      en: ('500 FCFA bonus', 'Well done, 20 deliveries on time! The bonus is on its way to your Mobile Money.'),
      lien: '/livreurs/moi/ponctualite',
    );
  }

  int _avertissementsActifs(String livreurId) =>
      _avertissements.values.where((a) => a.livreurId == livreurId && a.statut == StatutAvertissement.actif).length;

  @override
  Future<List<Bon>> listerMesBons() =>
      _attendre(() => _moi.id == _idDemo(Role.client) ? _bons.values.toList() : const <Bon>[]);

  @override
  Future<Ponctualite> lirePonctualite() => _attendre(() {
    final paul = _moi.id == livreurDemo;
    return Ponctualite(
      aLHeure: paul ? _aLHeure : 0,
      objectif: 20,
      montantPrime: 500,
      primes: paul ? List.of(_primes) : const [],
      avertissements: _avertissements.values.where((a) => a.livreurId == _moi.id).toList(),
      avertissementsActifs: _avertissementsActifs(_moi.id),
      seuilSuspension: 3,
      coursesParJour: _avertissementsActifs(_moi.id) >= 2 ? 3 : null,
    );
  });

  @override
  Future<Avertissement> expliquerRetard(String avertissementId, {required MotifExcuse motif, String? description}) =>
      _attendre(() {
        final a = _avertissements[avertissementId];
        if (a == null || a.livreurId != _moi.id) {
          throw const ErreurApi('AVERTISSEMENT_INTROUVABLE', statutHttp: 404);
        }
        if (!a.contestable) throw const ErreurApi('AVERTISSEMENT_FERME', statutHttp: 409);
        _notifier(
          _idDemo(Role.admin),
          'raison_a_examiner',
          fr: ('Retard à examiner', 'Un livreur explique son retard.'),
          en: ('Delay to review', 'A courier explained a delay.'),
          lien: '/avertissements',
        );
        return _avertissements[a.id] = a.avec(
          statut: StatutAvertissement.conteste,
          motif: motif,
          description: description,
        );
      });

  @override
  Future<List<Avertissement>> listerAvertissementsAdmin({bool contestes = false}) => _attendre(
    () => _avertissements.values.where((a) => !contestes || a.statut == StatutAvertissement.conteste).toList(),
  );

  @override
  Future<Avertissement> trancherAvertissement(String avertissementId, {required bool annuler}) => _attendre(() {
    final a = _avertissements[avertissementId];
    if (a == null) throw const ErreurApi('AVERTISSEMENT_INTROUVABLE', statutHttp: 404);
    if (a.statut != StatutAvertissement.conteste) throw const ErreurApi('AVERTISSEMENT_FERME', statutHttp: 409);
    _notifier(
      a.livreurId,
      'raison_tranchee',
      fr: annuler
          ? ('Réponse sur votre retard', 'Votre raison est acceptée : l’avertissement est annulé.')
          : ('Réponse sur votre retard', 'Votre raison n’a pas été acceptée : l’avertissement reste.'),
      en: annuler
          ? ('Reply about your delay', 'Your reason was accepted: the warning is cancelled.')
          : ('Reply about your delay', 'Your reason was not accepted: the warning stays.'),
      lien: '/livreurs/moi/ponctualite',
    );
    return _avertissements[a.id] = a.avec(statut: annuler ? StatutAvertissement.annule : StatutAvertissement.actif);
  });

  // ------------------------------------------- données de démo des pros

  /// Livreur de la session de démo (Paul T.), même identifiant que [sessionDemo].
  static const livreurDemo = 'c0000000-0000-4000-8000-000000000003';

  void _amorcerPro() {
    const mama = restaurantDemo;
    const menoua = 'a1b2c3d4-0000-4000-8000-000000000002';
    const saveurs = 'a1b2c3d4-0000-4000-8000-000000000003';
    final maintenant = DateTime.now().toUtc();

    // Livreurs : Paul (indépendant, partenaire de Mama Ngo et du Menoua), Junior (salarié de Mama Ngo),
    // Boris (demande de collaboration), Sandrine et Hervé (en attente de validation par l'admin).
    RestaurantDuLivreur rd(String id) => RestaurantDuLivreur(restaurantId: id, restaurantNom: _restaurants[id]!.nom);
    for (final l in [
      Livreur(
        id: livreurDemo,
        nom: 'Paul T.',
        telephone: '+237690123441',
        type: TypeLivreur.independant,
        statut: StatutLivreur.valide,
        disponible: true,
        moyen: 'moto',
        restaurants: [rd(mama), rd(menoua)],
        dossier: const DossierLivreur(
          mobileMoney: CompteMobileMoney(operateur: OperateurMobileMoney.mtn, numero: '+237690123441'),
        ),
        avertissements: 1,
      ),
      Livreur(
        id: 'd0000000-0000-4000-8000-000000000002',
        nom: 'Junior K.',
        telephone: '+237699112233',
        type: TypeLivreur.restaurant,
        statut: StatutLivreur.valide,
        disponible: true,
        moyen: 'moto',
        restaurants: [rd(mama)],
      ),
      const Livreur(
        id: 'd0000000-0000-4000-8000-000000000003',
        nom: 'Boris M.',
        telephone: '+237655443322',
        type: TypeLivreur.independant,
        statut: StatutLivreur.valide,
        disponible: false,
        moyen: 'velo',
      ),
      const Livreur(
        id: 'd0000000-0000-4000-8000-000000000004',
        nom: 'Sandrine N.',
        telephone: '+237677889900',
        type: TypeLivreur.independant,
        statut: StatutLivreur.enAttente,
        disponible: false,
        moyen: 'velo',
      ),
      const Livreur(
        id: 'd0000000-0000-4000-8000-000000000005',
        nom: 'Hervé D.',
        telephone: '+237670001122',
        type: TypeLivreur.independant,
        statut: StatutLivreur.enAttente,
        disponible: false,
        moyen: 'moto',
      ),
    ]) {
      _livreurs[l.id] = l;
    }
    _collaborations['e0000000-0000-4000-8000-000000000001'] = Collaboration(
      id: 'e0000000-0000-4000-8000-000000000001',
      livreurId: 'd0000000-0000-4000-8000-000000000003',
      livreurNom: 'Boris M.',
      restaurantId: mama,
      restaurantNom: _restaurants[mama]!.nom,
      statut: StatutCollaboration.demandee,
      message: 'Je livre à vélo autour du campus, le soir.',
      creeLe: maintenant.subtract(const Duration(hours: 3)),
    );

    // Commandes passées par d'autres clients (pas celui de la démo client).
    var n = 0;
    Commande cmd(
      String rid,
      List<(int, int)> lignes, // (index du plat dans la carte, quantité)
      ModeCommande mode,
      ModePaiement paiement,
      StatutCommande statut,
      Duration ilYA, {
      String quartier = 'foreke',
    }) {
      final r = _restaurants[rid]!;
      final lc = [
        for (final (i, q) in lignes)
          LigneCommande(platId: r.carte[i].id, nom: r.carte[i].nom, prixUnitaire: r.carte[i].prix, quantite: q),
      ];
      final st = lc.fold(0, (s, l) => s + l.total);
      final frais = mode == ModeCommande.livraison ? r.services.fraisLivraison : 0;
      final le = maintenant.subtract(ilYA);
      // Commande du jour en cours : préparée depuis quelques minutes, plat prêt dans 8 minutes.
      final active = !statut.estFinal && statut != StatutCommande.recue
          ? maintenant.add(Duration(minutes: statut == StatutCommande.prete ? 0 : 8))
          : null;
      final route = mode == ModeCommande.livraison ? minutesTrajet(r.position, positionQuartierDemo[quartier]) : null;
      final arrivee = active?.add(Duration(minutes: (route ?? 0) + margeEstimationMinutes));
      final payee = statut.estFinal && statut != StatutCommande.refusee && statut != StatutCommande.annulee;
      final c = Commande(
        id: 'f0000000-0000-4000-8000-${(++n).toString().padLeft(12, '0')}',
        numero: 'DR-${n.toString().padLeft(4, '0')}',
        restaurantId: rid,
        restaurantNom: r.nom,
        clientId: 'c0000000-0000-4000-8000-0000000000${(10 + n % 5)}',
        mode: mode,
        modePaiement: paiement,
        statutPaiement: paiement == ModePaiement.mobileMoney || payee
            ? StatutPaiementCommande.reussi
            : StatutPaiementCommande.aEncaisser,
        statut: statut,
        lignes: lc,
        sousTotal: st,
        fraisLivraison: frais,
        total: st + frais,
        livraison: mode == ModeCommande.livraison
            ? AdresseLivraison(
                quartier: quartier,
                adresse: const {
                  'foreke': 'Foréké, près de la pharmacie',
                  'centre': 'Centre, rue du marché A',
                  'universite': 'Université, mini-cité Les Palmiers',
                  'ngui': 'Ngui, derrière l\'église',
                }[quartier]!,
                telephone: '+2376901234${(10 + n % 80)}',
                position: positionQuartierDemo[quartier],
                indications: n.isEven ? 'Portail bleu' : null,
              )
            : null,
        creeLe: le,
        trajetMinutes: route,
        preparationMinutes: active == null ? null : 20,
        preteVers: active,
        promiseLe: arrivee,
        arriveeVers: arrivee,
        annulableLe: statut == StatutCommande.acceptee ? active!.add(const Duration(minutes: 20)) : null,
        historique: [
          EtapeCommande(statut: StatutCommande.recue, le: le),
          if (statut != StatutCommande.recue) EtapeCommande(statut: statut, le: le.add(const Duration(minutes: 20))),
        ],
      );
      return _commandes[c.id] = c;
    }

    // Historique des 7 derniers jours, pour les ventes et le tableau de bord.
    final restos = [mama, mama, menoua, mama, saveurs, menoua, mama];
    final quartiersLivraison = ['foreke', 'centre', 'universite', 'ngui'];
    final passees = <Commande>[];
    for (var j = 6; j >= 1; j--) {
      for (var k = 0; k < 3 + (j * 5) % 4; k++) {
        final rid = restos[(j + k) % restos.length];
        final carte = _restaurants[rid]!.carte;
        final mode = ModeCommande.values[(j + k) % 3];
        passees.add(
          cmd(
            rid,
            [((j + k) % carte.where((p) => p.disponible).length, 1 + (k % 2)), if (k.isEven) (carte.length - 1, 1)],
            mode,
            k % 3 == 0 ? ModePaiement.especes : ModePaiement.mobileMoney,
            k == 3
                ? StatutCommande.annulee
                : mode == ModeCommande.livraison
                ? StatutCommande.livree
                : StatutCommande.servie,
            Duration(days: j, hours: k * 2 + 1),
            quartier: quartiersLivraison[(j + k) % 4],
          ),
        );
      }
    }

    // Commandes du jour de Mama Ngo, une par état.
    cmd(
      mama,
      [(0, 2), (4, 1)],
      ModeCommande.livraison,
      ModePaiement.mobileMoney,
      StatutCommande.recue,
      const Duration(seconds: 30),
    );
    cmd(mama, [(1, 1)], ModeCommande.emporter, ModePaiement.especes, StatutCommande.recue, const Duration(minutes: 2));
    cmd(
      mama,
      [(2, 2), (5, 2)],
      ModeCommande.surPlace,
      ModePaiement.especes,
      StatutCommande.enPreparation,
      const Duration(minutes: 14),
    );
    cmd(
      mama,
      [(0, 1)],
      ModeCommande.livraison,
      ModePaiement.especes,
      StatutCommande.acceptee,
      const Duration(minutes: 9),
      quartier: 'universite',
    );
    cmd(
      mama,
      [(1, 2), (4, 2)],
      ModeCommande.livraison,
      ModePaiement.especes,
      StatutCommande.prete,
      const Duration(minutes: 31),
      quartier: 'centre',
    );
    cmd(
      mama,
      [(2, 1)],
      ModeCommande.emporter,
      ModePaiement.mobileMoney,
      StatutCommande.servie,
      const Duration(hours: 2),
    );

    // Course proposée à Paul par le Menoua (commande prête), et ses courses déjà livrées.
    final proposee = cmd(
      menoua,
      [(1, 3), (4, 1)],
      ModeCommande.livraison,
      ModePaiement.especes,
      StatutCommande.prete,
      const Duration(minutes: 25),
      quartier: 'ngui',
    );
    final kp = _courseDe(proposee);
    _courses[kp.id] = _majCourse(
      kp.avec(position: positionQuartierDemo['ngui']),
      statut: StatutCourse.proposee,
      livreurId: livreurDemo,
    );
    for (final c in passees.where((c) => c.mode == ModeCommande.livraison && c.statut == StatutCommande.livree)) {
      if (c.restaurantId != mama && c.restaurantId != menoua) continue;
      final k = _courseDe(c);
      final l = _livreurs[livreurDemo]!;
      _courses[k.id] = Course(
        id: k.id,
        commandeId: k.commandeId,
        numeroCommande: k.numeroCommande,
        restaurantId: k.restaurantId,
        restaurantNom: k.restaurantNom,
        statut: StatutCourse.livree,
        livreurId: l.id,
        livreurNom: l.nom,
        livreurTelephone: l.telephone,
        adresse: k.adresse,
        quartier: k.quartier,
        indications: k.indications,
        telephoneClient: k.telephoneClient,
        position: k.position,
        aEncaisser: k.aEncaisser,
        fraisLivraison: k.fraisLivraison,
        articles: k.articles,
        gain: _gain(k, remise: true),
        codeRemise: k.codeRemise,
        essaisCodeRestants: 5,
        historique: [
          EtapeCourse(statut: StatutCourse.acceptee, le: c.creeLe.add(const Duration(minutes: 15))),
          EtapeCourse(statut: StatutCourse.recuperee, le: c.creeLe.add(const Duration(minutes: 25))),
          EtapeCourse(statut: StatutCourse.livree, le: c.creeLe.add(const Duration(minutes: 40))),
        ],
      );
    }

    // Une livraison de Junior non remise, contestée par le client : à trancher par l'admin.
    final contestee = cmd(
      mama,
      [(0, 1), (4, 1)],
      ModeCommande.livraison,
      ModePaiement.mobileMoney,
      StatutCommande.nonRemise,
      const Duration(hours: 5),
      quartier: 'universite',
    );
    final fin = contestee.creeLe.add(const Duration(minutes: 55));
    final kc = _courseDe(contestee);
    _courses[kc.id] = kc.avec(
      statut: StatutCourse.nonRemise,
      livreur: _livreurs['d0000000-0000-4000-8000-000000000002'],
      gain: _gain(kc, remise: false),
      probleme: Probleme(
        type: TypeProbleme.clientAbsent,
        statut: StatutProbleme.clos,
        signaleLe: fin.subtract(const Duration(minutes: 10)),
        echeance: fin,
        distanceMetres: 35,
      ),
      reclamation: Reclamation(
        id: 'e3000000-0000-4000-8000-000000000001',
        courseId: kc.id,
        motif: MotifReclamation.signalementInjuste,
        statut: StatutReclamation.ouverte,
        creeLe: fin.add(const Duration(minutes: 12)),
        description: "J'étais devant le portail, le livreur n'a pas appelé.",
      ),
      historique: [EtapeCourse(statut: StatutCourse.nonRemise, le: fin)],
    );

    // Réservations chez Mama Ngo (aujourd'hui et demain).
    final aujourdhui = jourDe(maintenant);
    final demain = jourDe(maintenant.add(const Duration(days: 1)));
    for (final (i, date, heure, pers, nom, statut, note) in [
      (1, aujourdhui, '12:00', 4, 'Rodrigue T.', StatutReservation.demandee, 'Une chaise bébé si possible'),
      (2, aujourdhui, '13:00', 2, 'Clarisse F.', StatutReservation.confirmee, null),
      (3, aujourdhui, '20:00', 6, 'Famille Tchinda', StatutReservation.demandee, 'Anniversaire'),
      (4, demain, '19:00', 3, 'Ange B.', StatutReservation.confirmee, null),
    ]) {
      final id = 'e1000000-0000-4000-8000-00000000000$i';
      _reservations[id] = Reservation(
        id: id,
        restaurantId: mama,
        restaurantNom: _restaurants[mama]!.nom,
        clientId: 'c0000000-0000-4000-8000-00000000002$i',
        clientNom: nom,
        clientTelephone: '+23769000002$i',
        date: date,
        heure: heure,
        personnes: pers,
        note: note,
        statut: statut,
        typeTable: i == 3 ? 'VIP' : 'Standard',
        prix: i == 3 ? 2000 : 500,
        commission: commissionReservation,
        statutPaiement: StatutPaiement.reussi,
        creeLe: maintenant.subtract(Duration(hours: i)),
      );
    }

    // Avis publiés (modérables par l'admin).
    for (final (i, rid, note, nom, texte) in [
      (1, mama, 5, 'Clarisse F.', 'Le meilleur ndolé de Dschang, livré chaud.'),
      (2, mama, 4, 'Rodrigue T.', 'Très bon, un peu d\'attente à midi.'),
      (3, menoua, 2, 'Anonyme 237', 'Poisson trop salé, livreur injoignable !!!'),
    ]) {
      final id = 'e2000000-0000-4000-8000-00000000000$i';
      _avis[id] = Avis(
        id: id,
        restaurantId: rid,
        clientId: 'c0000000-0000-4000-8000-00000000003$i',
        clientNom: nom,
        note: note,
        commentaire: texte,
        statut: StatutAvis.publie,
        creeLe: maintenant.subtract(Duration(days: i)),
      );
    }
    _amorcerCommentaires(maintenant);
  }

  void _amorcerCommentaires(DateTime maintenant) {
    const mama = restaurantDemo;
    const menoua = 'a1b2c3d4-0000-4000-8000-000000000002';
    String client(int i) => 'c0000000-0000-4000-8000-00000000003$i';
    // (numéro, restaurant, rang du plat ou -1 pour la livraison, réponse à, auteur, nom, texte, heures)
    for (final (i, rid, rang, parent, auteur, nom, texte, heures) in [
      (
        1,
        mama,
        0,
        0,
        client(1),
        'Clarisse F.',
        'Un vrai délice ! Les crevettes sont bien fraîches et la sauce est généreuse.',
        26,
      ),
      (2, mama, 0, 1, _idDemo(Role.restaurateur), 'Chez Mama Ngo', 'Merci Clarisse, à très vite !', 24),
      (3, mama, 0, 1, client(2), 'Rodrigue T.', 'Je confirme, goûtez aussi avec le miondo.', 20),
      (4, mama, -1, 0, client(2), 'Rodrigue T.', 'Livré en 25 minutes, repas encore chaud. Livreur très poli.', 30),
      (5, menoua, -1, 0, client(3), 'Anonyme 237', 'Appelez-moi au 6 99 00 00 00, je livre moins cher !!!', 8),
    ]) {
      final racine = parent == 0 ? null : _commentaires['e4000000-0000-4000-8000-00000000000$parent'];
      final plat = rang < 0 ? null : _restaurants[rid]!.carte[rang];
      final id = 'e4000000-0000-4000-8000-00000000000$i';
      _commentaires[id] = Commentaire(
        id: id,
        restaurantId: rid,
        cible: plat == null ? CibleCommentaire.livraison : CibleCommentaire.plat,
        platId: plat?.id,
        platNom: plat?.nom,
        parentId: racine?.id,
        auteurId: auteur,
        auteurNom: nom,
        parRestaurant: auteur == _idDemo(Role.restaurateur),
        texte: texte,
        creeLe: maintenant.subtract(Duration(hours: heures)),
      );
    }
    _jaimes['e4000000-0000-4000-8000-000000000001'] = {client(2), client(3), _idDemo(Role.restaurateur)};
    _contenusSignales['e4000000-0000-4000-8000-000000000005'] = {
      client(1): MotifSignalement.publicite,
      client(2): MotifSignalement.donneePersonnelle,
    };

    // Paul a déjà été noté sur une partie de ses courses ; il reste des livraisons à noter.
    final faites = _courses.values.where((k) => k.livreurId == livreurDemo && k.statut == StatutCourse.livree).toList();
    for (final (i, k) in faites.indexed) {
      if (i.isOdd) continue;
      _notesLivreurs[k.id] = NoteLivreur(
        id: _uuid.v4(),
        courseId: k.id,
        commandeId: k.commandeId,
        restaurantId: k.restaurantId,
        restaurantNom: k.restaurantNom,
        livreurId: livreurDemo,
        livreurNom: k.livreurNom,
        note: i == 2 ? 2 : 5,
        commentaire: i == 2 ? 'Arrivé en retard au restaurant.' : 'Ponctuel et soigneux.',
        creeLe: k.historique.last.le.add(const Duration(minutes: 20)),
      );
    }
  }

  @override
  Future<List<Livreur>> listerLivreursAdmin({StatutLivreur? statut}) => _attendre(
    () => _livreurs.values
        .where((l) => l.type == TypeLivreur.independant && (statut == null || l.statut == statut))
        .toList(),
  );

  @override
  Future<Livreur> deciderLivreur(String livreurId, StatutLivreur decision, {String? motif}) => _attendre(() {
    final l = _livreur(livreurId);
    final (fr, en) = switch (decision) {
      StatutLivreur.valide => (
        ('Profil validé', 'Votre profil livreur est validé. Vous pouvez recevoir des courses.'),
        ('Profile approved', 'Your rider profile is approved. You can now receive deliveries.'),
      ),
      StatutLivreur.suspendu => (
        ('Profil suspendu', 'Votre profil livreur est suspendu.'),
        ('Profile suspended', 'Your rider profile is suspended.'),
      ),
      _ => (
        ('Profil refusé', 'Votre profil livreur n’a pas été validé.'),
        ('Profile declined', 'Your rider profile was not approved.'),
      ),
    };
    _notifier(l.id, 'livreur_decide', fr: fr, en: en, lien: '/livreurs/${l.id}');
    return _livreurs[livreurId] = l.avec(statut: decision);
  });

  // ---------------------------------------------- notifications (sprint 2)

  @override
  Future<void> enregistrerAppareil(String jetonFcm, Plateforme plateforme) => _attendre(() {});

  @override
  Future<void> oublierAppareil(String jetonFcm) => _attendre(() {});

  @override
  Future<BoiteNotifications> listerMesNotifications({int page = 1, int taillePage = 20}) => _attendre(
    () => BoiteNotifications(
      page: _paginer(_notifications, page, taillePage),
      nonLues: _notifications.where((n) => !n.lue).length,
    ),
  );

  @override
  Future<void> marquerNotificationsLues({List<String>? ids}) => _attendre(() {
    for (var i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (ids == null || ids.contains(n.id)) {
        _notifications[i] = n.marqueeLue();
      }
    }
  });

  @override
  Future<String> publierAnnonce(CibleAnnonce cible, {required TexteBilingue titre, required TexteBilingue texte}) =>
      _attendre(() {
        final id = _uuid.v4();
        final destinataires = {
          for (final r in Role.values)
            if (cible == CibleAnnonce.tous || cible.valeur == r.valeur) _idDemo(r),
          if (cible == CibleAnnonce.tous && _utilisateur != null) _utilisateur!.id,
        };
        for (final d in destinataires) {
          _notifier(d, 'annonce', fr: (titre.fr, texte.fr), en: (titre.en, texte.en), lien: '/notifications');
        }
        return id;
      });

  // ------------------------------------------------------- avis (sprint 2)

  Avis _majAvis(Avis a, {StatutAvis? statut, ReponseAvis? reponse, List<MotifSignalement> signalements = const []}) =>
      _avis[a.id] = Avis(
        id: a.id,
        restaurantId: a.restaurantId,
        clientId: a.clientId,
        clientNom: a.clientNom,
        note: a.note,
        commentaire: a.commentaire,
        statut: statut ?? a.statut,
        reponse: reponse ?? a.reponse,
        signalements: signalements,
        creeLe: a.creeLe,
      );

  @override
  Future<PageAvis> listerAvis(String restaurantId, {int page = 1, int taillePage = 20}) => _attendre(() {
    final l = _avis.values.where((a) => a.restaurantId == restaurantId && a.statut == StatutAvis.publie).toList()
      ..sort((a, b) => b.creeLe.compareTo(a.creeLe));
    final moi = _utilisateur?.id;
    return PageAvis(
      page: _paginer(l, page, taillePage),
      noteMoyenne: l.isEmpty ? null : l.fold(0, (s, a) => s + a.note) / l.length,
      repartition: {for (var n = 1; n <= 5; n++) n: l.where((a) => a.note == n).length},
      monAvis: _avis.values.where((a) => a.restaurantId == restaurantId && a.clientId == moi).firstOrNull,
      peutNoter: moi != null && _commandeTerminee(moi, restaurantId, null, null) != null,
    );
  });

  @override
  Future<Avis> publierAvis(String restaurantId, {required int note, String? commentaire}) => _attendre(() {
    final u = _moi;
    if (_commandeTerminee(u.id, restaurantId, null, null) == null) {
      throw const ErreurApi('COMMANDE_REQUISE', statutHttp: 403);
    }
    final existant = _avis.values.where((a) => a.clientId == u.id && a.restaurantId == restaurantId).firstOrNull;
    final a = Avis(
      id: existant?.id ?? _uuid.v4(),
      restaurantId: restaurantId,
      clientId: u.id,
      clientNom: u.nom,
      note: note,
      commentaire: commentaire,
      statut: StatutAvis.publie,
      creeLe: DateTime.now().toUtc(),
    );
    _notifier(
      _proprietaire(restaurantId),
      'avis_publie',
      fr: ('Nouvel avis', 'Un client a laissé un avis $note/5.'),
      en: ('New review', 'A customer left a $note/5 review.'),
      lien: '/restaurants/$restaurantId/avis',
    );
    return _avis[a.id] = a;
  });

  @override
  Future<Avis> repondreAvis(String avisId, String texte) => _attendre(() {
    final a = _avis[avisId] ?? (throw const ErreurApi('AVIS_INTROUVABLE', statutHttp: 404));
    final nom = _restaurants[a.restaurantId]?.nom ?? '';
    _notifier(
      a.clientId,
      'avis_reponse',
      fr: ('Réponse à votre avis', '$nom : le restaurant a répondu à votre avis.'),
      en: ('Reply to your review', '$nom: the restaurant replied to your review.'),
      lien: '/restaurants/${a.restaurantId}/avis',
    );
    return _majAvis(
      a,
      reponse: ReponseAvis(texte: texte, le: DateTime.now().toUtc()),
    );
  });

  @override
  Future<List<Avis>> listerAvisAdmin({StatutAvis? statut, String? restaurantId, bool signales = false}) => _attendre(
    () => _avis.values
        .where(
          (a) =>
              (statut == null || a.statut == statut) &&
              (restaurantId == null || a.restaurantId == restaurantId) &&
              (!signales || _contenusSignales.containsKey(a.id)),
        )
        .map((a) => _majAvis(a, signalements: _motifsDe(a.id)))
        .toList(),
  );

  @override
  Future<Avis> modererAvis(String avisId, StatutAvis statut, {String? motif}) => _attendre(() {
    final a = _avis[avisId] ?? (throw const ErreurApi('AVIS_INTROUVABLE', statutHttp: 404));
    _clore(avisId, a.clientId, a.restaurantId, a.statut, statut, motif);
    return _majAvis(a, statut: statut);
  });

  // -------------------------------------- commentaires et signalements

  final _commentaires = <String, Commentaire>{};

  /// Personnes qui aiment un commentaire.
  final _jaimes = <String, Set<String>>{};

  /// Signalements à examiner : contenu → personne → motif.
  final _contenusSignales = <String, Map<String, MotifSignalement>>{};

  /// Notes des livreurs, par course.
  final _notesLivreurs = <String, NoteLivreur>{};

  List<MotifSignalement> _motifsDe(String id) => [...?_contenusSignales[id]?.values];

  /// Ferme les signalements ; prévient l'auteur si son contenu vient d'être retiré.
  void _clore(String id, String auteurId, String restaurantId, StatutAvis avant, StatutAvis apres, String? motif) {
    if (apres == StatutAvis.masque && motif == null) throw const ErreurApi('MOTIF_REQUIS', statutHttp: 400);
    _contenusSignales.remove(id);
    if (apres != StatutAvis.masque || avant == StatutAvis.masque) return;
    _notifier(
      auteurId,
      'contenu_retire',
      fr: ('Publication retirée', 'Un administrateur a retiré ce que vous avez écrit : $motif'),
      en: ('Post removed', 'An administrator removed what you wrote: $motif'),
      lien: '/restaurants/$restaurantId/avis',
    );
  }

  Commande? _commandeTerminee(String clientId, String restaurantId, CibleCommentaire? cible, String? platId) =>
      _commandes.values
          .where(
            (c) =>
                c.clientId == clientId &&
                c.restaurantId == restaurantId &&
                (c.statut == StatutCommande.livree ||
                    (c.statut == StatutCommande.servie && cible != CibleCommentaire.livraison)) &&
                (platId == null || c.lignes.any((x) => x.platId == platId)),
          )
          .firstOrNull;

  /// Prénom et initiale, comme le service Avis et rapports.
  String _nomAffiche(String nom) {
    final mots = nom.trim().split(RegExp(r'\s+'));
    return mots.length < 2 ? nom.trim() : '${mots.first} ${mots.last[0].toUpperCase()}.';
  }

  Commentaire _vue(Commentaire c) {
    final j = _jaimes[c.id] ?? const <String>{};
    final reponses = _commentaires.values.where((r) => r.parentId == c.id && r.statut == StatutAvis.publie).toList()
      ..sort((a, b) => a.creeLe.compareTo(b.creeLe));
    return c.avec(
      nombreJaime: j.length,
      jaime: j.contains(_utilisateur?.id),
      reponses: [for (final r in reponses) _vue(r)],
    );
  }

  Commentaire _commentairePublie(String id) {
    final c = _commentaires[id];
    if (c?.statut != StatutAvis.publie) throw const ErreurApi('COMMENTAIRE_INTROUVABLE', statutHttp: 404);
    return c!;
  }

  Commentaire _leMien(String id) {
    final c = _commentairePublie(id);
    if (c.auteurId != _moi.id) throw const ErreurApi('NON_AUTEUR', statutHttp: 403);
    return c;
  }

  @override
  Future<PageCommentaires> listerCommentaires(
    String restaurantId, {
    CibleCommentaire? cible,
    String? platId,
    int page = 1,
    int taillePage = 20,
  }) => _attendre(() {
    final l =
        _commentaires.values
            .where(
              (c) =>
                  c.restaurantId == restaurantId &&
                  c.parentId == null &&
                  c.statut == StatutAvis.publie &&
                  (cible == null || c.cible == cible) &&
                  (platId == null || c.platId == platId),
            )
            .map(_vue)
            .toList()
          ..sort((a, b) => b.creeLe.compareTo(a.creeLe));
    final moi = _utilisateur?.id;
    return PageCommentaires(
      page: _paginer(l, page, taillePage),
      peutCommenter:
          moi != null &&
          (platId != null || cible == CibleCommentaire.livraison) &&
          _commandeTerminee(moi, restaurantId, cible, platId) != null,
    );
  });

  @override
  Future<Commentaire> publierCommentaire(
    String restaurantId, {
    required String texte,
    CibleCommentaire? cible,
    String? platId,
    String? parentId,
  }) => _attendre(() {
    final u = _moi;
    final gere = _proprietaire(restaurantId) == u.id;
    final vise = parentId == null ? null : _commentairePublie(parentId);
    final racine = vise?.parentId == null ? vise : _commentairePublie(vise!.parentId!);
    String? platNom = racine?.platNom;
    if (racine == null) {
      if (gere) throw const ErreurApi('PROPRE_RESTAURANT', statutHttp: 403);
      final c = _commandeTerminee(u.id, restaurantId, cible, platId);
      if (c == null) throw const ErreurApi('COMMANDE_REQUISE', statutHttp: 403);
      platNom = c.lignes.where((x) => x.platId == platId).firstOrNull?.nom;
    }
    final c = Commentaire(
      id: _uuid.v4(),
      restaurantId: restaurantId,
      cible: racine?.cible ?? cible!,
      platId: racine?.platId ?? platId,
      platNom: platNom,
      parentId: racine?.id,
      auteurId: u.id,
      auteurNom: gere ? _restaurants[restaurantId]?.nom : _nomAffiche(u.nom),
      parRestaurant: gere,
      texte: texte,
      creeLe: DateTime.now().toUtc(),
    );
    final lien = '/restaurants/$restaurantId/avis';
    if (vise != null && vise.auteurId != u.id) {
      _notifier(
        vise.auteurId,
        'commentaire_reponse',
        fr: ('Réponse à votre commentaire', 'Quelqu’un a répondu à votre commentaire.'),
        en: ('Reply to your comment', 'Someone replied to your comment.'),
        lien: lien,
      );
    }
    if (!gere && vise?.auteurId != _proprietaire(restaurantId)) {
      _notifier(
        _proprietaire(restaurantId),
        'commentaire_nouveau',
        fr: ('Nouveau commentaire', 'Un client a commenté ${platNom ?? 'la livraison'}.'),
        en: ('New comment', 'A customer commented on ${platNom ?? 'the delivery'}.'),
        lien: lien,
      );
    }
    return _commentaires[c.id] = c;
  });

  @override
  Future<Commentaire> corrigerCommentaire(String commentaireId, String texte) =>
      _attendre(() => _vue(_commentaires[commentaireId] = _leMien(commentaireId).avec(texte: texte, modifie: true)));

  @override
  Future<void> supprimerCommentaire(String commentaireId) => _attendre(() {
    _commentaires.remove(_leMien(commentaireId).id);
  });

  @override
  Future<void> aimerCommentaire(String commentaireId) =>
      _attendre(() => (_jaimes[_commentairePublie(commentaireId).id] ??= {}).add(_moi.id));

  @override
  Future<void> nePlusAimerCommentaire(String commentaireId) =>
      _attendre(() => _jaimes[_commentairePublie(commentaireId).id]?.remove(_moi.id));

  @override
  Future<void> signalerContenu(TypeContenuAvis type, String contenuId, MotifSignalement motif) => _attendre(() {
    final moi = _moi.id;
    switch (type) {
      case TypeContenuAvis.avis:
        if (_avis[contenuId]?.statut != StatutAvis.publie) {
          throw const ErreurApi('AVIS_INTROUVABLE', statutHttp: 404);
        }
      case TypeContenuAvis.commentaire:
        _commentairePublie(contenuId);
      case TypeContenuAvis.noteLivreur:
        final n = _notesLivreurs.values.where((n) => n.id == contenuId).firstOrNull;
        if (n?.livreurId != moi) throw const ErreurApi('NOTE_INTROUVABLE', statutHttp: 404);
    }
    final deja = _contenusSignales.containsKey(contenuId);
    (_contenusSignales[contenuId] ??= {}).putIfAbsent(moi, () => motif);
    if (deja) return;
    _notifier(
      _idDemo(Role.admin),
      'contenu_signale',
      fr: ('Contenu signalé', 'Un contenu signalé attend votre décision.'),
      en: ('Reported content', 'Reported content is awaiting your decision.'),
      lien: '/admin/avis',
    );
  });

  @override
  Future<List<Commentaire>> listerCommentairesAdmin({StatutAvis? statut, bool signales = false}) => _attendre(
    () =>
        _commentaires.values
            .where((c) => (statut == null || c.statut == statut) && (!signales || _contenusSignales.containsKey(c.id)))
            .map((c) => c.avec(signalements: _motifsDe(c.id)))
            .toList()
          ..sort((a, b) => b.creeLe.compareTo(a.creeLe)),
  );

  @override
  Future<Commentaire> modererCommentaire(String commentaireId, StatutAvis statut, {String? motif}) => _attendre(() {
    final c = _commentaires[commentaireId] ?? (throw const ErreurApi('COMMENTAIRE_INTROUVABLE', statutHttp: 404));
    _clore(c.id, c.auteurId, c.restaurantId, c.statut, statut, motif);
    return _commentaires[c.id] = c.avec(statut: statut);
  });

  // ------------------------------------------------- étoiles des livreurs

  List<NoteLivreur> _notes(bool Function(NoteLivreur) garder) =>
      _notesLivreurs.values.where(garder).toList()..sort((a, b) => b.creeLe.compareTo(a.creeLe));

  NoteLivreur _copieNote(NoteLivreur n, {StatutAvis? statut, List<MotifSignalement> signalements = const []}) =>
      NoteLivreur(
        id: n.id,
        courseId: n.courseId,
        commandeId: n.commandeId,
        restaurantId: n.restaurantId,
        restaurantNom: n.restaurantNom,
        livreurId: n.livreurId,
        livreurNom: n.livreurNom,
        note: n.note,
        commentaire: n.commentaire,
        statut: statut ?? n.statut,
        creeLe: n.creeLe,
        signalements: signalements,
      );

  MoyenneLivreur? _moyenne(String livreurId) {
    final l = _notes((n) => n.livreurId == livreurId && n.statut == StatutAvis.publie);
    if (l.isEmpty) return null;
    return MoyenneLivreur(
      livreurId: livreurId,
      noteMoyenne: (l.fold(0, (s, n) => s + n.note) / l.length * 10).round() / 10,
      nombreNotes: l.length,
    );
  }

  @override
  Future<NoteLivreur> noterLivreur(String courseId, {required int note, String? commentaire}) => _attendre(() {
    final k = _courses[courseId] ?? (throw const ErreurApi('COURSE_INTROUVABLE', statutHttp: 404));
    if (_proprietaire(k.restaurantId) != _moi.id) throw const ErreurApi('NON_PROPRIETAIRE', statutHttp: 403);
    if (k.livreurId == null || !const {StatutCourse.livree, StatutCourse.nonRemise}.contains(k.statut)) {
      throw const ErreurApi('COURSE_NON_TERMINEE', statutHttp: 409);
    }
    final avant = _notesLivreurs[courseId];
    if (avant?.note != note) {
      _notifier(
        k.livreurId,
        'livreur_note',
        fr: ('Nouvelle note', '${k.restaurantNom} vous a donné $note étoile(s) sur 5.'),
        en: ('New rating', '${k.restaurantNom} gave you $note star(s) out of 5.'),
        lien: '/livreurs/${k.livreurId}',
      );
    }
    return _notesLivreurs[courseId] = NoteLivreur(
      id: avant?.id ?? _uuid.v4(),
      courseId: courseId,
      commandeId: k.commandeId,
      restaurantId: k.restaurantId,
      restaurantNom: k.restaurantNom,
      livreurId: k.livreurId!,
      livreurNom: k.livreurNom,
      note: note,
      commentaire: commentaire,
      statut: avant?.statut ?? StatutAvis.publie,
      creeLe: avant?.creeLe ?? DateTime.now().toUtc(),
    );
  });

  @override
  Future<MesNotes> lireMesNotes() => _attendre(() {
    final m = _moyenne(_moi.id);
    return MesNotes(
      noteMoyenne: m?.noteMoyenne,
      nombreNotes: m?.nombreNotes ?? 0,
      elements: _notes((n) => n.livreurId == _moi.id && n.statut == StatutAvis.publie),
    );
  });

  @override
  Future<List<MoyenneLivreur>> lireMoyennesLivreurs(List<String> ids) =>
      _attendre(() => [for (final id in ids) ?_moyenne(id)]);

  @override
  Future<List<NoteLivreur>> listerNotesLivreursRestaurant(String restaurantId) =>
      _attendre(() => _notes((n) => n.restaurantId == restaurantId));

  @override
  Future<List<NoteLivreur>> listerNotesLivreursAdmin({StatutAvis? statut, bool signales = false}) => _attendre(
    () => [
      for (final n in _notes(
        (n) => (statut == null || n.statut == statut) && (!signales || _contenusSignales.containsKey(n.id)),
      ))
        _copieNote(n, signalements: _motifsDe(n.id)),
    ],
  );

  @override
  Future<NoteLivreur> modererNoteLivreur(String noteId, StatutAvis statut, {String? motif}) => _attendre(() {
    final n =
        _notesLivreurs.values.where((n) => n.id == noteId).firstOrNull ??
        (throw const ErreurApi('NOTE_INTROUVABLE', statutHttp: 404));
    _clore(n.id, _proprietaire(n.restaurantId) ?? '', n.restaurantId, n.statut, statut, motif);
    return _notesLivreurs[n.courseId] = _copieNote(n, statut: statut);
  });

  // ----------------------------------------------- statistiques (sprint 2)

  Statistiques _stats(Iterable<Commande> commandes, String du, String au, {String? restaurantId}) {
    if (du.compareTo(au) > 0) throw const ErreurApi('PERIODE_INVALIDE', statutHttp: 400);
    bool dansPeriode(String j) => j.compareTo(du) >= 0 && j.compareTo(au) <= 0;
    final periode = commandes.where((c) => dansPeriode(jourDe(c.creeLe))).toList();
    final parStatut = <String, int>{};
    for (final c in periode) {
      parStatut[c.statut.valeur] = (parStatut[c.statut.valeur] ?? 0) + 1;
    }
    final l = periode.where((c) => c.statut != StatutCommande.annulee && c.statut != StatutCommande.refusee).toList();
    final parMode = <String, dynamic>{
      for (final m in ModeCommande.values)
        m.valeur: {
          'nombre': l.where((c) => c.mode == m).length,
          'montant': l.where((c) => c.mode == m).fold(0, (s, c) => s + c.total + c.reduction),
        },
    };
    final jours = <VentesJour>[];
    for (var d = DateTime.parse(du); jourDe(d).compareTo(au) <= 0; d = d.add(const Duration(days: 1))) {
      final j = jourDe(d);
      final cj = l.where((c) => jourDe(c.creeLe) == j);
      jours.add(
        VentesJour(date: j, commandes: cj.length, chiffreAffaires: cj.fold(0, (s, c) => s + c.total + c.reduction)),
      );
      if (jours.length > 62) break;
    }
    final ca = l.fold(0, (s, c) => s + c.total + c.reduction);
    final plats = <String, PlatVendu>{};
    for (final c in l) {
      for (final li in c.lignes) {
        final p = plats[li.platId];
        plats[li.platId] = PlatVendu(
          platId: li.platId,
          nom: li.nom,
          quantite: (p?.quantite ?? 0) + li.quantite,
          chiffreAffaires: (p?.chiffreAffaires ?? 0) + li.total,
        );
      }
    }
    int commission(Iterable<Commande> x) =>
        x.fold(0, (s, c) => s + (c.modePaiement == ModePaiement.especes ? 0 : c.sousTotal * 75 ~/ 1000));
    final remboursees = periode.where((c) => c.statutPaiement == StatutPaiementCommande.rembourse);
    // Annulée par le client avant acceptation : remboursée sans commission.
    final refusees = remboursees.where((c) => c.statut != StatutCommande.annulee);
    final commissions = commission(l) + commission(refusees);
    final resas = _reservations.values
        .where((r) => (restaurantId == null || r.restaurantId == restaurantId) && dansPeriode(r.date))
        .toList();
    final resasPayees = resas.where((r) => r.payee);
    final resasRemboursees = resas.where((r) => r.remboursee);
    final resasMontant = resasPayees.fold(0, (s, r) => s + r.prix);
    final resasCommissions = [...resasPayees, ...resasRemboursees].fold(0, (s, r) => s + r.commission);
    return Statistiques(
      commissions: commissions,
      commissionsRemboursements: commission(refusees),
      remboursements: remboursees.fold(0, (s, c) => s + c.total),
      bonsPlateforme: restaurantId == null ? l.fold(0, (s, c) => s + c.reduction) : 0,
      net: ca - commissions,
      du: du,
      au: au,
      commandes: l.length,
      chiffreAffaires: ca,
      panierMoyen: l.isEmpty ? 0 : ca ~/ l.length,
      commandesParStatut: parStatut,
      parMode: parMode,
      parJour: jours,
      platsLesPlusVendus: plats.values.toList()..sort((a, b) => b.quantite.compareTo(a.quantite)),
      reservations: resas.length,
      reservationsMontant: resasMontant,
      reservationsCommissions: resasCommissions,
      reservationsRemboursements: resasRemboursees.fold(0, (s, r) => s + r.prix),
      reservationsNet: resasMontant - resasCommissions,
    );
  }

  @override
  Future<Statistiques> lireStatistiquesRestaurant(String restaurantId, {required String du, required String au}) =>
      _attendre(
        () =>
            _stats(_commandes.values.where((c) => c.restaurantId == restaurantId), du, au, restaurantId: restaurantId),
      );

  @override
  Future<Statistiques> lireStatistiquesGlobales({required String du, required String au}) => _attendre(() {
    final s = _stats(_commandes.values, du, au);
    return Statistiques(
      du: s.du,
      au: s.au,
      commandes: s.commandes,
      chiffreAffaires: s.chiffreAffaires,
      panierMoyen: s.panierMoyen,
      commandesParStatut: s.commandesParStatut,
      parMode: s.parMode,
      parJour: s.parJour,
      platsLesPlusVendus: s.platsLesPlusVendus,
      reservations: s.reservations,
      restaurantsActifs: _valides.length,
      commissions: s.commissions,
      commissionsRemboursements: s.commissionsRemboursements,
      reservationsMontant: s.reservationsMontant,
      reservationsCommissions: s.reservationsCommissions,
      reservationsRemboursements: s.reservationsRemboursements,
      reservationsNet: s.reservationsNet,
      remboursements: s.remboursements,
      bonsPlateforme: s.bonsPlateforme,
      net: s.net,
    );
  });

  // Même mise en page que le service Avis et rapports, avec les chiffres de la démo.
  @override
  Future<Uint8List> telechargerRapportRestaurant(String restaurantId, {required String du, required String au}) async {
    final stats = await lireStatistiquesRestaurant(restaurantId, du: du, au: au);
    return genererRapportDemo(
      stats,
      restaurant: _resto(restaurantId),
      quartiers: quartiers,
      cuisines: cuisines,
      langue: _utilisateur?.langue ?? Langue.fr,
    );
  }

  @override
  Future<Uint8List> telechargerRapportGlobal({required String du, required String au}) async => genererRapportDemo(
    await lireStatistiquesGlobales(du: du, au: au),
    langue: _utilisateur?.langue ?? Langue.fr,
  );
}
