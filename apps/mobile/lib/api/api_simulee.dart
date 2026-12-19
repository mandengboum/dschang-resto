import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import 'api_dschang.dart';
import 'erreur_api.dart';
import 'modeles.dart';
import 'modeles_sprint2.dart';

const _uuid = Uuid();

/// Données de démonstration, utilisées tant que les services ne sont pas en ligne
/// (lancement sans `--dart-define=API_URL=...`). Même contrat que [ApiHttp].
class ApiSimulee implements ApiDschang {
  ApiSimulee({this.latence = const Duration(milliseconds: 350), this.pasSuivi = const Duration(seconds: 6)}) {
    _amorcer();
  }

  final Duration latence;

  /// Intervalle entre deux changements de statut simulés dans le suivi de commande.
  final Duration pasSuivi;

  Utilisateur? _utilisateur;
  final _restaurants = <String, Restaurant>{};
  final _commandes = <String, Commande>{};
  final _reservations = <String, Reservation>{};
  final _paiements = <String, Paiement>{};
  final _idempotence = <String, Object>{};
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

  static const cuisines = [
    Categorie(code: 'local', libelleFr: 'Local', libelleEn: 'Local'),
    Categorie(code: 'grillades', libelleFr: 'Grillades', libelleEn: 'Grills'),
    Categorie(code: 'poisson', libelleFr: 'Poisson', libelleEn: 'Fish'),
    Categorie(code: 'poulet', libelleFr: 'Poulet', libelleEn: 'Chicken'),
    Categorie(code: 'sauces', libelleFr: 'Sauces', libelleEn: 'Stews'),
  ];

  void _amorcer() {
    Plat p(String rid, String id, String nom, int prix, String cat, String desc, {bool dispo = true}) =>
        Plat(id: id, restaurantId: rid, nom: nom, prix: prix, disponible: dispo, categorie: cat, description: desc);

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
        quartier: 'foreke',
        cuisines: const ['local', 'sauces'],
        services: const Services(
          livraison: true,
          emporter: true,
          reservation: false,
          fraisLivraison: 500,
          zoneLivraison: ['foreke', 'centre', 'universite'],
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
          ),
          p(
            mama,
            'b0000000-0000-4000-8000-000000000102',
            'Achu sauce jaune',
            2000,
            'plat',
            'Taro pilé, sauce jaune, peau de bœuf',
          ),
          p(
            mama,
            'b0000000-0000-4000-8000-000000000103',
            'Eru et water fufu',
            2200,
            'plat',
            'Eru, waterleaf, viande fumée',
          ),
          p(
            mama,
            'b0000000-0000-4000-8000-000000000104',
            'Koki maïs',
            1000,
            'entree',
            'Koki de niébé, feuille de bananier',
            dispo: false,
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
        quartier: 'centre',
        cuisines: const ['grillades', 'poisson'],
        services: const Services(
          livraison: true,
          emporter: true,
          reservation: true,
          fraisLivraison: 700,
          zoneLivraison: ['centre', 'foreke', 'ngui'],
          placesParCreneau: 24,
          dureeCreneauMinutes: 60,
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
          ),
          p(
            menoua,
            'b0000000-0000-4000-8000-000000000202',
            'Soya de bœuf',
            1500,
            'grillades',
            'Brochettes épicées, oignons',
          ),
          p(
            menoua,
            'b0000000-0000-4000-8000-000000000203',
            'Poulet DG',
            5000,
            'plat',
            'Poulet, plantain, légumes sautés',
          ),
          p(menoua, 'b0000000-0000-4000-8000-000000000204', 'Ndolé viande', 3000, 'plat', 'Ndolé, bœuf, miondo'),
          p(menoua, 'b0000000-0000-4000-8000-000000000205', 'Eau minérale', 400, 'boisson', '1,5 L'),
        ],
      ),
    );

    const saveurs = 'a1b2c3d4-0000-4000-8000-000000000003';
    ajouter(
      Restaurant(
        id: saveurs,
        nom: 'Saveurs de la Menoua',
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
          p(saveurs, 'b0000000-0000-4000-8000-000000000301', 'Ndolé simple', 1500, 'plat', 'Ndolé, plantain ou riz'),
          p(
            saveurs,
            'b0000000-0000-4000-8000-000000000302',
            'Poulet pané',
            2000,
            'plat',
            'Poulet croustillant, frites de plantain',
          ),
          p(
            saveurs,
            'b0000000-0000-4000-8000-000000000303',
            'Omelette spaghetti',
            800,
            'plat',
            'Le classique du campus',
          ),
        ],
      ),
    );

    const grill = 'a1b2c3d4-0000-4000-8000-000000000004';
    ajouter(
      Restaurant(
        id: grill,
        nom: 'Tsinkop Braise',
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
          p(grill, 'b0000000-0000-4000-8000-000000000401', 'Poulet braisé', 3500, 'grillades', 'Demi-poulet, miondo'),
          p(
            grill,
            'b0000000-0000-4000-8000-000000000402',
            'Ndolé du dimanche',
            2500,
            'plat',
            'Ndolé, viande, crevettes',
          ),
        ],
      ),
    );

    ajouter(
      const Restaurant(
        id: 'a1b2c3d4-0000-4000-8000-000000000005',
        nom: 'Le Bon Coin de Ngui',
        quartier: 'ngui',
        cuisines: ['local'],
        services: Services(livraison: true, fraisLivraison: 500, zoneLivraison: ['ngui']),
        ouvertMaintenant: true,
        statut: StatutRestaurant.enAttente,
        adresse: 'Ngui, derrière l\'église',
      ),
    );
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
      Role.restaurateur: 'Mama Ngo',
      Role.livreur: 'Paul T.',
      Role.admin: 'Admin Dschang',
    };
    return _ouvrir(
      Utilisateur(
        id: 'c0000000-0000-4000-8000-00000000000${role.index + 1}',
        nom: noms[role]!,
        roles: [role],
        langue: Langue.fr,
        telephone: '+237690123441',
        email: '${role.valeur}@demo.cm',
      ),
    );
  }

  Role _roleDepuisEmail(String email) {
    final debut = email.split('@').first.toLowerCase();
    return Role.values.firstWhere((r) => r.valeur == debut, orElse: () => Role.client);
  }

  @override
  Future<void> demanderCodeSms(String telephone) => _attendre(() {});

  @override
  Future<Session> verifierCodeSms(String telephone, String code, {String? nom, Role? role}) => _attendre(() {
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
  }) => _attendre(
    () => _ouvrir(Utilisateur(id: _uuid.v4(), nom: nom, roles: [role ?? Role.client], langue: Langue.fr, email: email)),
  );

  @override
  Future<Session> connecter(String email, String motDePasse) => _attendre(() {
    if (motDePasse.length < 4) throw const ErreurApi('IDENTIFIANTS_INVALIDES', statutHttp: 401);
    return sessionDemo(_roleDepuisEmail(email));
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
  Future<Utilisateur> modifierProfil({String? nom, Langue? langue}) => _attendre(() {
    final u = _moi;
    return _utilisateur = Utilisateur(
      id: u.id,
      nom: nom ?? u.nom,
      roles: u.roles,
      langue: langue ?? u.langue,
      telephone: u.telephone,
      email: u.email,
    );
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
  Future<Categories> listerCategories() => _attendre(() => const Categories(quartiers: quartiers, cuisines: cuisines));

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
  Future<Restaurant> inscrireRestaurant(Json saisie) => throw UnimplementedError('Hors périmètre de la démo');

  @override
  Future<List<Restaurant>> listerMesRestaurants() =>
      _attendre(() => [_restaurants['a1b2c3d4-0000-4000-8000-000000000001']!]);

  @override
  Future<Restaurant> lireRestaurant(String restaurantId) => _attendre(() => _resto(restaurantId));

  @override
  Future<Restaurant> modifierRestaurant(String restaurantId, Json saisie) =>
      throw UnimplementedError('Hors périmètre de la démo');

  @override
  Future<Plat> creerPlat(String restaurantId, Json saisie) => throw UnimplementedError('Hors périmètre de la démo');

  @override
  Future<Plat> modifierPlat(String restaurantId, String platId, Json saisie) =>
      throw UnimplementedError('Hors périmètre de la démo');

  @override
  Future<void> supprimerPlat(String restaurantId, String platId) =>
      throw UnimplementedError('Hors périmètre de la démo');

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
      final frais = saisie.mode == ModeCommande.livraison ? r.services.fraisLivraison : 0;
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
        total: sousTotal + frais,
        livraison: saisie.livraison,
        creeLe: DateTime.now().toUtc(),
        historique: [EtapeCommande(statut: StatutCommande.recue, le: DateTime.now().toUtc())],
      );
      _commandes[c.id] = c;
      _fluxCommandes.add(c);
      return c;
    });
  });

  Commande _commande(String id) => _commandes[id] ?? (throw const ErreurApi('COMMANDE_INTROUVABLE', statutHttp: 404));

  Commande _avecStatut(Commande c, StatutCommande s, {StatutPaiementCommande? paiement, String? motif}) {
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
      creeLe: c.creeLe,
      historique: s == c.statut
          ? c.historique
          : [...c.historique, EtapeCommande(statut: s, le: DateTime.now().toUtc(), motif: motif)],
    );
    _commandes[n.id] = n;
    _fluxCommandes.add(n);
    return n;
  }

  @override
  Future<PageResultat<Commande>> listerMesCommandes({int page = 1, int taillePage = 20}) => _attendre(() {
    final l = _commandes.values.where((c) => c.clientId == _moi.id).toList()
      ..sort((a, b) => b.creeLe.compareTo(a.creeLe));
    return _paginer(l, page, taillePage);
  });

  @override
  Future<Commande> lireCommande(String commandeId) => _attendre(() => _commande(commandeId));

  @override
  Future<Commande> changerStatutCommande(String commandeId, StatutCommande statut, {String? motif}) => _attendre(() {
    final c = _commande(commandeId);
    if (c.statut.estFinal) throw const ErreurApi('TRANSITION_INTERDITE', statutHttp: 409);
    return _avecStatut(c, statut, motif: motif);
  });

  @override
  Future<List<Commande>> listerCommandesRestaurant(
    String restaurantId, {
    List<StatutCommande>? statuts,
    String? date,
  }) => _attendre(
    () => _commandes.values
        .where((c) => c.restaurantId == restaurantId && (statuts == null || statuts.contains(c.statut)))
        .toList(),
  );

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
        : c.mode == ModeCommande.emporter
        ? const [StatutCommande.acceptee, StatutCommande.enPreparation, StatutCommande.prete, StatutCommande.livree]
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
        minuteur = Timer.periodic(pasSuivi, (_) {
          final actuelle = _commandes[commandeId]!;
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

  @override
  Future<List<Creneau>> listerCreneaux(String restaurantId, {required String date, int personnes = 2}) => _attendre(() {
    final r = _resto(restaurantId);
    if (!r.services.reservation) throw const ErreurApi('RESERVATIONS_FERMEES', statutHttp: 409);
    final places = r.services.placesParCreneau ?? 0;
    // Un créneau complet (19:00) pour montrer l'état grisé de la maquette.
    return [
      Creneau(heure: '12:00', placesRestantes: places),
      Creneau(heure: '13:00', placesRestantes: places ~/ 2),
      const Creneau(heure: '19:00', placesRestantes: 0),
      const Creneau(heure: '20:00', placesRestantes: 6),
      Creneau(heure: '21:00', placesRestantes: places),
    ];
  });

  @override
  Future<Reservation> reserver(ReservationSaisie saisie, {required String cleIdempotence}) => _attendre(() {
    return _idem(cleIdempotence, () {
      final r = _resto(saisie.restaurantId);
      if (!r.services.reservation) throw const ErreurApi('RESERVATIONS_FERMEES', statutHttp: 409);
      if (saisie.heure == '19:00') throw const ErreurApi('CRENEAU_COMPLET', statutHttp: 409);
      final res = Reservation(
        id: _uuid.v4(),
        restaurantId: r.id,
        restaurantNom: r.nom,
        clientId: _moi.id,
        date: saisie.date,
        heure: saisie.heure,
        personnes: saisie.personnes,
        note: saisie.note,
        statut: StatutReservation.demandee,
        creeLe: DateTime.now().toUtc(),
      );
      _reservations[res.id] = res;
      // Le restaurant « confirme » la table au bout de quelques secondes.
      Timer(const Duration(seconds: 5), () {
        final r = _reservations[res.id];
        if (r != null && r.statut == StatutReservation.demandee) {
          _reservations[res.id] = Reservation(
            id: r.id,
            restaurantId: r.restaurantId,
            restaurantNom: r.restaurantNom,
            clientId: r.clientId,
            date: r.date,
            heure: r.heure,
            personnes: r.personnes,
            note: r.note,
            statut: StatutReservation.confirmee,
            creeLe: r.creeLe,
          );
        }
      });
      return res;
    });
  });

  @override
  Future<List<Reservation>> listerMesReservations() =>
      _attendre(() => _reservations.values.where((r) => r.clientId == _moi.id).toList());

  @override
  Future<Reservation> changerStatutReservation(String reservationId, StatutReservation statut) => _attendre(() {
    final r = _reservations[reservationId] ?? (throw const ErreurApi('RESERVATION_INTROUVABLE', statutHttp: 404));
    return _reservations[r.id] = Reservation(
      id: r.id,
      restaurantId: r.restaurantId,
      restaurantNom: r.restaurantNom,
      clientId: r.clientId,
      date: r.date,
      heure: r.heure,
      personnes: r.personnes,
      note: r.note,
      statut: statut,
      creeLe: r.creeLe,
    );
  });

  @override
  Future<List<Reservation>> listerReservationsRestaurant(String restaurantId, {String? date}) =>
      _attendre(() => _reservations.values.where((r) => r.restaurantId == restaurantId).toList());

  // ---------------------------------------------------------- paiements

  @override
  Future<Paiement> initierPaiement({
    required String commandeId,
    required Operateur operateur,
    required String telephone,
    required String cleIdempotence,
  }) => _attendre(() {
    return _idem(cleIdempotence, () {
      final c = _commande(commandeId);
      final p = Paiement(
        id: _uuid.v4(),
        commandeId: c.id,
        montant: c.total,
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
          montant: p.montant,
          operateur: p.operateur,
          statut: StatutPaiement.reussi,
          telephoneMasque: p.telephoneMasque,
        );
        final actuelle = _commandes[c.id];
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
      throw UnimplementedError('Écrans admin pas encore validés');

  // ------------------------------------------------- livraisons (sprint 2)

  final _livreurs = <String, Livreur>{};
  final _collaborations = <String, Collaboration>{};
  final _courses = <String, Course>{};
  final _notifications = <NotificationApp>[];
  final _avis = <String, Avis>{};

  Livreur _livreur(String id) => _livreurs[id] ?? (throw const ErreurApi('LIVREUR_INTROUVABLE', statutHttp: 404));

  @override
  Future<Livreur> inscrireLivreur(InscriptionLivreur saisie) => _attendre(() {
    final u = _moi;
    if (_livreurs.containsKey(u.id)) throw const ErreurApi('LIVREUR_DEJA_INSCRIT', statutHttp: 409);
    return _livreurs[u.id] = Livreur(
      id: u.id,
      nom: saisie.nom,
      telephone: saisie.telephone,
      type: TypeLivreur.independant,
      statut: StatutLivreur.enAttente,
      disponible: false,
      moyen: saisie.moyen?.valeur,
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
    return _collaborations[c.id] = c;
  });

  @override
  Future<List<Course>> listerMesCourses({String? restaurantId, bool? enCours}) => _attendre(
    () => _courses.values.where((c) {
      if (c.livreurId != _moi.id) return false;
      if (restaurantId != null && c.restaurantId != restaurantId) return false;
      final fini = c.statut == StatutCourse.livree || c.statut == StatutCourse.annulee;
      return enCours == null || enCours != fini;
    }).toList(),
  );

  @override
  Future<Gains> lireMesGains({required String du, required String au}) => _attendre(() {
    final livrees = _courses.values.where((c) => c.livreurId == _moi.id && c.statut == StatutCourse.livree);
    final parResto = <String, GainsRestaurant>{};
    for (final c in livrees) {
      final g = parResto[c.restaurantId];
      parResto[c.restaurantId] = GainsRestaurant(
        restaurantId: c.restaurantId,
        restaurantNom: c.restaurantNom,
        courses: (g?.courses ?? 0) + 1,
        gains: (g?.gains ?? 0) + (c.fraisLivraison ?? 0),
      );
    }
    return Gains(
      total: parResto.values.fold(0, (s, g) => s + g.gains),
      especesEncaissees: livrees.fold(0, (s, c) => s + (c.aEncaisser ?? 0)),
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
        aEncaisser: c.modePaiement == ModePaiement.especes ? c.total : 0,
        fraisLivraison: c.fraisLivraison,
        codeRemise: (1000 + c.numero.hashCode.abs() % 9000).toString(),
        essaisCodeRestants: 5,
      );
      return _courses[k.id] = k;
    },
  );

  Course _course(String id) => _courses[id] ?? (throw const ErreurApi('COURSE_INTROUVABLE', statutHttp: 404));

  Course _majCourse(Course k, {StatutCourse? statut, String? livreurId, int? essais}) {
    final l = livreurId == null ? null : _livreurs[livreurId];
    return _courses[k.id] = Course(
      id: k.id,
      commandeId: k.commandeId,
      numeroCommande: k.numeroCommande,
      restaurantId: k.restaurantId,
      restaurantNom: k.restaurantNom,
      statut: statut ?? k.statut,
      livreurId: livreurId ?? k.livreurId,
      livreurNom: l?.nom ?? k.livreurNom,
      livreurTelephone: l?.telephone ?? k.livreurTelephone,
      adresse: k.adresse,
      quartier: k.quartier,
      indications: k.indications,
      telephoneClient: k.telephoneClient,
      aEncaisser: k.aEncaisser,
      fraisLivraison: k.fraisLivraison,
      codeRemise: k.codeRemise,
      essaisCodeRestants: essais ?? k.essaisCodeRestants,
      historique: statut == null
          ? k.historique
          : [...k.historique, EtapeCourse(statut: statut, le: DateTime.now().toUtc())],
    );
  }

  @override
  Future<Course> lireCourseCommande(String commandeId) => _attendre(() {
    final c = _commande(commandeId);
    if (c.mode != ModeCommande.livraison) throw const ErreurApi('COURSE_INTROUVABLE', statutHttp: 404);
    return _courseDe(c);
  });

  @override
  Future<Course> attribuerCourse(String courseId, String livreurId) => _attendre(() {
    final l = _livreur(livreurId);
    if (!l.disponible) throw const ErreurApi('LIVREUR_INDISPONIBLE', statutHttp: 409);
    return _majCourse(_course(courseId), statut: StatutCourse.proposee, livreurId: l.id);
  });

  @override
  Future<Course> changerStatutCourse(
    String courseId,
    StatutCourse statut, {
    String? codeRemise,
    int? especesEncaissees,
  }) => _attendre(() {
    final k = _course(courseId);
    if (statut == StatutCourse.livree) {
      final essais = k.essaisCodeRestants ?? 5;
      if (essais <= 0) throw const ErreurApi('TROP_D_ESSAIS_CODE', statutHttp: 429);
      if (codeRemise != k.codeRemise) {
        _majCourse(k, essais: essais - 1);
        throw const ErreurApi('CODE_REMISE_INVALIDE', statutHttp: 422);
      }
    }
    return _majCourse(k, statut: statut);
  });

  @override
  Future<Course> reinitialiserCodeRemise(String courseId) => _attendre(() => _majCourse(_course(courseId), essais: 5));

  @override
  Stream<Course> suivreCourse(String courseId) => Stream.fromFuture(_attendre(() => _course(courseId)));

  @override
  Future<List<Livreur>> listerLivreursAdmin({StatutLivreur? statut}) => _attendre(
    () => _livreurs.values
        .where((l) => l.type == TypeLivreur.independant && (statut == null || l.statut == statut))
        .toList(),
  );

  @override
  Future<Livreur> deciderLivreur(String livreurId, StatutLivreur decision, {String? motif}) =>
      _attendre(() => _livreurs[livreurId] = _livreur(livreurId).avec(statut: decision));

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
        _notifications[i] = NotificationApp(
          id: n.id,
          type: n.type,
          titre: n.titre,
          texte: n.texte,
          lue: true,
          creeLe: n.creeLe,
          lien: n.lien,
        );
      }
    }
  });

  @override
  Future<String> publierAnnonce(CibleAnnonce cible, {required TexteBilingue titre, required TexteBilingue texte}) =>
      _attendre(() {
        final id = _uuid.v4();
        _notifications.insert(
          0,
          NotificationApp(
            id: id,
            type: 'annonce',
            titre: (_utilisateur?.langue ?? Langue.fr) == Langue.en ? titre.en : titre.fr,
            texte: (_utilisateur?.langue ?? Langue.fr) == Langue.en ? texte.en : texte.fr,
            lue: false,
            creeLe: DateTime.now().toUtc(),
          ),
        );
        return id;
      });

  // ------------------------------------------------------- avis (sprint 2)

  Avis _majAvis(Avis a, {StatutAvis? statut, ReponseAvis? reponse}) => _avis[a.id] = Avis(
    id: a.id,
    restaurantId: a.restaurantId,
    clientId: a.clientId,
    clientNom: a.clientNom,
    note: a.note,
    commentaire: a.commentaire,
    statut: statut ?? a.statut,
    reponse: reponse ?? a.reponse,
    creeLe: a.creeLe,
  );

  @override
  Future<PageAvis> listerAvis(String restaurantId, {int page = 1, int taillePage = 20}) => _attendre(() {
    final l = _avis.values.where((a) => a.restaurantId == restaurantId && a.statut == StatutAvis.publie).toList()
      ..sort((a, b) => b.creeLe.compareTo(a.creeLe));
    return PageAvis(
      page: _paginer(l, page, taillePage),
      noteMoyenne: l.isEmpty ? null : l.fold(0, (s, a) => s + a.note) / l.length,
      repartition: {for (var n = 1; n <= 5; n++) n: l.where((a) => a.note == n).length},
    );
  });

  @override
  Future<Avis> publierAvis(String restaurantId, {required int note, String? commentaire}) => _attendre(() {
    final u = _moi;
    final aCommande = _commandes.values.any(
      (c) =>
          c.clientId == u.id &&
          c.restaurantId == restaurantId &&
          (c.statut == StatutCommande.livree || c.statut == StatutCommande.servie),
    );
    if (!aCommande) throw const ErreurApi('COMMANDE_REQUISE', statutHttp: 403);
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
    return _avis[a.id] = a;
  });

  @override
  Future<Avis> repondreAvis(String avisId, String texte) => _attendre(() {
    final a = _avis[avisId] ?? (throw const ErreurApi('AVIS_INTROUVABLE', statutHttp: 404));
    return _majAvis(
      a,
      reponse: ReponseAvis(texte: texte, le: DateTime.now().toUtc()),
    );
  });

  @override
  Future<List<Avis>> listerAvisAdmin({StatutAvis? statut, String? restaurantId}) => _attendre(
    () => _avis.values
        .where(
          (a) => (statut == null || a.statut == statut) && (restaurantId == null || a.restaurantId == restaurantId),
        )
        .toList(),
  );

  @override
  Future<Avis> modererAvis(String avisId, StatutAvis statut, {String? motif}) => _attendre(() {
    final a = _avis[avisId] ?? (throw const ErreurApi('AVIS_INTROUVABLE', statutHttp: 404));
    return _majAvis(a, statut: statut);
  });

  // ----------------------------------------------- statistiques (sprint 2)

  Statistiques _stats(Iterable<Commande> commandes, String du, String au) {
    final l = commandes.where((c) => c.statut != StatutCommande.annulee && c.statut != StatutCommande.refusee).toList();
    final ca = l.fold(0, (s, c) => s + c.total);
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
    return Statistiques(
      du: du,
      au: au,
      commandes: l.length,
      chiffreAffaires: ca,
      panierMoyen: l.isEmpty ? 0 : ca ~/ l.length,
      platsLesPlusVendus: plats.values.toList()..sort((a, b) => b.quantite.compareTo(a.quantite)),
      reservations: _reservations.length,
    );
  }

  @override
  Future<Statistiques> lireStatistiquesRestaurant(String restaurantId, {required String du, required String au}) =>
      _attendre(() => _stats(_commandes.values.where((c) => c.restaurantId == restaurantId), du, au));

  @override
  Future<Statistiques> lireStatistiquesGlobales({required String du, required String au}) => _attendre(() {
    final s = _stats(_commandes.values, du, au);
    return Statistiques(
      du: s.du,
      au: s.au,
      commandes: s.commandes,
      chiffreAffaires: s.chiffreAffaires,
      panierMoyen: s.panierMoyen,
      platsLesPlusVendus: s.platsLesPlusVendus,
      reservations: s.reservations,
      restaurantsActifs: _valides.length,
      commissions: s.chiffreAffaires * 10 ~/ 100,
    );
  });

  /// PDF minimal d'une page (démo) : le vrai rapport vient du service Avis et rapports.
  Uint8List _pdfDemo(String titre) => Uint8List.fromList(
    latin1.encode(
      '%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n'
      '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 595 842]>>endobj\n%% $titre\ntrailer<</Root 1 0 R>>\n%%EOF\n',
    ),
  );

  @override
  Future<Uint8List> telechargerRapportRestaurant(String restaurantId, {required String du, required String au}) =>
      _attendre(() => _pdfDemo('Rapport ${_resto(restaurantId).nom} $du-$au'));

  @override
  Future<Uint8List> telechargerRapportGlobal({required String du, required String au}) =>
      _attendre(() => _pdfDemo('Rapport global $du-$au'));
}
