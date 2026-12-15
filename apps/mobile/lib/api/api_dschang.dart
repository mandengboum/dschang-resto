import 'modeles.dart';

/// Contrat de la passerelle `/api/v1` vu par l'app.
///
/// Chaque méthode porte le nom exact de l'`operationId` de
/// packages/contracts/openapi/api-v1.yaml ; un test vérifie la correspondance.
/// Deux implémentations : [ApiHttp] (passerelle réelle) et [ApiSimulee] (données de démo).
///
/// Les écritures sensibles (commande, réservation, paiement) prennent une
/// `cleIdempotence` : un UUID généré une seule fois par l'appelant pour une action,
/// puis réutilisé tel quel à chaque renvoi après une coupure réseau.
abstract interface class ApiDschang {
  // Comptes
  Future<void> demanderCodeSms(String telephone);
  Future<Session> verifierCodeSms(String telephone, String code, {String? nom, Role? role});
  Future<Session> inscrire({
    required String email,
    required String motDePasse,
    required String nom,
    String? telephone,
    Role? role,
  });
  Future<Session> connecter(String email, String motDePasse);
  Future<Session> rafraichirSession(String jetonRafraichissement);
  Future<void> deconnecter(String jetonRafraichissement);
  Future<Utilisateur> lireProfil();
  Future<Utilisateur> modifierProfil({String? nom, Langue? langue});

  // Restaurants
  Future<Categories> listerCategories();
  Future<PageResultat<RestaurantResume>> listerRestaurants({
    String? quartier,
    String? cuisine,
    int? prixMax,
    bool? livraison,
    bool? ouvertMaintenant,
    int page = 1,
    int taillePage = 20,
  });
  Future<Restaurant> inscrireRestaurant(Json saisie);
  Future<List<Restaurant>> listerMesRestaurants();
  Future<Restaurant> lireRestaurant(String restaurantId);
  Future<Restaurant> modifierRestaurant(String restaurantId, Json saisie);
  Future<Plat> creerPlat(String restaurantId, Json saisie);
  Future<Plat> modifierPlat(String restaurantId, String platId, Json saisie);
  Future<void> supprimerPlat(String restaurantId, String platId);
  Future<PageResultat<ResultatPlat>> rechercherPlats(
    String q, {
    String? quartier,
    bool? livraison,
    int? prixMax,
    int page = 1,
    int taillePage = 20,
  });

  // Commandes
  Future<Commande> passerCommande(CommandeSaisie saisie, {required String cleIdempotence});
  Future<PageResultat<Commande>> listerMesCommandes({int page = 1, int taillePage = 20});
  Future<Commande> lireCommande(String commandeId);
  Future<Commande> changerStatutCommande(String commandeId, StatutCommande statut, {String? motif});
  Future<List<Commande>> listerCommandesRestaurant(String restaurantId, {List<StatutCommande>? statuts, String? date});

  /// Flux temps réel : chaque élément est la commande complète à jour.
  Stream<Commande> suivreCommandesRestaurant(String restaurantId);
  Stream<Commande> suivreCommande(String commandeId);

  // Réservations
  Future<List<Creneau>> listerCreneaux(String restaurantId, {required String date, int personnes = 2});
  Future<Reservation> reserver(ReservationSaisie saisie, {required String cleIdempotence});
  Future<List<Reservation>> listerMesReservations();
  Future<Reservation> changerStatutReservation(String reservationId, StatutReservation statut);
  Future<List<Reservation>> listerReservationsRestaurant(String restaurantId, {String? date});

  // Paiements
  Future<Paiement> initierPaiement({
    required String commandeId,
    required Operateur operateur,
    required String telephone,
    required String cleIdempotence,
  });
  Future<Paiement> lirePaiement(String paiementId);

  // Admin
  Future<List<Restaurant>> listerRestaurantsAdmin({StatutRestaurant? statut});
  Future<Restaurant> deciderRestaurant(String restaurantId, StatutRestaurant decision, {String? motif});
}
