import 'dart:typed_data';

import 'modeles.dart';
import 'modeles_retard.dart';
import 'modeles_sprint2.dart';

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
  Future<Session> verifierCodeSms(String telephone, String code, {String? nom, Role? role, String? conditionsVersion});
  Future<Session> inscrire({
    required String email,
    required String motDePasse,
    required String nom,
    String? telephone,
    Role? role,
    String? conditionsVersion,
  });
  Future<Session> connecter(String email, String motDePasse);

  /// Code de connexion à 6 chiffres envoyé par e-mail (moyen principal, sauf pour l'admin).
  Future<void> demanderCodeEmail(String email);

  /// Vérifie le code ; crée le compte au premier passage (erreur NOM_REQUIS tant que [nom] manque, puis
  /// CONDITIONS_REQUISES tant que [conditionsVersion], la version acceptée, manque).
  Future<Session> verifierCodeEmail(
    String email,
    String code, {
    String? nom,
    String? telephone,
    Role? role,
    String? conditionsVersion,
  });

  /// « Continuer avec Google » : [idToken] est le jeton d'identité renvoyé par Google.
  Future<Session> connecterGoogle(String idToken, {Role? role, String? conditionsVersion});
  Future<Session> rafraichirSession(String jetonRafraichissement);
  Future<void> deconnecter(String jetonRafraichissement);
  Future<Utilisateur> lireProfil();
  Future<Utilisateur> modifierProfil({
    String? nom,
    Langue? langue,
    String? telephone,
    String? photoUrl,
    String? quartier,
    String? adresse,
  });

  /// Accepte les conditions en vigueur ; [conditionsVersion] est la version montrée à la personne.
  Future<Utilisateur> accepterConditions(String conditionsVersion);

  /// Change le mot de passe du compte connecté et ferme ses autres sessions ; la session renvoyée
  /// remplace celle de l'appareil. MOT_DE_PASSE_INCORRECT si [actuel] est faux.
  Future<Session> changerMotDePasse({required String actuel, required String nouveau});

  /// Supprime le compte connecté et ses données, sans retour possible. SUPPRESSION_IMPOSSIBLE tant
  /// qu'une commande ou une livraison est en cours, ou pour un compte administrateur.
  Future<void> supprimerMonCompte();

  /// Envoie une photo (JPEG, PNG ou WebP, 2 Mo max) ; renvoie l'adresse à mettre dans `photos`,
  /// `logoUrl` ou `photoUrl`. [privee] : pièce d'identité, visible du propriétaire et de l'admin.
  Future<String> envoyerImage(Uint8List octets, {required String type, bool privee = false});

  /// Octets d'une image privée de la plateforme (adresse renvoyée par [envoyerImage]).
  Future<Uint8List> lireImage(String url);

  /// Envoie la vidéo de présentation d'un restaurant (MP4, MOV ou WebM, 20 Mo max) ; renvoie
  /// l'adresse à mettre dans `videoUrl`. [onProgres] reçoit l'avancement, de 0 à 1.
  Future<String> envoyerVideo(Uint8List octets, {required String type, void Function(double)? onProgres});

  /// Devenir aussi restaurateur (ou client). Renvoie une session neuve qui porte le rôle.
  /// Livreur passe par [inscrireLivreur] ; admin ne s'obtient jamais soi-même.
  Future<Session> ajouterMonRole(Role role);

  // Restaurants
  Future<Categories> listerCategories();

  /// Ajoute un type de cuisine, ou renvoie celui qui porte déjà ce nom.
  Future<Categorie> ajouterCuisine(String libelle);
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
  Future<EtatEspeces> lireEtatEspeces();
  Future<List<Bon>> listerMesBons();
  Future<PageResultat<Commande>> listerMesCommandes({int page = 1, int taillePage = 20});
  Future<Commande> lireCommande(String commandeId);

  /// [preparationMinutes] : temps choisi par le restaurant, avec `acceptee`.
  Future<Commande> changerStatutCommande(
    String commandeId,
    StatutCommande statut, {
    String? motif,
    int? preparationMinutes,
  });
  Future<Commande> ajouterTempsPreparation(String commandeId, int minutes);
  Future<List<Commande>> listerCommandesRestaurant(String restaurantId, {List<StatutCommande>? statuts, String? date});

  /// Flux temps réel : chaque élément est la commande complète à jour.
  Stream<Commande> suivreCommandesRestaurant(String restaurantId);
  Stream<Commande> suivreCommande(String commandeId);

  // Réservations
  Future<List<Creneau>> listerCreneaux(String restaurantId, {required String date, int personnes = 2});
  Future<Reservation> reserver(ReservationSaisie saisie, {required String cleIdempotence});
  Future<List<Reservation>> listerMesReservations();
  Future<Reservation> changerStatutReservation(
    String reservationId,
    StatutReservation statut, {
    String? table,
    String? message,
  });
  Future<List<Reservation>> listerReservationsRestaurant(String restaurantId, {String? date});

  // Paiements : d'une commande ou d'une réservation, l'une des deux.
  Future<Paiement> initierPaiement({
    String? commandeId,
    String? reservationId,
    required Operateur operateur,
    required String telephone,
    required String cleIdempotence,
  });
  Future<Paiement> lirePaiement(String paiementId);

  // Admin
  Future<List<Restaurant>> listerRestaurantsAdmin({StatutRestaurant? statut});
  Future<Restaurant> deciderRestaurant(String restaurantId, StatutRestaurant decision, {String? motif});
  Future<PageResultat<UtilisateurAdmin>> listerUtilisateursAdmin({
    Role? role,
    StatutCompte? statut,
    String? q,
    int page = 1,
    int taillePage = 20,
  });

  /// La personne se connecte ensuite avec un code. [motDePasse] est requis pour le rôle admin.
  Future<UtilisateurAdmin> creerUtilisateurAdmin({
    required String nom,
    required List<Role> roles,
    required Langue langue,
    String? telephone,
    String? email,
    String? motDePasse,
  });

  /// Remplace ces quatre champs ; un contact nul est effacé (il en faut au moins un).
  Future<UtilisateurAdmin> modifierUtilisateurAdmin(
    String utilisateurId, {
    required String nom,
    required Langue langue,
    required String? telephone,
    required String? email,
  });

  /// Suppression définitive, avec les mêmes refus que [supprimerMonCompte].
  Future<void> supprimerUtilisateurAdmin(String utilisateurId);

  /// [motif] est requis pour une suspension.
  Future<UtilisateurAdmin> changerStatutUtilisateur(String utilisateurId, StatutCompte statut, {String? motif});

  /// Remplace les rôles d'un compte. Un admin ne peut pas se retirer son propre rôle admin.
  Future<UtilisateurAdmin> changerRolesUtilisateur(String utilisateurId, List<Role> roles);

  /// Dates AAAA-MM-JJ incluses, heure de Dschang.
  Future<PageResultat<Commande>> listerCommandesAdmin({
    List<StatutCommande>? statuts,
    String? restaurantId,
    String? du,
    String? au,
    int page = 1,
    int taillePage = 20,
  });

  // Livraisons (sprint 2) : livreurs, collaborations, courses
  Future<Livreur> inscrireLivreur(InscriptionLivreur saisie);
  Future<Livreur> lireMonProfilLivreur();

  /// Compléter son profil de livreur (photo, quartiers, dossier). [champs] suit le contrat.
  Future<Livreur> modifierMonProfilLivreur(Json champs);
  Future<Livreur> changerDisponibilite(bool disponible);
  Future<List<Collaboration>> listerMesCollaborations();
  Future<Collaboration> demanderCollaboration(String restaurantId, {String? message});
  Future<List<Course>> listerMesCourses({String? restaurantId, bool? enCours});
  Future<Gains> lireMesGains({required String du, required String au});
  Future<List<Livreur>> listerLivreursRestaurant(String restaurantId);
  Future<Livreur> ajouterLivreurRestaurant(String restaurantId, {required String nom, required String telephone});
  Future<List<Collaboration>> listerCollaborationsRestaurant(String restaurantId, {StatutCollaboration? statut});
  Future<Collaboration> changerStatutCollaboration(String collaborationId, StatutCollaboration statut, {String? motif});
  Future<Course> lireCourseCommande(String commandeId);
  Future<Course> attribuerCourse(String courseId, String livreurId);
  Future<Course> changerStatutCourse(
    String courseId,
    StatutCourse statut, {
    String? codeRemise,
    int? especesEncaissees,
  });

  /// Position GPS du livreur, envoyée pendant sa course ; le client la voit sur la carte du suivi.
  /// Restaurant : « plat remis au livreur ».
  Future<Course> confirmerRemiseLivreur(String courseId);
  Future<void> envoyerPositionCourse(String courseId, Position position);
  Future<Course> reinitialiserCodeRemise(String courseId);

  /// Livreur devant l'adresse, sans le code du client. [photoUrl] : image privée déjà envoyée.
  Future<Course> signalerProblemeCourse(
    String courseId, {
    required TypeProbleme type,
    required String photoUrl,
    required Position position,
    int? especesEncaissees,
  });

  /// Client : une réclamation par livraison, dans les 7 jours.
  Future<Reclamation> reclamerCommande(
    String commandeId, {
    required MotifReclamation motif,
    String? description,
    String? photoUrl,
  });
  Future<List<ReclamationAdmin>> listerReclamationsAdmin({StatutReclamation? statut});

  /// [rembourser] : Mobile Money seulement. [retirerGain] : le livreur n'est pas payé pour cette course.
  Future<ReclamationAdmin> trancherReclamation(
    String reclamationId, {
    required bool acceptee,
    String? reponse,
    bool rembourser = false,
    bool retirerGain = false,
  });

  /// Livreur : livraisons à l'heure, primes et avertissements pour grand retard.
  Future<Ponctualite> lirePonctualite();

  /// Livreur : une seule fois par avertissement. [description] requise pour [MotifExcuse.autre].
  Future<Avertissement> expliquerRetard(String avertissementId, {required MotifExcuse motif, String? description});
  Future<List<Avertissement>> listerAvertissementsAdmin({bool contestes = false});
  Future<Avertissement> trancherAvertissement(String avertissementId, {required bool annuler});

  /// Ce que le restaurant doit à ses livreurs, du et au inclus (AAAA-MM-JJ).
  Future<GainsLivreurs> lireGainsLivreursRestaurant(String restaurantId, {required String du, required String au});

  /// Flux temps réel de la course (événements `course`).
  Stream<Course> suivreCourse(String courseId);
  Future<List<Livreur>> listerLivreursAdmin({StatutLivreur? statut});
  Future<Livreur> deciderLivreur(String livreurId, StatutLivreur decision, {String? motif});

  // Notifications et annonces (sprint 2)
  Future<void> enregistrerAppareil(String jetonFcm, Plateforme plateforme);
  Future<void> oublierAppareil(String jetonFcm);
  Future<BoiteNotifications> listerMesNotifications({int page = 1, int taillePage = 20});

  /// Sans [ids], marque toutes les notifications comme lues.
  Future<void> marquerNotificationsLues({List<String>? ids});

  /// Renvoie l'identifiant de l'annonce.
  Future<String> publierAnnonce(CibleAnnonce cible, {required TexteBilingue titre, required TexteBilingue texte});

  // Avis (sprint 2)
  Future<PageAvis> listerAvis(String restaurantId, {int page = 1, int taillePage = 20});
  Future<Avis> publierAvis(String restaurantId, {required int note, String? commentaire});
  Future<Avis> repondreAvis(String avisId, String texte);
  Future<List<Avis>> listerAvisAdmin({StatutAvis? statut, String? restaurantId, bool signales = false});
  Future<Avis> modererAvis(String avisId, StatutAvis statut, {String? motif});

  // Commentaires des plats et de la livraison, signalements
  Future<PageCommentaires> listerCommentaires(
    String restaurantId, {
    CibleCommentaire? cible,
    String? platId,
    int page = 1,
    int taillePage = 20,
  });

  /// Nouveau commentaire ([cible], et [platId] pour un plat), ou réponse à [parentId].
  Future<Commentaire> publierCommentaire(
    String restaurantId, {
    required String texte,
    CibleCommentaire? cible,
    String? platId,
    String? parentId,
  });
  Future<Commentaire> corrigerCommentaire(String commentaireId, String texte);
  Future<void> supprimerCommentaire(String commentaireId);
  Future<void> aimerCommentaire(String commentaireId);
  Future<void> nePlusAimerCommentaire(String commentaireId);
  Future<void> signalerContenu(TypeContenuAvis type, String contenuId, MotifSignalement motif);
  Future<List<Commentaire>> listerCommentairesAdmin({StatutAvis? statut, bool signales = false});
  Future<Commentaire> modererCommentaire(String commentaireId, StatutAvis statut, {String? motif});

  // Étoiles données aux livreurs par les restaurants ; [commentaire] requis en dessous de 3
  Future<NoteLivreur> noterLivreur(String courseId, {required int note, String? commentaire});
  Future<MesNotes> lireMesNotes();
  Future<List<MoyenneLivreur>> lireMoyennesLivreurs(List<String> ids);
  Future<List<NoteLivreur>> listerNotesLivreursRestaurant(String restaurantId);
  Future<List<NoteLivreur>> listerNotesLivreursAdmin({StatutAvis? statut, bool signales = false});
  Future<NoteLivreur> modererNoteLivreur(String noteId, StatutAvis statut, {String? motif});

  // Statistiques et rapports (sprint 2) ; dates AAAA-MM-JJ, heure de Dschang
  Future<Statistiques> lireStatistiquesRestaurant(String restaurantId, {required String du, required String au});
  Future<Uint8List> telechargerRapportRestaurant(String restaurantId, {required String du, required String au});
  Future<Statistiques> lireStatistiquesGlobales({required String du, required String au});
  Future<Uint8List> telechargerRapportGlobal({required String du, required String au});
}
