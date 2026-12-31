import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('fr')];

  /// No description provided for @nomApp.
  ///
  /// In fr, this message translates to:
  /// **'Dschang Saveurs'**
  String get nomApp;

  /// No description provided for @connexionTitre.
  ///
  /// In fr, this message translates to:
  /// **'Connexion'**
  String get connexionTitre;

  /// No description provided for @connexionSousTitre.
  ///
  /// In fr, this message translates to:
  /// **'Commandez, réservez et gérez vos restaurants à Dschang.'**
  String get connexionSousTitre;

  /// No description provided for @champEmail.
  ///
  /// In fr, this message translates to:
  /// **'E-mail'**
  String get champEmail;

  /// No description provided for @champMotDePasse.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get champMotDePasse;

  /// No description provided for @actionSeConnecter.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get actionSeConnecter;

  /// No description provided for @actionSeDeconnecter.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get actionSeDeconnecter;

  /// No description provided for @roleClient.
  ///
  /// In fr, this message translates to:
  /// **'Client'**
  String get roleClient;

  /// No description provided for @roleRestaurateur.
  ///
  /// In fr, this message translates to:
  /// **'Restaurateur'**
  String get roleRestaurateur;

  /// No description provided for @roleLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Livreur'**
  String get roleLivreur;

  /// No description provided for @roleAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Administrateur'**
  String get roleAdmin;

  /// No description provided for @langue.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get langue;

  /// No description provided for @actionReessayer.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get actionReessayer;

  /// No description provided for @montantXaf.
  ///
  /// In fr, this message translates to:
  /// **'{montant} FCFA'**
  String montantXaf(String montant);

  /// No description provided for @erreurReseau.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion. Vérifiez votre réseau puis réessayez.'**
  String get erreurReseau;

  /// No description provided for @reveilServeur.
  ///
  /// In fr, this message translates to:
  /// **'Connexion au serveur en cours. Cela peut prendre 1 à 2 minutes.'**
  String get reveilServeur;

  /// No description provided for @erreurInconnue.
  ///
  /// In fr, this message translates to:
  /// **'Un problème est survenu. Réessayez dans un instant.'**
  String get erreurInconnue;

  /// No description provided for @erreurIdentifiants.
  ///
  /// In fr, this message translates to:
  /// **'E-mail ou mot de passe incorrect.'**
  String get erreurIdentifiants;

  /// No description provided for @erreurSessionExpiree.
  ///
  /// In fr, this message translates to:
  /// **'Votre session a expiré. Reconnectez-vous.'**
  String get erreurSessionExpiree;

  /// No description provided for @erreurAccesRefuse.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez pas accès à cette action.'**
  String get erreurAccesRefuse;

  /// No description provided for @erreurIntrouvable.
  ///
  /// In fr, this message translates to:
  /// **'Élément introuvable.'**
  String get erreurIntrouvable;

  /// No description provided for @erreurTropDeTentatives.
  ///
  /// In fr, this message translates to:
  /// **'Trop de tentatives. Patientez quelques minutes.'**
  String get erreurTropDeTentatives;

  /// No description provided for @erreurCodeInvalide.
  ///
  /// In fr, this message translates to:
  /// **'Code incorrect ou expiré.'**
  String get erreurCodeInvalide;

  /// No description provided for @erreurTransitionInterdite.
  ///
  /// In fr, this message translates to:
  /// **'Cette commande ne peut plus changer de statut ainsi.'**
  String get erreurTransitionInterdite;

  /// No description provided for @erreurPlatIndisponible.
  ///
  /// In fr, this message translates to:
  /// **'Un plat de votre panier n\'est plus disponible.'**
  String get erreurPlatIndisponible;

  /// No description provided for @erreurRestaurantFerme.
  ///
  /// In fr, this message translates to:
  /// **'Ce restaurant est fermé pour le moment.'**
  String get erreurRestaurantFerme;

  /// No description provided for @erreurHorsZone.
  ///
  /// In fr, this message translates to:
  /// **'Ce quartier n\'est pas desservi par le restaurant.'**
  String get erreurHorsZone;

  /// No description provided for @erreurPaiementEnAttente.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement n\'est pas encore confirmé.'**
  String get erreurPaiementEnAttente;

  /// No description provided for @erreurPaiementEchoue.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement a échoué. Réessayez.'**
  String get erreurPaiementEchoue;

  /// No description provided for @erreurCreneauComplet.
  ///
  /// In fr, this message translates to:
  /// **'Ce créneau est complet. Choisissez une autre heure.'**
  String get erreurCreneauComplet;

  /// No description provided for @erreurReservationsFermees.
  ///
  /// In fr, this message translates to:
  /// **'Ce restaurant ne prend pas de réservation pour l\'instant.'**
  String get erreurReservationsFermees;

  /// No description provided for @erreurDatePassee.
  ///
  /// In fr, this message translates to:
  /// **'Cette date est déjà passée.'**
  String get erreurDatePassee;

  /// No description provided for @erreurCreneauInvalide.
  ///
  /// In fr, this message translates to:
  /// **'Ce créneau n\'existe pas pour ce restaurant.'**
  String get erreurCreneauInvalide;

  /// No description provided for @erreurDonneesInvalides.
  ///
  /// In fr, this message translates to:
  /// **'Certaines informations sont incorrectes. Vérifiez le formulaire.'**
  String get erreurDonneesInvalides;

  /// No description provided for @erreurModeNonPropose.
  ///
  /// In fr, this message translates to:
  /// **'Ce restaurant ne propose pas ce mode de commande.'**
  String get erreurModeNonPropose;

  /// No description provided for @erreurServiceIndisponible.
  ///
  /// In fr, this message translates to:
  /// **'Le service est momentanément indisponible. Réessayez dans un instant.'**
  String get erreurServiceIndisponible;

  /// No description provided for @erreurMotifRequis.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez un motif.'**
  String get erreurMotifRequis;

  /// No description provided for @accueilLivrerA.
  ///
  /// In fr, this message translates to:
  /// **'Livrer à'**
  String get accueilLivrerA;

  /// No description provided for @accueilQuartierDschang.
  ///
  /// In fr, this message translates to:
  /// **'{quartier}, Dschang'**
  String accueilQuartierDschang(String quartier);

  /// No description provided for @accueilTitre.
  ///
  /// In fr, this message translates to:
  /// **'On mange quoi ce soir, {prenom} ?'**
  String accueilTitre(String prenom);

  /// No description provided for @accueilTitreAnonyme.
  ///
  /// In fr, this message translates to:
  /// **'On mange quoi ce soir ?'**
  String get accueilTitreAnonyme;

  /// No description provided for @accueilPlatDuJour.
  ///
  /// In fr, this message translates to:
  /// **'Plat du jour'**
  String get accueilPlatDuJour;

  /// No description provided for @accueilPopulaires.
  ///
  /// In fr, this message translates to:
  /// **'Populaires à Dschang'**
  String get accueilPopulaires;

  /// No description provided for @notifications.
  ///
  /// In fr, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @actionToutVoir.
  ///
  /// In fr, this message translates to:
  /// **'Tout voir'**
  String get actionToutVoir;

  /// No description provided for @actionAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get actionAjouter;

  /// No description provided for @actionAjouterPlat.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter {plat} au panier'**
  String actionAjouterPlat(String plat);

  /// No description provided for @actionAjouterUn.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un'**
  String get actionAjouterUn;

  /// No description provided for @actionRetirerUn.
  ///
  /// In fr, this message translates to:
  /// **'Retirer un'**
  String get actionRetirerUn;

  /// No description provided for @actionAnnuler.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get actionAnnuler;

  /// No description provided for @actionCommander.
  ///
  /// In fr, this message translates to:
  /// **'Commander'**
  String get actionCommander;

  /// No description provided for @actionCompris.
  ///
  /// In fr, this message translates to:
  /// **'Compris'**
  String get actionCompris;

  /// No description provided for @actionEffacer.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get actionEffacer;

  /// No description provided for @actionEnregistrer.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get actionEnregistrer;

  /// No description provided for @actionModifier.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get actionModifier;

  /// No description provided for @actionPayer.
  ///
  /// In fr, this message translates to:
  /// **'Payer {montant}'**
  String actionPayer(String montant);

  /// No description provided for @actionReserver.
  ///
  /// In fr, this message translates to:
  /// **'Réserver'**
  String get actionReserver;

  /// No description provided for @actionRetour.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get actionRetour;

  /// No description provided for @actionValider.
  ///
  /// In fr, this message translates to:
  /// **'Valider'**
  String get actionValider;

  /// No description provided for @actionVoirPanier.
  ///
  /// In fr, this message translates to:
  /// **'Voir le panier'**
  String get actionVoirPanier;

  /// No description provided for @ongletAccueil.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get ongletAccueil;

  /// No description provided for @ongletRecherche.
  ///
  /// In fr, this message translates to:
  /// **'Recherche'**
  String get ongletRecherche;

  /// No description provided for @ongletCommandes.
  ///
  /// In fr, this message translates to:
  /// **'Commandes'**
  String get ongletCommandes;

  /// No description provided for @ongletReservations.
  ///
  /// In fr, this message translates to:
  /// **'Réservations'**
  String get ongletReservations;

  /// No description provided for @ongletProfil.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get ongletProfil;

  /// No description provided for @rechercheIndication.
  ///
  /// In fr, this message translates to:
  /// **'Ndolé, poulet DG, soya…'**
  String get rechercheIndication;

  /// No description provided for @rechercheServiDans.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =0{servi dans aucun restaurant} =1{servi dans 1 restaurant} other{servi dans {n} restaurants}}'**
  String rechercheServiDans(int n);

  /// No description provided for @rechercheAucunResultat.
  ///
  /// In fr, this message translates to:
  /// **'Aucun résultat. Essayez un autre plat ou retirez un filtre.'**
  String get rechercheAucunResultat;

  /// No description provided for @actionRechercher.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get actionRechercher;

  /// No description provided for @rechercheEffacerFiltres.
  ///
  /// In fr, this message translates to:
  /// **'Retirer les filtres'**
  String get rechercheEffacerFiltres;

  /// No description provided for @chargementEnCours.
  ///
  /// In fr, this message translates to:
  /// **'Chargement en cours'**
  String get chargementEnCours;

  /// No description provided for @filtreLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Livraison'**
  String get filtreLivraison;

  /// No description provided for @filtreQuartier.
  ///
  /// In fr, this message translates to:
  /// **'Quartier'**
  String get filtreQuartier;

  /// No description provided for @quartierAutre.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get quartierAutre;

  /// No description provided for @quartierAutreNom.
  ///
  /// In fr, this message translates to:
  /// **'Nom du quartier'**
  String get quartierAutreNom;

  /// No description provided for @quartierAutreErreur.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez le nom du quartier (2 à 40 caractères).'**
  String get quartierAutreErreur;

  /// No description provided for @filtrePrix.
  ///
  /// In fr, this message translates to:
  /// **'Prix'**
  String get filtrePrix;

  /// No description provided for @filtrePrixMax.
  ///
  /// In fr, this message translates to:
  /// **'Jusqu\'à {montant}'**
  String filtrePrixMax(String montant);

  /// No description provided for @filtreNote4.
  ///
  /// In fr, this message translates to:
  /// **'Note 4+'**
  String get filtreNote4;

  /// No description provided for @filtreTous.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get filtreTous;

  /// No description provided for @restaurantOuvert.
  ///
  /// In fr, this message translates to:
  /// **'Ouvert'**
  String get restaurantOuvert;

  /// No description provided for @restaurantFerme.
  ///
  /// In fr, this message translates to:
  /// **'Fermé'**
  String get restaurantFerme;

  /// No description provided for @platIndisponible.
  ///
  /// In fr, this message translates to:
  /// **'Indisponible'**
  String get platIndisponible;

  /// No description provided for @infoAujourdhui.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd\'hui'**
  String get infoAujourdhui;

  /// No description provided for @infoFraisLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Frais de livraison'**
  String get infoFraisLivraison;

  /// No description provided for @infoUneTable.
  ///
  /// In fr, this message translates to:
  /// **'une table'**
  String get infoUneTable;

  /// No description provided for @modeLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Livraison'**
  String get modeLivraison;

  /// No description provided for @modeEmporter.
  ///
  /// In fr, this message translates to:
  /// **'À emporter'**
  String get modeEmporter;

  /// No description provided for @modeSurPlace.
  ///
  /// In fr, this message translates to:
  /// **'Sur place'**
  String get modeSurPlace;

  /// No description provided for @categoriePlats.
  ///
  /// In fr, this message translates to:
  /// **'Plats'**
  String get categoriePlats;

  /// No description provided for @categorieGrillades.
  ///
  /// In fr, this message translates to:
  /// **'Grillades'**
  String get categorieGrillades;

  /// No description provided for @categorieEntrees.
  ///
  /// In fr, this message translates to:
  /// **'Entrées'**
  String get categorieEntrees;

  /// No description provided for @categorieDesserts.
  ///
  /// In fr, this message translates to:
  /// **'Desserts'**
  String get categorieDesserts;

  /// No description provided for @categorieBoissons.
  ///
  /// In fr, this message translates to:
  /// **'Boissons'**
  String get categorieBoissons;

  /// No description provided for @categorieAutres.
  ///
  /// In fr, this message translates to:
  /// **'Autres'**
  String get categorieAutres;

  /// No description provided for @panierTitre.
  ///
  /// In fr, this message translates to:
  /// **'Votre commande'**
  String get panierTitre;

  /// No description provided for @panierVide.
  ///
  /// In fr, this message translates to:
  /// **'Votre panier est vide.'**
  String get panierVide;

  /// No description provided for @panierAjouterPlat.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un plat'**
  String get panierAjouterPlat;

  /// No description provided for @panierSousTotal.
  ///
  /// In fr, this message translates to:
  /// **'Sous-total'**
  String get panierSousTotal;

  /// No description provided for @panierLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Livraison'**
  String get panierLivraison;

  /// No description provided for @panierTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get panierTotal;

  /// No description provided for @modeLivraisonAide.
  ///
  /// In fr, this message translates to:
  /// **'Livraison : {montant} pour toute la commande, quel que soit le nombre de plats.'**
  String modeLivraisonAide(String montant);

  /// No description provided for @modeEmporterAide.
  ///
  /// In fr, this message translates to:
  /// **'Vous venez chercher votre commande au restaurant : pas de frais de livraison.'**
  String get modeEmporterAide;

  /// No description provided for @modeSurPlaceAide.
  ///
  /// In fr, this message translates to:
  /// **'Vous mangez au restaurant : pas de frais de livraison.'**
  String get modeSurPlaceAide;

  /// No description provided for @panierRestaurants.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 restaurant} other{{n} restaurants}}'**
  String panierRestaurants(int n);

  /// No description provided for @panierPlusieurs.
  ///
  /// In fr, this message translates to:
  /// **'{n} restaurants, une commande pour chacun'**
  String panierPlusieurs(int n);

  /// No description provided for @panierAutreRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un autre restaurant'**
  String get panierAutreRestaurant;

  /// No description provided for @panierTotalRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Total de ce restaurant'**
  String get panierTotalRestaurant;

  /// No description provided for @panierEnvoyees.
  ///
  /// In fr, this message translates to:
  /// **'{n} commandes envoyées, une par restaurant.'**
  String panierEnvoyees(int n);

  /// No description provided for @panierEnvoiPartiel.
  ///
  /// In fr, this message translates to:
  /// **'Commande envoyée : {envoyees}. Pas encore envoyée : {echecs}.'**
  String panierEnvoiPartiel(String envoyees, String echecs);

  /// No description provided for @paiementEspecesRemise.
  ///
  /// In fr, this message translates to:
  /// **'Espèces à la remise'**
  String get paiementEspecesRemise;

  /// No description provided for @paiementConfirmerPlusieurs.
  ///
  /// In fr, this message translates to:
  /// **'Vous recevrez {n} demandes de paiement, une par restaurant. Confirmez chacune avec votre code MoMo.'**
  String paiementConfirmerPlusieurs(int n);

  /// No description provided for @platAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter au panier'**
  String get platAjouter;

  /// No description provided for @platAgrandirPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Agrandir la photo'**
  String get platAgrandirPhoto;

  /// No description provided for @platSansDescription.
  ///
  /// In fr, this message translates to:
  /// **'Le restaurant n\'a pas encore décrit ce plat.'**
  String get platSansDescription;

  /// No description provided for @platVoirRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Voir la carte de {restaurant}'**
  String platVoirRestaurant(String restaurant);

  /// No description provided for @suiviPaiementEspecesRecu.
  ///
  /// In fr, this message translates to:
  /// **'Payé en espèces.'**
  String get suiviPaiementEspecesRecu;

  /// No description provided for @adresseTitre.
  ///
  /// In fr, this message translates to:
  /// **'Adresse de livraison'**
  String get adresseTitre;

  /// No description provided for @adresseAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez votre adresse'**
  String get adresseAjouter;

  /// No description provided for @adresseAide.
  ///
  /// In fr, this message translates to:
  /// **'Un repère suffit : le livreur vous appelle en arrivant.'**
  String get adresseAide;

  /// No description provided for @adresseRepere.
  ///
  /// In fr, this message translates to:
  /// **'Repère (ex. près de la pharmacie)'**
  String get adresseRepere;

  /// No description provided for @adresseIndications.
  ///
  /// In fr, this message translates to:
  /// **'Indications (ex. portail bleu)'**
  String get adresseIndications;

  /// No description provided for @adresseTelephone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get adresseTelephone;

  /// No description provided for @adresseRequise.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez un repère.'**
  String get adresseRequise;

  /// No description provided for @erreurTelephone.
  ///
  /// In fr, this message translates to:
  /// **'Numéro camerounais à 9 chiffres, par ex. 690 12 34 41.'**
  String get erreurTelephone;

  /// No description provided for @paiementTitre.
  ///
  /// In fr, this message translates to:
  /// **'Paiement'**
  String get paiementTitre;

  /// No description provided for @paiementMtn.
  ///
  /// In fr, this message translates to:
  /// **'MTN Mobile Money'**
  String get paiementMtn;

  /// No description provided for @paiementOrange.
  ///
  /// In fr, this message translates to:
  /// **'Orange Money'**
  String get paiementOrange;

  /// No description provided for @paiementEspecesLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Espèces à la livraison'**
  String get paiementEspecesLivraison;

  /// No description provided for @paiementEspecesRetrait.
  ///
  /// In fr, this message translates to:
  /// **'Espèces au retrait'**
  String get paiementEspecesRetrait;

  /// No description provided for @paiementEspecesSurPlace.
  ///
  /// In fr, this message translates to:
  /// **'Espèces sur place'**
  String get paiementEspecesSurPlace;

  /// No description provided for @paiementNumeroMomo.
  ///
  /// In fr, this message translates to:
  /// **'Numéro Mobile Money'**
  String get paiementNumeroMomo;

  /// No description provided for @paiementDebitSur.
  ///
  /// In fr, this message translates to:
  /// **'Débit sur {numero} · Modifier'**
  String paiementDebitSur(String numero);

  /// No description provided for @paiementAjouterNumero.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter le numéro à débiter'**
  String get paiementAjouterNumero;

  /// No description provided for @paiementConfirmerTelephone.
  ///
  /// In fr, this message translates to:
  /// **'Confirmez ensuite sur votre téléphone avec votre code MoMo.'**
  String get paiementConfirmerTelephone;

  /// No description provided for @suiviRecue.
  ///
  /// In fr, this message translates to:
  /// **'Commande envoyée'**
  String get suiviRecue;

  /// No description provided for @suiviAcceptee.
  ///
  /// In fr, this message translates to:
  /// **'Commande acceptée'**
  String get suiviAcceptee;

  /// No description provided for @suiviEnPreparation.
  ///
  /// In fr, this message translates to:
  /// **'En préparation'**
  String get suiviEnPreparation;

  /// No description provided for @suiviPreteLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Prête, bientôt en route'**
  String get suiviPreteLivraison;

  /// No description provided for @suiviPreteRetrait.
  ///
  /// In fr, this message translates to:
  /// **'Votre commande est prête'**
  String get suiviPreteRetrait;

  /// No description provided for @suiviEnRoute.
  ///
  /// In fr, this message translates to:
  /// **'Votre commande est en route'**
  String get suiviEnRoute;

  /// No description provided for @suiviLivree.
  ///
  /// In fr, this message translates to:
  /// **'Commande livrée'**
  String get suiviLivree;

  /// No description provided for @suiviRecuperee.
  ///
  /// In fr, this message translates to:
  /// **'Commande récupérée'**
  String get suiviRecuperee;

  /// No description provided for @suiviServie.
  ///
  /// In fr, this message translates to:
  /// **'Bon appétit !'**
  String get suiviServie;

  /// No description provided for @suiviRefusee.
  ///
  /// In fr, this message translates to:
  /// **'Commande refusée'**
  String get suiviRefusee;

  /// No description provided for @suiviAnnulee.
  ///
  /// In fr, this message translates to:
  /// **'Commande annulée'**
  String get suiviAnnulee;

  /// No description provided for @suiviNumero.
  ///
  /// In fr, this message translates to:
  /// **'Commande {numero}'**
  String suiviNumero(String numero);

  /// No description provided for @suiviArriveeEntre.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée entre {debut} et {fin}'**
  String suiviArriveeEntre(String debut, String fin);

  /// No description provided for @suiviPreteEntre.
  ///
  /// In fr, this message translates to:
  /// **'Prête entre {debut} et {fin}'**
  String suiviPreteEntre(String debut, String fin);

  /// No description provided for @suiviFourchette.
  ///
  /// In fr, this message translates to:
  /// **'{min} à {max}'**
  String suiviFourchette(int min, int max);

  /// No description provided for @suiviRetard.
  ///
  /// In fr, this message translates to:
  /// **'Votre commande a du retard. Nouvelle heure prévue : {heure} au plus tard.'**
  String suiviRetard(String heure);

  /// No description provided for @suiviAnnulerRetardAide.
  ///
  /// In fr, this message translates to:
  /// **'Le restaurant n\'a pas commencé votre commande. Vous pouvez l\'annuler gratuitement.'**
  String get suiviAnnulerRetardAide;

  /// No description provided for @suiviAnnulerRetardTexte.
  ///
  /// In fr, this message translates to:
  /// **'Le restaurant a trop de retard : l\'annulation est gratuite. Si vous avez payé par Mobile Money, vous êtes remboursé en entier.'**
  String get suiviAnnulerRetardTexte;

  /// No description provided for @restoTempsTitre.
  ///
  /// In fr, this message translates to:
  /// **'Dans combien de temps le plat sera-t-il prêt ?'**
  String get restoTempsTitre;

  /// No description provided for @restoTempsAide.
  ///
  /// In fr, this message translates to:
  /// **'Le client voit cette heure, avec le trajet du livreur en plus.'**
  String get restoTempsAide;

  /// No description provided for @restoTempsMinutes.
  ///
  /// In fr, this message translates to:
  /// **'{n} min'**
  String restoTempsMinutes(int n);

  /// No description provided for @restoPretPour.
  ///
  /// In fr, this message translates to:
  /// **'Prêt pour {heure}'**
  String restoPretPour(String heure);

  /// No description provided for @restoPretEnRetard.
  ///
  /// In fr, this message translates to:
  /// **'Prévu à {heure}, en retard'**
  String restoPretEnRetard(String heure);

  /// No description provided for @restoAjouterTemps.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter du temps'**
  String get restoAjouterTemps;

  /// No description provided for @restoAjouterTempsTitre.
  ///
  /// In fr, this message translates to:
  /// **'Combien de minutes en plus ?'**
  String get restoAjouterTempsTitre;

  /// No description provided for @restoAjouterTempsAide.
  ///
  /// In fr, this message translates to:
  /// **'Le client reçoit la nouvelle heure.'**
  String get restoAjouterTempsAide;

  /// No description provided for @restoTempsPlus.
  ///
  /// In fr, this message translates to:
  /// **'+ {n} min'**
  String restoTempsPlus(int n);

  /// No description provided for @restoMomentLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Le plat est bientôt prêt : c\'est le moment de proposer la course.'**
  String get restoMomentLivreur;

  /// No description provided for @restoPlatRemis.
  ///
  /// In fr, this message translates to:
  /// **'Plat remis au livreur'**
  String get restoPlatRemis;

  /// No description provided for @restoPlatRemisAttente.
  ///
  /// In fr, this message translates to:
  /// **'Plat remis à {heure}. Le livreur doit confirmer.'**
  String restoPlatRemisAttente(String heure);

  /// No description provided for @restoPlatRemisConfirme.
  ///
  /// In fr, this message translates to:
  /// **'Remise confirmée des deux côtés.'**
  String get restoPlatRemisConfirme;

  /// No description provided for @restoPlatRemisOubli.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur dit avoir le plat. Confirmez la remise.'**
  String get restoPlatRemisOubli;

  /// No description provided for @livreurPlatPretVers.
  ///
  /// In fr, this message translates to:
  /// **'Plat prêt vers {heure}'**
  String livreurPlatPretVers(String heure);

  /// No description provided for @livreurPlatPasPret.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez confirmer quand le restaurant aura marqué le plat prêt.'**
  String get livreurPlatPasPret;

  /// No description provided for @livreurPlatPret.
  ///
  /// In fr, this message translates to:
  /// **'Le plat est prêt'**
  String get livreurPlatPret;

  /// No description provided for @livreurPlatRemis.
  ///
  /// In fr, this message translates to:
  /// **'Le restaurant indique vous avoir remis le plat à {heure}. Confirmez si vous l\'avez.'**
  String livreurPlatRemis(String heure);

  /// No description provided for @adminRetard.
  ///
  /// In fr, this message translates to:
  /// **'Retard de livraison'**
  String get adminRetard;

  /// No description provided for @adminRetardDetail.
  ///
  /// In fr, this message translates to:
  /// **'{total} min (restaurant {resto}, livreur {livreur})'**
  String adminRetardDetail(int total, int resto, int livreur);

  /// No description provided for @suiviMin.
  ///
  /// In fr, this message translates to:
  /// **'min'**
  String get suiviMin;

  /// No description provided for @suiviMotif.
  ///
  /// In fr, this message translates to:
  /// **'Motif : {motif}'**
  String suiviMotif(String motif);

  /// No description provided for @suiviEchecAide.
  ///
  /// In fr, this message translates to:
  /// **'Le restaurant n\'a pas pu prendre votre commande. Si vous avez payé par Mobile Money, vous êtes remboursé.'**
  String get suiviEchecAide;

  /// No description provided for @suiviArticles.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 article} other{{n} articles}}'**
  String suiviArticles(int n);

  /// No description provided for @suiviPaiementReussi.
  ///
  /// In fr, this message translates to:
  /// **'Paiement Mobile Money reçu.'**
  String get suiviPaiementReussi;

  /// No description provided for @suiviPaiementEnAttente.
  ///
  /// In fr, this message translates to:
  /// **'Paiement en attente : validez la demande sur votre téléphone.'**
  String get suiviPaiementEnAttente;

  /// No description provided for @suiviPaiementRembourse.
  ///
  /// In fr, this message translates to:
  /// **'Paiement remboursé en entier sur votre Mobile Money.'**
  String get suiviPaiementRembourse;

  /// No description provided for @suiviPaiementEspeces.
  ///
  /// In fr, this message translates to:
  /// **'À payer en espèces : {montant}'**
  String suiviPaiementEspeces(String montant);

  /// No description provided for @etapeRecue.
  ///
  /// In fr, this message translates to:
  /// **'Reçue'**
  String get etapeRecue;

  /// No description provided for @etapePreparee.
  ///
  /// In fr, this message translates to:
  /// **'Préparée'**
  String get etapePreparee;

  /// No description provided for @etapePrete.
  ///
  /// In fr, this message translates to:
  /// **'Prête'**
  String get etapePrete;

  /// No description provided for @etapeEnRoute.
  ///
  /// In fr, this message translates to:
  /// **'En route'**
  String get etapeEnRoute;

  /// No description provided for @etapeLivree.
  ///
  /// In fr, this message translates to:
  /// **'Livrée'**
  String get etapeLivree;

  /// No description provided for @etapeRecuperee.
  ///
  /// In fr, this message translates to:
  /// **'Récupérée'**
  String get etapeRecuperee;

  /// No description provided for @etapeServie.
  ///
  /// In fr, this message translates to:
  /// **'Servie'**
  String get etapeServie;

  /// No description provided for @reservationTitre.
  ///
  /// In fr, this message translates to:
  /// **'Réserver une table'**
  String get reservationTitre;

  /// No description provided for @reservationDate.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get reservationDate;

  /// No description provided for @reservationHeure.
  ///
  /// In fr, this message translates to:
  /// **'Heure'**
  String get reservationHeure;

  /// No description provided for @reservationPersonnes.
  ///
  /// In fr, this message translates to:
  /// **'Personnes'**
  String get reservationPersonnes;

  /// No description provided for @reservationDemande.
  ///
  /// In fr, this message translates to:
  /// **'Demande particulière'**
  String get reservationDemande;

  /// No description provided for @reservationDemandeExemple.
  ///
  /// In fr, this message translates to:
  /// **'Anniversaire, table au calme si possible'**
  String get reservationDemandeExemple;

  /// No description provided for @reservationAucunCreneau.
  ///
  /// In fr, this message translates to:
  /// **'Aucun créneau ce jour-là. Essayez une autre date.'**
  String get reservationAucunCreneau;

  /// No description provided for @reservationComplet.
  ///
  /// In fr, this message translates to:
  /// **'{heures} complet'**
  String reservationComplet(String heures);

  /// No description provided for @reservationChoisirHeure.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une heure'**
  String get reservationChoisirHeure;

  /// No description provided for @reservationEnvoyee.
  ///
  /// In fr, this message translates to:
  /// **'Demande envoyée'**
  String get reservationEnvoyee;

  /// No description provided for @reservationEnvoyeeAide.
  ///
  /// In fr, this message translates to:
  /// **'{restaurant} confirme votre table pour le {jour} à {heure} ({personnes, plural, =1{1 personne} other{{personnes} personnes}}).'**
  String reservationEnvoyeeAide(String restaurant, String jour, String heure, int personnes);

  /// No description provided for @erreurNomRequis.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez votre nom pour créer le compte.'**
  String get erreurNomRequis;

  /// No description provided for @erreurEmailDejaUtilise.
  ///
  /// In fr, this message translates to:
  /// **'Un compte existe déjà avec cet e-mail.'**
  String get erreurEmailDejaUtilise;

  /// No description provided for @erreurTelephoneDejaUtilise.
  ///
  /// In fr, this message translates to:
  /// **'Un compte existe déjà avec ce numéro.'**
  String get erreurTelephoneDejaUtilise;

  /// No description provided for @erreurPaiementDejaReussi.
  ///
  /// In fr, this message translates to:
  /// **'Cette commande est déjà payée.'**
  String get erreurPaiementDejaReussi;

  /// No description provided for @erreurCommandeNonPayable.
  ///
  /// In fr, this message translates to:
  /// **'Cette commande ne peut pas être payée par Mobile Money.'**
  String get erreurCommandeNonPayable;

  /// No description provided for @erreurIdempotenceConflit.
  ///
  /// In fr, this message translates to:
  /// **'Cette demande a déjà été envoyée avec d\'autres informations. Réessayez.'**
  String get erreurIdempotenceConflit;

  /// No description provided for @erreurModeNonLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Cette commande n\'est pas en livraison.'**
  String get erreurModeNonLivraison;

  /// No description provided for @erreurCreneauNonCommence.
  ///
  /// In fr, this message translates to:
  /// **'Ce créneau n\'a pas encore commencé.'**
  String get erreurCreneauNonCommence;

  /// No description provided for @erreurLivreurDejaInscrit.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes déjà inscrit comme livreur.'**
  String get erreurLivreurDejaInscrit;

  /// No description provided for @erreurLivreurNonValide.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte livreur n\'est pas encore validé.'**
  String get erreurLivreurNonValide;

  /// No description provided for @erreurLivreurIndisponible.
  ///
  /// In fr, this message translates to:
  /// **'Ce livreur n\'est pas disponible pour le moment.'**
  String get erreurLivreurIndisponible;

  /// No description provided for @erreurLivreurNonRattache.
  ///
  /// In fr, this message translates to:
  /// **'Ce livreur ne livre pas pour ce restaurant.'**
  String get erreurLivreurNonRattache;

  /// No description provided for @erreurCollaborationExistante.
  ///
  /// In fr, this message translates to:
  /// **'Une demande existe déjà avec ce restaurant.'**
  String get erreurCollaborationExistante;

  /// No description provided for @erreurCodeRemiseInvalide.
  ///
  /// In fr, this message translates to:
  /// **'Code de remise incorrect. Demandez-le à nouveau au client.'**
  String get erreurCodeRemiseInvalide;

  /// No description provided for @erreurTropDEssaisCode.
  ///
  /// In fr, this message translates to:
  /// **'Trop de codes faux. Le restaurant doit débloquer la course.'**
  String get erreurTropDEssaisCode;

  /// No description provided for @erreurCommandeRequise.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez donner votre avis après une commande livrée ou servie.'**
  String get erreurCommandeRequise;

  /// No description provided for @erreurPeriodeInvalide.
  ///
  /// In fr, this message translates to:
  /// **'Cette période n\'est pas valide.'**
  String get erreurPeriodeInvalide;

  /// No description provided for @erreurPeriodeTropLongue.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une période plus courte.'**
  String get erreurPeriodeTropLongue;

  /// No description provided for @nombreAvis.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 avis} other{{n} avis}}'**
  String nombreAvis(int n);

  /// No description provided for @commandesVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune commande pour l\'instant.'**
  String get commandesVide;

  /// No description provided for @commandesVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un restaurant et passez votre première commande.'**
  String get commandesVideAide;

  /// No description provided for @commandesExplorer.
  ///
  /// In fr, this message translates to:
  /// **'Trouver un restaurant'**
  String get commandesExplorer;

  /// No description provided for @commandesEnCours.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get commandesEnCours;

  /// No description provided for @commandesTerminees.
  ///
  /// In fr, this message translates to:
  /// **'Terminées'**
  String get commandesTerminees;

  /// No description provided for @reservationsVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune réservation pour l\'instant.'**
  String get reservationsVide;

  /// No description provided for @reservationsVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Réservez une table depuis la fiche d\'un restaurant.'**
  String get reservationsVideAide;

  /// No description provided for @reservationStatutDemandee.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get reservationStatutDemandee;

  /// No description provided for @reservationStatutConfirmee.
  ///
  /// In fr, this message translates to:
  /// **'Confirmée'**
  String get reservationStatutConfirmee;

  /// No description provided for @reservationStatutRefusee.
  ///
  /// In fr, this message translates to:
  /// **'Refusée'**
  String get reservationStatutRefusee;

  /// No description provided for @reservationStatutAnnulee.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get reservationStatutAnnulee;

  /// No description provided for @reservationStatutHonoree.
  ///
  /// In fr, this message translates to:
  /// **'Honorée'**
  String get reservationStatutHonoree;

  /// No description provided for @reservationStatutAbsent.
  ///
  /// In fr, this message translates to:
  /// **'Absent'**
  String get reservationStatutAbsent;

  /// No description provided for @reservationAnnuler.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la réservation'**
  String get reservationAnnuler;

  /// No description provided for @reservationAnnulerConfirmer.
  ///
  /// In fr, this message translates to:
  /// **'Annuler cette réservation ?'**
  String get reservationAnnulerConfirmer;

  /// No description provided for @reservationGarder.
  ///
  /// In fr, this message translates to:
  /// **'Garder'**
  String get reservationGarder;

  /// No description provided for @reservationLigne.
  ///
  /// In fr, this message translates to:
  /// **'{jour} à {heure} · {personnes, plural, =1{1 personne} other{{personnes} personnes}}'**
  String reservationLigne(String jour, String heure, int personnes);

  /// No description provided for @profilTelephone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get profilTelephone;

  /// No description provided for @actionAccepter.
  ///
  /// In fr, this message translates to:
  /// **'Accepter'**
  String get actionAccepter;

  /// No description provided for @actionConfirmer.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get actionConfirmer;

  /// No description provided for @actionRefuser.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get actionRefuser;

  /// No description provided for @proMotif.
  ///
  /// In fr, this message translates to:
  /// **'Motif'**
  String get proMotif;

  /// No description provided for @proDisponible.
  ///
  /// In fr, this message translates to:
  /// **'Disponible'**
  String get proDisponible;

  /// No description provided for @proIndisponible.
  ///
  /// In fr, this message translates to:
  /// **'Indisponible'**
  String get proIndisponible;

  /// No description provided for @proLivreurIndependant.
  ///
  /// In fr, this message translates to:
  /// **'Indépendant'**
  String get proLivreurIndependant;

  /// No description provided for @proLivreurRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Du restaurant'**
  String get proLivreurRestaurant;

  /// No description provided for @proMoyenMoto.
  ///
  /// In fr, this message translates to:
  /// **'Moto'**
  String get proMoyenMoto;

  /// No description provided for @proMoyenVelo.
  ///
  /// In fr, this message translates to:
  /// **'Vélo'**
  String get proMoyenVelo;

  /// No description provided for @proMoyenVoiture.
  ///
  /// In fr, this message translates to:
  /// **'Voiture'**
  String get proMoyenVoiture;

  /// No description provided for @proMoyenPied.
  ///
  /// In fr, this message translates to:
  /// **'À pied'**
  String get proMoyenPied;

  /// No description provided for @proPeriodeJour.
  ///
  /// In fr, this message translates to:
  /// **'Jour'**
  String get proPeriodeJour;

  /// No description provided for @proPeriodeSemaine.
  ///
  /// In fr, this message translates to:
  /// **'Semaine'**
  String get proPeriodeSemaine;

  /// No description provided for @proPeriodeMois.
  ///
  /// In fr, this message translates to:
  /// **'Mois'**
  String get proPeriodeMois;

  /// No description provided for @proIlYASecondes.
  ///
  /// In fr, this message translates to:
  /// **'il y a {n} s'**
  String proIlYASecondes(int n);

  /// No description provided for @proIlYAMinutes.
  ///
  /// In fr, this message translates to:
  /// **'il y a {n} min'**
  String proIlYAMinutes(int n);

  /// No description provided for @proIlYAHeures.
  ///
  /// In fr, this message translates to:
  /// **'il y a {n} h'**
  String proIlYAHeures(int n);

  /// No description provided for @proDuAu.
  ///
  /// In fr, this message translates to:
  /// **'{du} au {au}'**
  String proDuAu(String du, String au);

  /// No description provided for @proChiffreAffaires.
  ///
  /// In fr, this message translates to:
  /// **'Chiffre d\'affaires'**
  String get proChiffreAffaires;

  /// No description provided for @proCommandesPanierMoyen.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =0{Aucune commande} =1{1 commande · panier moyen {panier}} other{{n} commandes · panier moyen {panier}}}'**
  String proCommandesPanierMoyen(int n, String panier);

  /// No description provided for @proPlatsLesPlusVendus.
  ///
  /// In fr, this message translates to:
  /// **'Plats les plus vendus'**
  String get proPlatsLesPlusVendus;

  /// No description provided for @proAucuneVente.
  ///
  /// In fr, this message translates to:
  /// **'Aucune vente sur cette période.'**
  String get proAucuneVente;

  /// No description provided for @proVendus.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 vendu} other{{n} vendus}}'**
  String proVendus(int n);

  /// No description provided for @proGraphiqueVentes.
  ///
  /// In fr, this message translates to:
  /// **'Chiffre d\'affaires par jour'**
  String get proGraphiqueVentes;

  /// No description provided for @proTelechargerRapport.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger le rapport PDF'**
  String get proTelechargerRapport;

  /// No description provided for @restoEspace.
  ///
  /// In fr, this message translates to:
  /// **'Espace restaurateur'**
  String get restoEspace;

  /// No description provided for @restoOngletCommandes.
  ///
  /// In fr, this message translates to:
  /// **'Commandes'**
  String get restoOngletCommandes;

  /// No description provided for @restoOngletCarte.
  ///
  /// In fr, this message translates to:
  /// **'Carte'**
  String get restoOngletCarte;

  /// No description provided for @restoOngletLivreurs.
  ///
  /// In fr, this message translates to:
  /// **'Livreurs'**
  String get restoOngletLivreurs;

  /// No description provided for @restoOngletStats.
  ///
  /// In fr, this message translates to:
  /// **'Stats'**
  String get restoOngletStats;

  /// No description provided for @restoTuileCommandes.
  ///
  /// In fr, this message translates to:
  /// **'commandes aujourd\'hui'**
  String get restoTuileCommandes;

  /// No description provided for @restoTuileChiffre.
  ///
  /// In fr, this message translates to:
  /// **'FCFA aujourd\'hui'**
  String get restoTuileChiffre;

  /// No description provided for @restoTuileReservations.
  ///
  /// In fr, this message translates to:
  /// **'réservations aujourd\'hui'**
  String get restoTuileReservations;

  /// No description provided for @restoFileNouvelles.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelles'**
  String get restoFileNouvelles;

  /// No description provided for @restoFileEnCours.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get restoFileEnCours;

  /// No description provided for @restoFilePretes.
  ///
  /// In fr, this message translates to:
  /// **'Prêtes'**
  String get restoFilePretes;

  /// No description provided for @restoCommandesVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune commande ici pour le moment.'**
  String get restoCommandesVide;

  /// No description provided for @restoCommandesVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les nouvelles commandes arrivent en direct, sans recharger.'**
  String get restoCommandesVideAide;

  /// No description provided for @restoPaiementEspeces.
  ///
  /// In fr, this message translates to:
  /// **'Espèces'**
  String get restoPaiementEspeces;

  /// No description provided for @restoPaiementMomoPaye.
  ///
  /// In fr, this message translates to:
  /// **'MoMo payé'**
  String get restoPaiementMomoPaye;

  /// No description provided for @restoPaiementMomoAttente.
  ///
  /// In fr, this message translates to:
  /// **'MoMo en attente'**
  String get restoPaiementMomoAttente;

  /// No description provided for @restoRefuserTitre.
  ///
  /// In fr, this message translates to:
  /// **'Refuser la commande {numero}'**
  String restoRefuserTitre(String numero);

  /// No description provided for @restoMotifRupture.
  ///
  /// In fr, this message translates to:
  /// **'Plat en rupture'**
  String get restoMotifRupture;

  /// No description provided for @restoMotifTropDeCommandes.
  ///
  /// In fr, this message translates to:
  /// **'Trop de commandes'**
  String get restoMotifTropDeCommandes;

  /// No description provided for @restoMotifFermeture.
  ///
  /// In fr, this message translates to:
  /// **'Fermeture'**
  String get restoMotifFermeture;

  /// No description provided for @restoLancerPreparation.
  ///
  /// In fr, this message translates to:
  /// **'Lancer la préparation'**
  String get restoLancerPreparation;

  /// No description provided for @restoMarquerPrete.
  ///
  /// In fr, this message translates to:
  /// **'Marquer prête'**
  String get restoMarquerPrete;

  /// No description provided for @restoRemiseClient.
  ///
  /// In fr, this message translates to:
  /// **'Remise au client'**
  String get restoRemiseClient;

  /// No description provided for @restoServie.
  ///
  /// In fr, this message translates to:
  /// **'Servie'**
  String get restoServie;

  /// No description provided for @restoAttribuerLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Attribuer un livreur'**
  String get restoAttribuerLivreur;

  /// No description provided for @restoChoisirLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un livreur'**
  String get restoChoisirLivreur;

  /// No description provided for @restoCourseProposee.
  ///
  /// In fr, this message translates to:
  /// **'Course proposée à {nom}.'**
  String restoCourseProposee(String nom);

  /// No description provided for @restoCourseEnAttente.
  ///
  /// In fr, this message translates to:
  /// **'en attente de réponse'**
  String get restoCourseEnAttente;

  /// No description provided for @restoCourseAcceptee.
  ///
  /// In fr, this message translates to:
  /// **'en route vers le restaurant'**
  String get restoCourseAcceptee;

  /// No description provided for @restoCourseEnRoute.
  ///
  /// In fr, this message translates to:
  /// **'en route vers le client'**
  String get restoCourseEnRoute;

  /// No description provided for @restoCarteTitre.
  ///
  /// In fr, this message translates to:
  /// **'Ma carte'**
  String get restoCarteTitre;

  /// No description provided for @restoAjouterPlat.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get restoAjouterPlat;

  /// No description provided for @restoCarteVide.
  ///
  /// In fr, this message translates to:
  /// **'Votre carte est vide.'**
  String get restoCarteVide;

  /// No description provided for @restoCarteVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez vos plats pour recevoir des commandes.'**
  String get restoCarteVideAide;

  /// No description provided for @restoCategorieEntrees.
  ///
  /// In fr, this message translates to:
  /// **'Entrées'**
  String get restoCategorieEntrees;

  /// No description provided for @restoCategoriePlats.
  ///
  /// In fr, this message translates to:
  /// **'Plats'**
  String get restoCategoriePlats;

  /// No description provided for @restoCategorieGrillades.
  ///
  /// In fr, this message translates to:
  /// **'Grillades'**
  String get restoCategorieGrillades;

  /// No description provided for @restoCategorieBoissons.
  ///
  /// In fr, this message translates to:
  /// **'Boissons'**
  String get restoCategorieBoissons;

  /// No description provided for @restoCategorieDesserts.
  ///
  /// In fr, this message translates to:
  /// **'Desserts'**
  String get restoCategorieDesserts;

  /// No description provided for @restoCategorieAutres.
  ///
  /// In fr, this message translates to:
  /// **'Autres'**
  String get restoCategorieAutres;

  /// No description provided for @restoPlatIndisponible.
  ///
  /// In fr, this message translates to:
  /// **'Indisponible aujourd\'hui'**
  String get restoPlatIndisponible;

  /// No description provided for @restoDisponibiliteDe.
  ///
  /// In fr, this message translates to:
  /// **'Disponibilité de {plat}'**
  String restoDisponibiliteDe(String plat);

  /// No description provided for @restoNouveauPlat.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau plat'**
  String get restoNouveauPlat;

  /// No description provided for @restoModifierPlat.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le plat'**
  String get restoModifierPlat;

  /// No description provided for @restoChampNomPlat.
  ///
  /// In fr, this message translates to:
  /// **'Nom du plat'**
  String get restoChampNomPlat;

  /// No description provided for @restoChampPrix.
  ///
  /// In fr, this message translates to:
  /// **'Prix'**
  String get restoChampPrix;

  /// No description provided for @restoChampDescription.
  ///
  /// In fr, this message translates to:
  /// **'Description (facultatif)'**
  String get restoChampDescription;

  /// No description provided for @restoSupprimerPlat.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le plat'**
  String get restoSupprimerPlat;

  /// No description provided for @restoSupprimerPlatTitre.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer « {plat} » ?'**
  String restoSupprimerPlatTitre(String plat);

  /// No description provided for @restoSupprimerPlatTexte.
  ///
  /// In fr, this message translates to:
  /// **'Le plat disparaît de la carte. Les commandes passées ne changent pas.'**
  String get restoSupprimerPlatTexte;

  /// No description provided for @restoPersonnes.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 personne} other{{n} personnes}}'**
  String restoPersonnes(int n);

  /// No description provided for @restoClientArrive.
  ///
  /// In fr, this message translates to:
  /// **'Arrivé'**
  String get restoClientArrive;

  /// No description provided for @restoReservationsVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune réservation ce jour-là.'**
  String get restoReservationsVide;

  /// No description provided for @restoReservationsVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les demandes des clients apparaissent ici, à confirmer ou refuser.'**
  String get restoReservationsVideAide;

  /// No description provided for @restoLivreursTitre.
  ///
  /// In fr, this message translates to:
  /// **'Livreurs'**
  String get restoLivreursTitre;

  /// No description provided for @restoAjouterLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un livreur'**
  String get restoAjouterLivreur;

  /// No description provided for @restoAjouterLivreurAide.
  ///
  /// In fr, this message translates to:
  /// **'Un livreur salarié du restaurant, qui livre seulement vos commandes.'**
  String get restoAjouterLivreurAide;

  /// No description provided for @restoChampNomLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Nom du livreur'**
  String get restoChampNomLivreur;

  /// No description provided for @restoDemandesCollaboration.
  ///
  /// In fr, this message translates to:
  /// **'Demandes de collaboration'**
  String get restoDemandesCollaboration;

  /// No description provided for @restoMesLivreurs.
  ///
  /// In fr, this message translates to:
  /// **'Mes livreurs'**
  String get restoMesLivreurs;

  /// No description provided for @restoLivreursVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucun livreur pour le moment.'**
  String get restoLivreursVide;

  /// No description provided for @restoLivreursVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez un livreur du restaurant ou acceptez une demande.'**
  String get restoLivreursVideAide;

  /// No description provided for @restoVentesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Ventes'**
  String get restoVentesTitre;

  /// No description provided for @livreurEspace.
  ///
  /// In fr, this message translates to:
  /// **'Espace livreur'**
  String get livreurEspace;

  /// No description provided for @livreurBonjour.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour {prenom}'**
  String livreurBonjour(String prenom);

  /// No description provided for @livreurOngletCourses.
  ///
  /// In fr, this message translates to:
  /// **'Courses'**
  String get livreurOngletCourses;

  /// No description provided for @livreurHorsLigne.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes hors ligne. Passez en disponible pour recevoir des courses.'**
  String get livreurHorsLigne;

  /// No description provided for @livreurCourseEnCours.
  ///
  /// In fr, this message translates to:
  /// **'Course en cours'**
  String get livreurCourseEnCours;

  /// No description provided for @livreurCoursesProposees.
  ///
  /// In fr, this message translates to:
  /// **'Courses proposées'**
  String get livreurCoursesProposees;

  /// No description provided for @livreurOuvrir.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir'**
  String get livreurOuvrir;

  /// No description provided for @livreurAucuneCourse.
  ///
  /// In fr, this message translates to:
  /// **'Aucune course proposée.'**
  String get livreurAucuneCourse;

  /// No description provided for @livreurAucuneCourseAide.
  ///
  /// In fr, this message translates to:
  /// **'Les restaurants partenaires vous proposent leurs livraisons ici.'**
  String get livreurAucuneCourseAide;

  /// No description provided for @livreurAucuneCourseHorsLigne.
  ///
  /// In fr, this message translates to:
  /// **'Passez en disponible pour en recevoir.'**
  String get livreurAucuneCourseHorsLigne;

  /// No description provided for @livreurRetrait.
  ///
  /// In fr, this message translates to:
  /// **'Retrait : {resto}'**
  String livreurRetrait(String resto);

  /// No description provided for @livreurLivraisonA.
  ///
  /// In fr, this message translates to:
  /// **'Livraison : {lieu}'**
  String livreurLivraisonA(String lieu);

  /// No description provided for @livreurAEncaisser.
  ///
  /// In fr, this message translates to:
  /// **'À encaisser : {montant}'**
  String livreurAEncaisser(String montant);

  /// No description provided for @livreurStatutAAttribuer.
  ///
  /// In fr, this message translates to:
  /// **'À attribuer'**
  String get livreurStatutAAttribuer;

  /// No description provided for @livreurStatutProposee.
  ///
  /// In fr, this message translates to:
  /// **'Proposée'**
  String get livreurStatutProposee;

  /// No description provided for @livreurStatutAcceptee.
  ///
  /// In fr, this message translates to:
  /// **'Acceptée'**
  String get livreurStatutAcceptee;

  /// No description provided for @livreurStatutRecuperee.
  ///
  /// In fr, this message translates to:
  /// **'Récupérée'**
  String get livreurStatutRecuperee;

  /// No description provided for @livreurDirectionResto.
  ///
  /// In fr, this message translates to:
  /// **'Retrait chez {resto}'**
  String livreurDirectionResto(String resto);

  /// No description provided for @livreurDirectionClient.
  ///
  /// In fr, this message translates to:
  /// **'Livraison à {quartier}'**
  String livreurDirectionClient(String quartier);

  /// No description provided for @livreurRecupererCommande.
  ///
  /// In fr, this message translates to:
  /// **'Commande {numero} à récupérer'**
  String livreurRecupererCommande(String numero);

  /// No description provided for @livreurAppelerClient.
  ///
  /// In fr, this message translates to:
  /// **'Appeler le client'**
  String get livreurAppelerClient;

  /// No description provided for @livreurCopierNumero.
  ///
  /// In fr, this message translates to:
  /// **'Copier le numéro'**
  String get livreurCopierNumero;

  /// No description provided for @livreurJaiRecupere.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai récupéré le plat'**
  String get livreurJaiRecupere;

  /// No description provided for @livreurCodeRemise.
  ///
  /// In fr, this message translates to:
  /// **'Code de remise donné par le client'**
  String get livreurCodeRemise;

  /// No description provided for @livreurCodeIncorrect.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =0{Code incorrect. Plus aucun essai : appelez le restaurant.} =1{Code incorrect, 1 essai restant.} other{Code incorrect, {n} essais restants.}}'**
  String livreurCodeIncorrect(int n);

  /// No description provided for @livreurConfirmerLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer la livraison'**
  String get livreurConfirmerLivraison;

  /// No description provided for @livreurCourseTerminee.
  ///
  /// In fr, this message translates to:
  /// **'Course terminée · + {gain}'**
  String livreurCourseTerminee(String gain);

  /// No description provided for @livreurHistorique.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get livreurHistorique;

  /// No description provided for @livreurGains.
  ///
  /// In fr, this message translates to:
  /// **'Gains'**
  String get livreurGains;

  /// No description provided for @livreurEspecesEncaissees.
  ///
  /// In fr, this message translates to:
  /// **'Espèces reçues des clients : {montant}'**
  String livreurEspecesEncaissees(String montant);

  /// No description provided for @livreurParRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Par restaurant'**
  String get livreurParRestaurant;

  /// No description provided for @livreurNombreCourses.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 course} other{{n} courses}}'**
  String livreurNombreCourses(int n);

  /// No description provided for @livreurCoursesTerminees.
  ///
  /// In fr, this message translates to:
  /// **'Courses terminées'**
  String get livreurCoursesTerminees;

  /// No description provided for @livreurHistoriqueVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune course terminée sur cette période.'**
  String get livreurHistoriqueVide;

  /// No description provided for @livreurHistoriqueVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Vos livraisons apparaissent ici une fois remises.'**
  String get livreurHistoriqueVideAide;

  /// No description provided for @livreurMoyen.
  ///
  /// In fr, this message translates to:
  /// **'Moyen de transport'**
  String get livreurMoyen;

  /// No description provided for @livreurRestaurantsPartenaires.
  ///
  /// In fr, this message translates to:
  /// **'Restaurants partenaires'**
  String get livreurRestaurantsPartenaires;

  /// No description provided for @livreurAucunPartenaire.
  ///
  /// In fr, this message translates to:
  /// **'Aucun pour le moment.'**
  String get livreurAucunPartenaire;

  /// No description provided for @adminEspace.
  ///
  /// In fr, this message translates to:
  /// **'Administration'**
  String get adminEspace;

  /// No description provided for @adminTableauTitre.
  ///
  /// In fr, this message translates to:
  /// **'Tableau de bord'**
  String get adminTableauTitre;

  /// No description provided for @adminOngletTableau.
  ///
  /// In fr, this message translates to:
  /// **'Tableau'**
  String get adminOngletTableau;

  /// No description provided for @adminOngletRestaurants.
  ///
  /// In fr, this message translates to:
  /// **'Restaurants'**
  String get adminOngletRestaurants;

  /// No description provided for @adminOngletComptes.
  ///
  /// In fr, this message translates to:
  /// **'Comptes'**
  String get adminOngletComptes;

  /// No description provided for @adminOngletRapports.
  ///
  /// In fr, this message translates to:
  /// **'Rapports'**
  String get adminOngletRapports;

  /// No description provided for @adminTuileCommandes.
  ///
  /// In fr, this message translates to:
  /// **'Commandes'**
  String get adminTuileCommandes;

  /// No description provided for @adminTuileRestaurants.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =0{restaurants actifs} other{restaurants actifs · {n} en attente}}'**
  String adminTuileRestaurants(int n);

  /// No description provided for @adminTuileCommissions.
  ///
  /// In fr, this message translates to:
  /// **'Commissions'**
  String get adminTuileCommissions;

  /// No description provided for @adminATraiter.
  ///
  /// In fr, this message translates to:
  /// **'À traiter'**
  String get adminATraiter;

  /// No description provided for @adminRestaurantsAValider.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 restaurant à valider} other{{n} restaurants à valider}}'**
  String adminRestaurantsAValider(int n);

  /// No description provided for @adminLivreursAValider.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 livreur à valider} other{{n} livreurs à valider}}'**
  String adminLivreursAValider(int n);

  /// No description provided for @adminCommandesParStatut.
  ///
  /// In fr, this message translates to:
  /// **'Commandes par statut'**
  String get adminCommandesParStatut;

  /// No description provided for @adminStatutPrete.
  ///
  /// In fr, this message translates to:
  /// **'Prête'**
  String get adminStatutPrete;

  /// No description provided for @adminParMode.
  ///
  /// In fr, this message translates to:
  /// **'Par mode'**
  String get adminParMode;

  /// No description provided for @adminNombreCommandes.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 commande} other{{n} commandes}}'**
  String adminNombreCommandes(int n);

  /// No description provided for @adminVentesParJour.
  ///
  /// In fr, this message translates to:
  /// **'Chiffre d\'affaires par jour'**
  String get adminVentesParJour;

  /// No description provided for @adminRestaurantsTitre.
  ///
  /// In fr, this message translates to:
  /// **'Restaurants'**
  String get adminRestaurantsTitre;

  /// No description provided for @adminEnAttente.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get adminEnAttente;

  /// No description provided for @adminValides.
  ///
  /// In fr, this message translates to:
  /// **'Validés'**
  String get adminValides;

  /// No description provided for @adminSuspendus.
  ///
  /// In fr, this message translates to:
  /// **'Suspendus'**
  String get adminSuspendus;

  /// No description provided for @adminRefuses.
  ///
  /// In fr, this message translates to:
  /// **'Refusés'**
  String get adminRefuses;

  /// No description provided for @adminValider.
  ///
  /// In fr, this message translates to:
  /// **'Valider'**
  String get adminValider;

  /// No description provided for @adminValide.
  ///
  /// In fr, this message translates to:
  /// **'Validé'**
  String get adminValide;

  /// No description provided for @adminSuspendre.
  ///
  /// In fr, this message translates to:
  /// **'Suspendre'**
  String get adminSuspendre;

  /// No description provided for @adminReactiver.
  ///
  /// In fr, this message translates to:
  /// **'Réactiver'**
  String get adminReactiver;

  /// No description provided for @adminVoirAvis.
  ///
  /// In fr, this message translates to:
  /// **'Voir les avis'**
  String get adminVoirAvis;

  /// No description provided for @adminRefuserTitre.
  ///
  /// In fr, this message translates to:
  /// **'Refuser {nom}'**
  String adminRefuserTitre(String nom);

  /// No description provided for @adminSuspendreTitre.
  ///
  /// In fr, this message translates to:
  /// **'Suspendre {nom}'**
  String adminSuspendreTitre(String nom);

  /// No description provided for @adminMotifPieces.
  ///
  /// In fr, this message translates to:
  /// **'Pièces manquantes'**
  String get adminMotifPieces;

  /// No description provided for @adminMotifAdresse.
  ///
  /// In fr, this message translates to:
  /// **'Adresse introuvable'**
  String get adminMotifAdresse;

  /// No description provided for @adminMotifPlaintes.
  ///
  /// In fr, this message translates to:
  /// **'Plaintes répétées'**
  String get adminMotifPlaintes;

  /// No description provided for @adminMotifPieceIllisible.
  ///
  /// In fr, this message translates to:
  /// **'Pièce d\'identité illisible'**
  String get adminMotifPieceIllisible;

  /// No description provided for @adminMotifInjurieux.
  ///
  /// In fr, this message translates to:
  /// **'Propos injurieux'**
  String get adminMotifInjurieux;

  /// No description provided for @adminMotifHorsSujet.
  ///
  /// In fr, this message translates to:
  /// **'Hors sujet'**
  String get adminMotifHorsSujet;

  /// No description provided for @adminDecisionEnregistree.
  ///
  /// In fr, this message translates to:
  /// **'Décision enregistrée.'**
  String get adminDecisionEnregistree;

  /// No description provided for @adminRestaurantsVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucun restaurant dans cette liste.'**
  String get adminRestaurantsVide;

  /// No description provided for @adminRestaurantsVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les nouvelles inscriptions arrivent dans « En attente ».'**
  String get adminRestaurantsVideAide;

  /// No description provided for @adminComptesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Comptes'**
  String get adminComptesTitre;

  /// No description provided for @adminLivreurs.
  ///
  /// In fr, this message translates to:
  /// **'Livreurs'**
  String get adminLivreurs;

  /// No description provided for @adminAvis.
  ///
  /// In fr, this message translates to:
  /// **'Avis'**
  String get adminAvis;

  /// No description provided for @adminLivreursVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucun livreur dans cette liste.'**
  String get adminLivreursVide;

  /// No description provided for @adminLivreursVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les livreurs indépendants inscrits apparaissent ici.'**
  String get adminLivreursVideAide;

  /// No description provided for @adminAvisVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucun avis pour le moment.'**
  String get adminAvisVide;

  /// No description provided for @adminRapportsTitre.
  ///
  /// In fr, this message translates to:
  /// **'Rapports'**
  String get adminRapportsTitre;

  /// No description provided for @adminRapportGlobal.
  ///
  /// In fr, this message translates to:
  /// **'Rapport global'**
  String get adminRapportGlobal;

  /// No description provided for @adminAnnonce.
  ///
  /// In fr, this message translates to:
  /// **'Annonce'**
  String get adminAnnonce;

  /// No description provided for @adminAnnonceAide.
  ///
  /// In fr, this message translates to:
  /// **'Envoyée en notification, en français et en anglais selon la langue de chacun.'**
  String get adminAnnonceAide;

  /// No description provided for @adminCibleTous.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get adminCibleTous;

  /// No description provided for @adminCibleClients.
  ///
  /// In fr, this message translates to:
  /// **'Clients'**
  String get adminCibleClients;

  /// No description provided for @adminCibleRestaurateurs.
  ///
  /// In fr, this message translates to:
  /// **'Restaurateurs'**
  String get adminCibleRestaurateurs;

  /// No description provided for @adminCibleLivreurs.
  ///
  /// In fr, this message translates to:
  /// **'Livreurs'**
  String get adminCibleLivreurs;

  /// No description provided for @adminTitreFr.
  ///
  /// In fr, this message translates to:
  /// **'Titre (français)'**
  String get adminTitreFr;

  /// No description provided for @adminTitreEn.
  ///
  /// In fr, this message translates to:
  /// **'Titre (anglais)'**
  String get adminTitreEn;

  /// No description provided for @adminTexteFr.
  ///
  /// In fr, this message translates to:
  /// **'Texte (français)'**
  String get adminTexteFr;

  /// No description provided for @adminTexteEn.
  ///
  /// In fr, this message translates to:
  /// **'Texte (anglais)'**
  String get adminTexteEn;

  /// No description provided for @adminPublierAnnonce.
  ///
  /// In fr, this message translates to:
  /// **'Publier l\'annonce'**
  String get adminPublierAnnonce;

  /// No description provided for @adminAnnoncePubliee.
  ///
  /// In fr, this message translates to:
  /// **'Annonce publiée.'**
  String get adminAnnoncePubliee;

  /// No description provided for @proStatutLivree.
  ///
  /// In fr, this message translates to:
  /// **'Livrée'**
  String get proStatutLivree;

  /// No description provided for @proStatutAnnulee.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get proStatutAnnulee;

  /// No description provided for @adminStatutRecue.
  ///
  /// In fr, this message translates to:
  /// **'Reçue'**
  String get adminStatutRecue;

  /// No description provided for @adminStatutAcceptee.
  ///
  /// In fr, this message translates to:
  /// **'Acceptée'**
  String get adminStatutAcceptee;

  /// No description provided for @adminStatutEnPreparation.
  ///
  /// In fr, this message translates to:
  /// **'En préparation'**
  String get adminStatutEnPreparation;

  /// No description provided for @adminStatutEnRoute.
  ///
  /// In fr, this message translates to:
  /// **'En route'**
  String get adminStatutEnRoute;

  /// No description provided for @adminStatutServie.
  ///
  /// In fr, this message translates to:
  /// **'Servie'**
  String get adminStatutServie;

  /// No description provided for @adminStatutRefusee.
  ///
  /// In fr, this message translates to:
  /// **'Refusée'**
  String get adminStatutRefusee;

  /// No description provided for @adminReservations.
  ///
  /// In fr, this message translates to:
  /// **'Réservations'**
  String get adminReservations;

  /// No description provided for @adminUtilisateurs.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateurs'**
  String get adminUtilisateurs;

  /// No description provided for @adminRechercherCompte.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un compte'**
  String get adminRechercherCompte;

  /// No description provided for @adminRechercherCompteAide.
  ///
  /// In fr, this message translates to:
  /// **'Nom, téléphone ou e-mail'**
  String get adminRechercherCompteAide;

  /// No description provided for @adminTousRoles.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get adminTousRoles;

  /// No description provided for @adminSuspendreCompte.
  ///
  /// In fr, this message translates to:
  /// **'Suspendre le compte de {nom}'**
  String adminSuspendreCompte(String nom);

  /// No description provided for @adminMotifImpayes.
  ///
  /// In fr, this message translates to:
  /// **'Commandes non payées'**
  String get adminMotifImpayes;

  /// No description provided for @adminMotifComportement.
  ///
  /// In fr, this message translates to:
  /// **'Comportement abusif'**
  String get adminMotifComportement;

  /// No description provided for @adminMotifFauxCompte.
  ///
  /// In fr, this message translates to:
  /// **'Faux compte'**
  String get adminMotifFauxCompte;

  /// No description provided for @adminComptesVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucun compte trouvé'**
  String get adminComptesVide;

  /// No description provided for @adminComptesVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Changez le rôle ou la recherche.'**
  String get adminComptesVideAide;

  /// No description provided for @adminNombreComptes.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 compte} other{{n} comptes}}'**
  String adminNombreComptes(int n);

  /// No description provided for @adminVoirPlus.
  ///
  /// In fr, this message translates to:
  /// **'Voir plus'**
  String get adminVoirPlus;

  /// No description provided for @adminVous.
  ///
  /// In fr, this message translates to:
  /// **'vous'**
  String get adminVous;

  /// No description provided for @adminCompteSuspendu.
  ///
  /// In fr, this message translates to:
  /// **'Suspendu'**
  String get adminCompteSuspendu;

  /// No description provided for @adminInscritLe.
  ///
  /// In fr, this message translates to:
  /// **'Inscrit le {date}'**
  String adminInscritLe(String date);

  /// No description provided for @adminFiltreToutes.
  ///
  /// In fr, this message translates to:
  /// **'Toutes'**
  String get adminFiltreToutes;

  /// No description provided for @adminFiltreEchouees.
  ///
  /// In fr, this message translates to:
  /// **'Refusées ou annulées'**
  String get adminFiltreEchouees;

  /// No description provided for @adminCommandesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les commandes'**
  String get adminCommandesTitre;

  /// No description provided for @adminVoirCommandes.
  ///
  /// In fr, this message translates to:
  /// **'Voir tout'**
  String get adminVoirCommandes;

  /// No description provided for @adminRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Restaurant'**
  String get adminRestaurant;

  /// No description provided for @adminTousRestaurants.
  ///
  /// In fr, this message translates to:
  /// **'Tous les restaurants'**
  String get adminTousRestaurants;

  /// No description provided for @adminCommandesVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune commande sur cette période'**
  String get adminCommandesVide;

  /// No description provided for @adminCommandesVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une autre période, un autre statut ou un autre restaurant.'**
  String get adminCommandesVideAide;

  /// No description provided for @adminHistorique.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get adminHistorique;

  /// No description provided for @adminPaiementMomo.
  ///
  /// In fr, this message translates to:
  /// **'Mobile Money'**
  String get adminPaiementMomo;

  /// No description provided for @adminPaiementEspeces.
  ///
  /// In fr, this message translates to:
  /// **'Espèces'**
  String get adminPaiementEspeces;

  /// No description provided for @adminPaiementEnAttente.
  ///
  /// In fr, this message translates to:
  /// **'en attente'**
  String get adminPaiementEnAttente;

  /// No description provided for @adminPaiementReussi.
  ///
  /// In fr, this message translates to:
  /// **'payé'**
  String get adminPaiementReussi;

  /// No description provided for @adminPaiementEchoue.
  ///
  /// In fr, this message translates to:
  /// **'échoué'**
  String get adminPaiementEchoue;

  /// No description provided for @adminPaiementRembourse.
  ///
  /// In fr, this message translates to:
  /// **'remboursé'**
  String get adminPaiementRembourse;

  /// No description provided for @adminPaiementAEncaisser.
  ///
  /// In fr, this message translates to:
  /// **'à encaisser'**
  String get adminPaiementAEncaisser;

  /// No description provided for @livreurToutesCourses.
  ///
  /// In fr, this message translates to:
  /// **'Toutes mes courses'**
  String get livreurToutesCourses;

  /// No description provided for @livreurToutesCoursesVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les courses que vous acceptez, livrez ou qui sont annulées apparaissent ici.'**
  String get livreurToutesCoursesVideAide;

  /// No description provided for @livreurFiltreLivrees.
  ///
  /// In fr, this message translates to:
  /// **'Livrées'**
  String get livreurFiltreLivrees;

  /// No description provided for @livreurFiltreAnnulees.
  ///
  /// In fr, this message translates to:
  /// **'Annulées'**
  String get livreurFiltreAnnulees;

  /// No description provided for @proRapportEnregistre.
  ///
  /// In fr, this message translates to:
  /// **'Rapport enregistré : {nom}'**
  String proRapportEnregistre(String nom);

  /// No description provided for @proPartager.
  ///
  /// In fr, this message translates to:
  /// **'Partager'**
  String get proPartager;

  /// No description provided for @erreurCompteSuspendu.
  ///
  /// In fr, this message translates to:
  /// **'Ce compte est suspendu. Contactez l\'équipe Dschang Saveurs.'**
  String get erreurCompteSuspendu;

  /// No description provided for @actionAfficher.
  ///
  /// In fr, this message translates to:
  /// **'Afficher le mot de passe'**
  String get actionAfficher;

  /// No description provided for @actionMasquer.
  ///
  /// In fr, this message translates to:
  /// **'Masquer le mot de passe'**
  String get actionMasquer;

  /// No description provided for @actionChangerNumero.
  ///
  /// In fr, this message translates to:
  /// **'Changer de numéro'**
  String get actionChangerNumero;

  /// No description provided for @actionCreerMonCompte.
  ///
  /// In fr, this message translates to:
  /// **'Créer mon compte'**
  String get actionCreerMonCompte;

  /// No description provided for @actionCreerUnCompte.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get actionCreerUnCompte;

  /// No description provided for @actionRecevoirCode.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir le code par SMS'**
  String get actionRecevoirCode;

  /// No description provided for @adminModifierRoles.
  ///
  /// In fr, this message translates to:
  /// **'Rôles'**
  String get adminModifierRoles;

  /// No description provided for @adminRoleAdminSoiMeme.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne pouvez pas retirer votre propre rôle administrateur.'**
  String get adminRoleAdminSoiMeme;

  /// No description provided for @adminRoleAideAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Gère les comptes, les restaurants et les rapports.'**
  String get adminRoleAideAdmin;

  /// No description provided for @adminRoleAideClient.
  ///
  /// In fr, this message translates to:
  /// **'Toujours actif : chaque compte peut commander et réserver.'**
  String get adminRoleAideClient;

  /// No description provided for @adminRoleAideLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Livre les commandes (profil livreur à compléter).'**
  String get adminRoleAideLivreur;

  /// No description provided for @adminRoleAideRestaurateur.
  ///
  /// In fr, this message translates to:
  /// **'Gère un restaurant (à inscrire puis valider).'**
  String get adminRoleAideRestaurateur;

  /// No description provided for @adminRolesDe.
  ///
  /// In fr, this message translates to:
  /// **'Rôles de {nom}'**
  String adminRolesDe(String nom);

  /// No description provided for @adminRolesEffet.
  ///
  /// In fr, this message translates to:
  /// **'Le compte voit ses nouveaux rôles dans les 15 minutes, ou à sa prochaine connexion.'**
  String get adminRolesEffet;

  /// No description provided for @adminRolesEnregistres.
  ///
  /// In fr, this message translates to:
  /// **'Rôles mis à jour.'**
  String get adminRolesEnregistres;

  /// No description provided for @aideMotDePasse.
  ///
  /// In fr, this message translates to:
  /// **'8 caractères minimum'**
  String get aideMotDePasse;

  /// No description provided for @authAccroche.
  ///
  /// In fr, this message translates to:
  /// **'Les saveurs de Dschang, à portée de main.'**
  String get authAccroche;

  /// No description provided for @authAtoutCommander.
  ///
  /// In fr, this message translates to:
  /// **'Commandez dans les restaurants de votre quartier, livrés ou à emporter.'**
  String get authAtoutCommander;

  /// No description provided for @authAtoutReserver.
  ///
  /// In fr, this message translates to:
  /// **'Réservez votre table en quelques secondes.'**
  String get authAtoutReserver;

  /// No description provided for @authAtoutPayer.
  ///
  /// In fr, this message translates to:
  /// **'Payez par MTN MoMo ou Orange Money.'**
  String get authAtoutPayer;

  /// No description provided for @champCodeSms.
  ///
  /// In fr, this message translates to:
  /// **'Code reçu par SMS (6 chiffres)'**
  String get champCodeSms;

  /// No description provided for @champNom.
  ///
  /// In fr, this message translates to:
  /// **'Nom complet'**
  String get champNom;

  /// No description provided for @champRequis.
  ///
  /// In fr, this message translates to:
  /// **'Champ requis'**
  String get champRequis;

  /// No description provided for @champTelephoneFacultatif.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone (facultatif)'**
  String get champTelephoneFacultatif;

  /// No description provided for @compteActionInscrireRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Inscrire mon restaurant'**
  String get compteActionInscrireRestaurant;

  /// No description provided for @compteDevenirRestaurateur.
  ///
  /// In fr, this message translates to:
  /// **'Devenir restaurateur'**
  String get compteDevenirRestaurateur;

  /// No description provided for @compteDevenirRestaurateurTexte.
  ///
  /// In fr, this message translates to:
  /// **'Vous gardez votre compte client et ouvrez un espace restaurateur. Votre restaurant sera visible des clients une fois validé par l\'équipe.'**
  String get compteDevenirRestaurateurTexte;

  /// No description provided for @compteModifierNom.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon nom'**
  String get compteModifierNom;

  /// No description provided for @compteRejoindre.
  ///
  /// In fr, this message translates to:
  /// **'Rejoindre Dschang Saveurs'**
  String get compteRejoindre;

  /// No description provided for @connexionAide.
  ///
  /// In fr, this message translates to:
  /// **'Avec Google ou un code reçu par e-mail.'**
  String get connexionAide;

  /// No description provided for @connexionCodeEnvoye.
  ///
  /// In fr, this message translates to:
  /// **'Code envoyé au {telephone}. Il est valable 5 minutes.'**
  String connexionCodeEnvoye(String telephone);

  /// No description provided for @connexionParSms.
  ///
  /// In fr, this message translates to:
  /// **'Par SMS'**
  String get connexionParSms;

  /// No description provided for @connexionPasDeCompte.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de compte ?'**
  String get connexionPasDeCompte;

  /// No description provided for @connexionPremiereFois.
  ///
  /// In fr, this message translates to:
  /// **'Première connexion avec ce numéro : indiquez votre nom pour créer votre compte client.'**
  String get connexionPremiereFois;

  /// No description provided for @erreurEmailFormat.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez une adresse e-mail valide, par exemple nom@exemple.cm.'**
  String get erreurEmailFormat;

  /// No description provided for @erreurIdentifiantsVides.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre e-mail et votre mot de passe.'**
  String get erreurIdentifiantsVides;

  /// No description provided for @erreurMotDePasseCourt.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe doit faire au moins 8 caractères.'**
  String get erreurMotDePasseCourt;

  /// No description provided for @erreurTelephoneFormat.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez les 9 chiffres du numéro, par exemple 690 12 34 56.'**
  String get erreurTelephoneFormat;

  /// No description provided for @erreurTelephoneRequis.
  ///
  /// In fr, this message translates to:
  /// **'Le téléphone est requis pour les livreurs.'**
  String get erreurTelephoneRequis;

  /// No description provided for @espaceAller.
  ///
  /// In fr, this message translates to:
  /// **'Aller à l\'espace {espace}'**
  String espaceAller(String espace);

  /// No description provided for @espaceRetourClient.
  ///
  /// In fr, this message translates to:
  /// **'Retour à l\'espace client'**
  String get espaceRetourClient;

  /// No description provided for @espacesAide.
  ///
  /// In fr, this message translates to:
  /// **'Un seul compte : commandez comme client et gérez votre activité.'**
  String get espacesAide;

  /// No description provided for @espacesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Mes espaces'**
  String get espacesTitre;

  /// No description provided for @inscriptionClientAide.
  ///
  /// In fr, this message translates to:
  /// **'Commander et réserver'**
  String get inscriptionClientAide;

  /// No description provided for @inscriptionClientSuite.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez aussi devenir restaurateur ou livreur plus tard, depuis votre profil.'**
  String get inscriptionClientSuite;

  /// No description provided for @inscriptionDejaUnCompte.
  ///
  /// In fr, this message translates to:
  /// **'Déjà un compte ?'**
  String get inscriptionDejaUnCompte;

  /// No description provided for @inscriptionJeSuis.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez le type de compte.'**
  String get inscriptionJeSuis;

  /// No description provided for @inscriptionLivreurAide.
  ///
  /// In fr, this message translates to:
  /// **'Livrer les commandes'**
  String get inscriptionLivreurAide;

  /// No description provided for @inscriptionLivreurSuite.
  ///
  /// In fr, this message translates to:
  /// **'Votre profil livreur sera vérifié par l\'équipe avant vos premières courses.'**
  String get inscriptionLivreurSuite;

  /// No description provided for @inscriptionRestaurateurAide.
  ///
  /// In fr, this message translates to:
  /// **'Gérer mon restaurant'**
  String get inscriptionRestaurateurAide;

  /// No description provided for @inscriptionRestaurateurSuite.
  ///
  /// In fr, this message translates to:
  /// **'Juste après, vous inscrirez votre restaurant. Il apparaîtra aux clients une fois validé par l\'équipe.'**
  String get inscriptionRestaurateurSuite;

  /// No description provided for @inscriptionTitre.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get inscriptionTitre;

  /// No description provided for @livreurActionEnvoyer.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer ma demande'**
  String get livreurActionEnvoyer;

  /// No description provided for @livreurBandeauEnAttente.
  ///
  /// In fr, this message translates to:
  /// **'Votre profil livreur est en attente de validation par l\'équipe. Vous recevrez des courses dès qu\'il sera validé.'**
  String get livreurBandeauEnAttente;

  /// No description provided for @livreurBandeauRefuse.
  ///
  /// In fr, this message translates to:
  /// **'Votre demande de livreur a été refusée. Contactez l\'équipe Dschang Saveurs pour en savoir plus.'**
  String get livreurBandeauRefuse;

  /// No description provided for @livreurBandeauSuspendu.
  ///
  /// In fr, this message translates to:
  /// **'Votre profil livreur est suspendu. Contactez l\'équipe Dschang Saveurs.'**
  String get livreurBandeauSuspendu;

  /// No description provided for @livreurDevenirAide.
  ///
  /// In fr, this message translates to:
  /// **'Livrez les commandes des restaurants de Dschang. L\'équipe vérifie chaque profil avant les premières courses.'**
  String get livreurDevenirAide;

  /// No description provided for @livreurDevenirTitre.
  ///
  /// In fr, this message translates to:
  /// **'Devenir livreur'**
  String get livreurDevenirTitre;

  /// No description provided for @restoActionSoumettre.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer pour validation'**
  String get restoActionSoumettre;

  /// No description provided for @restoBandeauEnAttente.
  ///
  /// In fr, this message translates to:
  /// **'{nom} est en attente de validation par l\'équipe. Préparez déjà votre carte : elle sera visible dès la validation.'**
  String restoBandeauEnAttente(String nom);

  /// No description provided for @restoBandeauRefuse.
  ///
  /// In fr, this message translates to:
  /// **'{nom} n\'a pas été validé. Corrigez sa fiche depuis le profil puis contactez l\'équipe.'**
  String restoBandeauRefuse(String nom);

  /// No description provided for @restoBandeauSuspendu.
  ///
  /// In fr, this message translates to:
  /// **'{nom} est suspendu et n\'apparaît plus aux clients. Contactez l\'équipe Dschang Saveurs.'**
  String restoBandeauSuspendu(String nom);

  /// No description provided for @restoChampAdresse.
  ///
  /// In fr, this message translates to:
  /// **'Adresse'**
  String get restoChampAdresse;

  /// No description provided for @restoChampAdresseExemple.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Marché A, face à la pharmacie'**
  String get restoChampAdresseExemple;

  /// No description provided for @restoChampCuisines.
  ///
  /// In fr, this message translates to:
  /// **'Cuisines'**
  String get restoChampCuisines;

  /// No description provided for @restoChampFraisLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Frais de livraison'**
  String get restoChampFraisLivraison;

  /// No description provided for @restoChampHoraires.
  ///
  /// In fr, this message translates to:
  /// **'Jours et horaires d\'ouverture'**
  String get restoChampHoraires;

  /// No description provided for @restoChampNom.
  ///
  /// In fr, this message translates to:
  /// **'Nom du restaurant'**
  String get restoChampNom;

  /// No description provided for @restoChampQuartier.
  ///
  /// In fr, this message translates to:
  /// **'Quartier'**
  String get restoChampQuartier;

  /// No description provided for @restoChampServices.
  ///
  /// In fr, this message translates to:
  /// **'Services proposés'**
  String get restoChampServices;

  /// No description provided for @restoEnregistre.
  ///
  /// In fr, this message translates to:
  /// **'Fiche du restaurant enregistrée.'**
  String get restoEnregistre;

  /// No description provided for @restoFermeture.
  ///
  /// In fr, this message translates to:
  /// **'Fermeture'**
  String get restoFermeture;

  /// No description provided for @restoFormulaireIncomplet.
  ///
  /// In fr, this message translates to:
  /// **'Il manque encore : {champs}.'**
  String restoFormulaireIncomplet(String champs);

  /// No description provided for @restoInscrireAide.
  ///
  /// In fr, this message translates to:
  /// **'Présentez votre restaurant. L\'équipe le vérifie puis le rend visible aux clients de Dschang.'**
  String get restoInscrireAide;

  /// No description provided for @restoInscrireTitre.
  ///
  /// In fr, this message translates to:
  /// **'Inscrire mon restaurant'**
  String get restoInscrireTitre;

  /// No description provided for @restoMonRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Mon restaurant'**
  String get restoMonRestaurant;

  /// No description provided for @restoMonRestaurantAide.
  ///
  /// In fr, this message translates to:
  /// **'Photos, vidéo, cuisines, horaires et services'**
  String get restoMonRestaurantAide;

  /// No description provided for @restoOuverture.
  ///
  /// In fr, this message translates to:
  /// **'Ouverture'**
  String get restoOuverture;

  /// No description provided for @actionChangerEmail.
  ///
  /// In fr, this message translates to:
  /// **'Changer d\'e-mail'**
  String get actionChangerEmail;

  /// No description provided for @actionContinuerGoogle.
  ///
  /// In fr, this message translates to:
  /// **'Continuer avec Google'**
  String get actionContinuerGoogle;

  /// No description provided for @actionModifierInformations.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mes informations'**
  String get actionModifierInformations;

  /// No description provided for @actionRecevoirMonCode.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir mon code'**
  String get actionRecevoirMonCode;

  /// No description provided for @actionRenvoyerCode.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le code'**
  String get actionRenvoyerCode;

  /// No description provided for @champCodeEmail.
  ///
  /// In fr, this message translates to:
  /// **'Code reçu par e-mail'**
  String get champCodeEmail;

  /// No description provided for @champNumeroMobileMoney.
  ///
  /// In fr, this message translates to:
  /// **'Numéro Mobile Money'**
  String get champNumeroMobileMoney;

  /// No description provided for @connexionMotDePasseAide.
  ///
  /// In fr, this message translates to:
  /// **'Réservé aux comptes qui ont un mot de passe, comme l\'administrateur.'**
  String get connexionMotDePasseAide;

  /// No description provided for @connexionParEmail.
  ///
  /// In fr, this message translates to:
  /// **'Code par e-mail'**
  String get connexionParEmail;

  /// No description provided for @connexionParMotDePasse.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get connexionParMotDePasse;

  /// No description provided for @connexionPremiereFoisEmail.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de compte avec cet e-mail ? Indiquez votre nom pour créer votre compte client.'**
  String get connexionPremiereFoisEmail;

  /// No description provided for @erreurGoogle.
  ///
  /// In fr, this message translates to:
  /// **'La connexion Google a échoué. Réessayez ou utilisez un code par e-mail.'**
  String get erreurGoogle;

  /// No description provided for @motDePasseChanger.
  ///
  /// In fr, this message translates to:
  /// **'Changer mon mot de passe'**
  String get motDePasseChanger;

  /// No description provided for @motDePasseActuel.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe actuel'**
  String get motDePasseActuel;

  /// No description provided for @motDePasseNouveau.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau mot de passe'**
  String get motDePasseNouveau;

  /// No description provided for @motDePasseConfirmation.
  ///
  /// In fr, this message translates to:
  /// **'Répéter le nouveau mot de passe'**
  String get motDePasseConfirmation;

  /// No description provided for @motDePasseAfficher.
  ///
  /// In fr, this message translates to:
  /// **'Afficher les mots de passe'**
  String get motDePasseAfficher;

  /// No description provided for @motDePasseActuelRequis.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre mot de passe actuel.'**
  String get motDePasseActuelRequis;

  /// No description provided for @motDePasseDifferents.
  ///
  /// In fr, this message translates to:
  /// **'Les deux nouveaux mots de passe sont différents.'**
  String get motDePasseDifferents;

  /// No description provided for @motDePasseChange.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe changé. Vos autres appareils sont déconnectés.'**
  String get motDePasseChange;

  /// No description provided for @erreurMotDePasseIncorrect.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe actuel est incorrect.'**
  String get erreurMotDePasseIncorrect;

  /// No description provided for @motDePasseLongueur.
  ///
  /// In fr, this message translates to:
  /// **'{min} caractères minimum'**
  String motDePasseLongueur(int min);

  /// No description provided for @motDePasseTropCourt.
  ///
  /// In fr, this message translates to:
  /// **'Le nouveau mot de passe doit avoir au moins {min} caractères.'**
  String motDePasseTropCourt(int min);

  /// No description provided for @erreurMotDePasseRequis.
  ///
  /// In fr, this message translates to:
  /// **'Ce compte se connecte uniquement avec son mot de passe.'**
  String get erreurMotDePasseRequis;

  /// No description provided for @googleNonConfigure.
  ///
  /// In fr, this message translates to:
  /// **'La connexion Google n\'est pas encore configurée sur cette version de l\'application.'**
  String get googleNonConfigure;

  /// No description provided for @inscriptionAdresseFacultative.
  ///
  /// In fr, this message translates to:
  /// **'Adresse ou repère (facultatif)'**
  String get inscriptionAdresseFacultative;

  /// No description provided for @inscriptionEmailAide.
  ///
  /// In fr, this message translates to:
  /// **'Nous vous enverrons un code à 6 chiffres pour confirmer.'**
  String get inscriptionEmailAide;

  /// No description provided for @inscriptionFormulaireIncomplet.
  ///
  /// In fr, this message translates to:
  /// **'Complétez les champs obligatoires avant de continuer.'**
  String get inscriptionFormulaireIncomplet;

  /// No description provided for @inscriptionGoogleCompleter.
  ///
  /// In fr, this message translates to:
  /// **'Complétez d\'abord les champs de votre rôle, puis continuez avec Google.'**
  String get inscriptionGoogleCompleter;

  /// No description provided for @inscriptionQuartierFacultatif.
  ///
  /// In fr, this message translates to:
  /// **'Quartier (facultatif)'**
  String get inscriptionQuartierFacultatif;

  /// No description provided for @livreurChampCni.
  ///
  /// In fr, this message translates to:
  /// **'N° de carte d\'identité (CNI)'**
  String get livreurChampCni;

  /// No description provided for @livreurChampImmatriculation.
  ///
  /// In fr, this message translates to:
  /// **'Immatriculation de la moto (facultatif)'**
  String get livreurChampImmatriculation;

  /// No description provided for @livreurChampPermis.
  ///
  /// In fr, this message translates to:
  /// **'N° de permis de conduire (facultatif)'**
  String get livreurChampPermis;

  /// No description provided for @livreurChampUrgenceNom.
  ///
  /// In fr, this message translates to:
  /// **'Nom d\'un proche à prévenir'**
  String get livreurChampUrgenceNom;

  /// No description provided for @livreurChampUrgenceTel.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone du proche'**
  String get livreurChampUrgenceTel;

  /// No description provided for @livreurChampZones.
  ///
  /// In fr, this message translates to:
  /// **'Quartiers où vous livrez'**
  String get livreurChampZones;

  /// No description provided for @livreurErreurCni.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez le numéro de votre carte d\'identité.'**
  String get livreurErreurCni;

  /// No description provided for @livreurErreurZones.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez au moins un quartier.'**
  String get livreurErreurZones;

  /// No description provided for @livreurMomoAide.
  ///
  /// In fr, this message translates to:
  /// **'La plateforme y envoie vos gains.'**
  String get livreurMomoAide;

  /// No description provided for @livreurPaiementAide.
  ///
  /// In fr, this message translates to:
  /// **'Le numéro sur lequel vous voulez être payé.'**
  String get livreurPaiementAide;

  /// No description provided for @livreurPhotoCni.
  ///
  /// In fr, this message translates to:
  /// **'Photo de la CNI'**
  String get livreurPhotoCni;

  /// No description provided for @livreurPhotoProfil.
  ///
  /// In fr, this message translates to:
  /// **'Photo de vous'**
  String get livreurPhotoProfil;

  /// No description provided for @livreurPhotosAide.
  ///
  /// In fr, this message translates to:
  /// **'Votre photo aide les clients à vous reconnaître. La photo de la CNI n\'est visible que par l\'administrateur.'**
  String get livreurPhotosAide;

  /// No description provided for @livreurSectionIdentite.
  ///
  /// In fr, this message translates to:
  /// **'Identité et véhicule'**
  String get livreurSectionIdentite;

  /// No description provided for @livreurSectionPaiement.
  ///
  /// In fr, this message translates to:
  /// **'Paiement'**
  String get livreurSectionPaiement;

  /// No description provided for @livreurSectionUrgence.
  ///
  /// In fr, this message translates to:
  /// **'En cas d\'urgence'**
  String get livreurSectionUrgence;

  /// No description provided for @operateurMtn.
  ///
  /// In fr, this message translates to:
  /// **'MTN Mobile Money'**
  String get operateurMtn;

  /// No description provided for @operateurOrange.
  ///
  /// In fr, this message translates to:
  /// **'Orange Money'**
  String get operateurOrange;

  /// No description provided for @ou.
  ///
  /// In fr, this message translates to:
  /// **'ou'**
  String get ou;

  /// No description provided for @photoAppareil.
  ///
  /// In fr, this message translates to:
  /// **'Prendre une photo'**
  String get photoAppareil;

  /// No description provided for @photoGalerie.
  ///
  /// In fr, this message translates to:
  /// **'Choisir dans la galerie'**
  String get photoGalerie;

  /// No description provided for @photoRetirer.
  ///
  /// In fr, this message translates to:
  /// **'Retirer la photo'**
  String get photoRetirer;

  /// No description provided for @restoFormulaireFormats.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez le format du WhatsApp, de l\'e-mail ou du numéro Mobile Money.'**
  String get restoFormulaireFormats;

  /// No description provided for @restoSectionPhotos.
  ///
  /// In fr, this message translates to:
  /// **'Photos'**
  String get restoSectionPhotos;

  /// No description provided for @restoPhotosAide.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez votre logo et quelques photos de la salle ou des plats. La première photo sert de couverture.'**
  String get restoPhotosAide;

  /// No description provided for @restoLogo.
  ///
  /// In fr, this message translates to:
  /// **'Logo'**
  String get restoLogo;

  /// No description provided for @restoPhotoCouverture.
  ///
  /// In fr, this message translates to:
  /// **'Couverture'**
  String get restoPhotoCouverture;

  /// No description provided for @restoAjouterPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une photo'**
  String get restoAjouterPhoto;

  /// No description provided for @restoSectionContact.
  ///
  /// In fr, this message translates to:
  /// **'Contact'**
  String get restoSectionContact;

  /// No description provided for @restoChampWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'WhatsApp (facultatif)'**
  String get restoChampWhatsapp;

  /// No description provided for @restoChampEmail.
  ///
  /// In fr, this message translates to:
  /// **'E-mail du restaurant (facultatif)'**
  String get restoChampEmail;

  /// No description provided for @restoSectionResponsable.
  ///
  /// In fr, this message translates to:
  /// **'Responsable'**
  String get restoSectionResponsable;

  /// No description provided for @restoPriveAide.
  ///
  /// In fr, this message translates to:
  /// **'Visible seulement par vous et l\'administrateur.'**
  String get restoPriveAide;

  /// No description provided for @restoChampResponsable.
  ///
  /// In fr, this message translates to:
  /// **'Nom du responsable'**
  String get restoChampResponsable;

  /// No description provided for @restoFonctionProprietaire.
  ///
  /// In fr, this message translates to:
  /// **'Propriétaire'**
  String get restoFonctionProprietaire;

  /// No description provided for @restoFonctionGerant.
  ///
  /// In fr, this message translates to:
  /// **'Gérant'**
  String get restoFonctionGerant;

  /// No description provided for @restoSectionPapiers.
  ///
  /// In fr, this message translates to:
  /// **'Papiers de l\'entreprise'**
  String get restoSectionPapiers;

  /// No description provided for @restoPapiersAide.
  ///
  /// In fr, this message translates to:
  /// **'Facultatif, mais accélère la validation. Visible seulement par vous et l\'administrateur.'**
  String get restoPapiersAide;

  /// No description provided for @restoChampCni.
  ///
  /// In fr, this message translates to:
  /// **'N° de CNI (facultatif)'**
  String get restoChampCni;

  /// No description provided for @restoAideCni.
  ///
  /// In fr, this message translates to:
  /// **'Information sensible : écrivez NA si vous ne souhaitez pas la donner.'**
  String get restoAideCni;

  /// No description provided for @restoChampNiu.
  ///
  /// In fr, this message translates to:
  /// **'NIU, numéro d\'identifiant unique (facultatif)'**
  String get restoChampNiu;

  /// No description provided for @restoAideNiu.
  ///
  /// In fr, this message translates to:
  /// **'Pas de NIU ? Écrivez NA ou laissez vide.'**
  String get restoAideNiu;

  /// No description provided for @adminNiu.
  ///
  /// In fr, this message translates to:
  /// **'NIU : {valeur}'**
  String adminNiu(String valeur);

  /// No description provided for @adminCniFournie.
  ///
  /// In fr, this message translates to:
  /// **'CNI : fournie'**
  String get adminCniFournie;

  /// No description provided for @adminCniNa.
  ///
  /// In fr, this message translates to:
  /// **'CNI : NA'**
  String get adminCniNa;

  /// No description provided for @restoChampRccm.
  ///
  /// In fr, this message translates to:
  /// **'N° RCCM (registre du commerce)'**
  String get restoChampRccm;

  /// No description provided for @restoAideRccm.
  ///
  /// In fr, this message translates to:
  /// **'Pas de registre du commerce ? Écrivez NA, l\'administrateur examinera votre dossier.'**
  String get restoAideRccm;

  /// No description provided for @adminRccm.
  ///
  /// In fr, this message translates to:
  /// **'RCCM : {valeur}'**
  String adminRccm(String valeur);

  /// No description provided for @adminRccmNa.
  ///
  /// In fr, this message translates to:
  /// **'RCCM : NA (pas de registre du commerce, à examiner)'**
  String get adminRccmNa;

  /// No description provided for @adminRccmVide.
  ///
  /// In fr, this message translates to:
  /// **'RCCM : non renseigné'**
  String get adminRccmVide;

  /// No description provided for @restoSectionEncaissement.
  ///
  /// In fr, this message translates to:
  /// **'Encaissement Mobile Money'**
  String get restoSectionEncaissement;

  /// No description provided for @restoEncaissementAide.
  ///
  /// In fr, this message translates to:
  /// **'Le compte sur lequel vous recevez l\'argent des commandes.'**
  String get restoEncaissementAide;

  /// No description provided for @restoChampTitulaire.
  ///
  /// In fr, this message translates to:
  /// **'Nom du titulaire du compte'**
  String get restoChampTitulaire;

  /// No description provided for @restoPhotoPlat.
  ///
  /// In fr, this message translates to:
  /// **'Photo du plat'**
  String get restoPhotoPlat;

  /// No description provided for @connexionCodeEmailEnvoye.
  ///
  /// In fr, this message translates to:
  /// **'Code envoyé à {email}. Il est valable 10 minutes.'**
  String connexionCodeEmailEnvoye(String email);

  /// No description provided for @photoAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter : {libelle}'**
  String photoAjouter(String libelle);

  /// No description provided for @photoChanger.
  ///
  /// In fr, this message translates to:
  /// **'Changer : {libelle}'**
  String photoChanger(String libelle);

  /// No description provided for @restoPhotoNumero.
  ///
  /// In fr, this message translates to:
  /// **'Photo {numero}'**
  String restoPhotoNumero(int numero);

  /// No description provided for @travaillerTitre.
  ///
  /// In fr, this message translates to:
  /// **'Demander à travailler avec un restaurant'**
  String get travaillerTitre;

  /// No description provided for @travaillerAide.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un restaurant : le restaurateur reçoit votre demande et peut l\'accepter. Vous verrez alors ses courses.'**
  String get travaillerAide;

  /// No description provided for @travaillerAttenteValidation.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez envoyer des demandes dès que votre profil sera validé par l\'équipe.'**
  String get travaillerAttenteValidation;

  /// No description provided for @travaillerMessageFacultatif.
  ///
  /// In fr, this message translates to:
  /// **'Message au restaurateur (facultatif)'**
  String get travaillerMessageFacultatif;

  /// No description provided for @travaillerActionEnvoyer.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer la demande'**
  String get travaillerActionEnvoyer;

  /// No description provided for @travaillerActionDemander.
  ///
  /// In fr, this message translates to:
  /// **'Demander'**
  String get travaillerActionDemander;

  /// No description provided for @travaillerDemandeEnvoyee.
  ///
  /// In fr, this message translates to:
  /// **'Demande envoyée au restaurant.'**
  String get travaillerDemandeEnvoyee;

  /// No description provided for @travaillerStatutDemandee.
  ///
  /// In fr, this message translates to:
  /// **'Demande envoyée'**
  String get travaillerStatutDemandee;

  /// No description provided for @travaillerStatutAcceptee.
  ///
  /// In fr, this message translates to:
  /// **'Partenaire'**
  String get travaillerStatutAcceptee;

  /// No description provided for @travaillerStatutRefusee.
  ///
  /// In fr, this message translates to:
  /// **'Refusée'**
  String get travaillerStatutRefusee;

  /// No description provided for @travaillerStatutTerminee.
  ///
  /// In fr, this message translates to:
  /// **'Terminée'**
  String get travaillerStatutTerminee;

  /// No description provided for @travaillerDemandeTitre.
  ///
  /// In fr, this message translates to:
  /// **'Travailler avec {nom}'**
  String travaillerDemandeTitre(String nom);

  /// No description provided for @cuisineAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un type'**
  String get cuisineAjouter;

  /// No description provided for @cuisineAjouterTitre.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un type de cuisine'**
  String get cuisineAjouterTitre;

  /// No description provided for @cuisineChampNom.
  ///
  /// In fr, this message translates to:
  /// **'Type de cuisine'**
  String get cuisineChampNom;

  /// No description provided for @cuisineChampExemple.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Sénégalaise'**
  String get cuisineChampExemple;

  /// No description provided for @cuisineErreurNom.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez un nom de 2 à 40 lettres, par exemple « Sénégalaise ».'**
  String get cuisineErreurNom;

  /// No description provided for @erreurFichierTropLourd.
  ///
  /// In fr, this message translates to:
  /// **'Cette vidéo dépasse 20 Mo. Choisissez-en une plus courte, ou envoyez-la-vous sur WhatsApp pour l\'alléger.'**
  String get erreurFichierTropLourd;

  /// No description provided for @erreurVideoInvalide.
  ///
  /// In fr, this message translates to:
  /// **'Ce format de vidéo n\'est pas pris en charge. Choisissez une vidéo MP4, MOV ou WebM.'**
  String get erreurVideoInvalide;

  /// No description provided for @erreurTropDeCuisines.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà ajouté 20 types de cuisine. Choisissez parmi ceux de la liste.'**
  String get erreurTropDeCuisines;

  /// No description provided for @galerieFermer.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get galerieFermer;

  /// No description provided for @galeriePrecedent.
  ///
  /// In fr, this message translates to:
  /// **'Précédent'**
  String get galeriePrecedent;

  /// No description provided for @galerieSuivant.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get galerieSuivant;

  /// No description provided for @photoMettreEnCouverture.
  ///
  /// In fr, this message translates to:
  /// **'Mettre en couverture'**
  String get photoMettreEnCouverture;

  /// No description provided for @restoMaFiche.
  ///
  /// In fr, this message translates to:
  /// **'Ma fiche'**
  String get restoMaFiche;

  /// No description provided for @restoMaFicheAide.
  ///
  /// In fr, this message translates to:
  /// **'Photos, vidéo et types de cuisine'**
  String get restoMaFicheAide;

  /// No description provided for @videoSection.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo (facultatif)'**
  String get videoSection;

  /// No description provided for @videoAide.
  ///
  /// In fr, this message translates to:
  /// **'Montrez la salle, la cuisine ou un plat. Les clients la lancent depuis votre fiche.'**
  String get videoAide;

  /// No description provided for @videoAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une vidéo'**
  String get videoAjouter;

  /// No description provided for @videoChanger.
  ///
  /// In fr, this message translates to:
  /// **'Changer la vidéo'**
  String get videoChanger;

  /// No description provided for @videoRetirer.
  ///
  /// In fr, this message translates to:
  /// **'Retirer la vidéo'**
  String get videoRetirer;

  /// No description provided for @videoRegarder.
  ///
  /// In fr, this message translates to:
  /// **'Regarder la vidéo'**
  String get videoRegarder;

  /// No description provided for @videoFilmer.
  ///
  /// In fr, this message translates to:
  /// **'Filmer'**
  String get videoFilmer;

  /// No description provided for @videoLimite.
  ///
  /// In fr, this message translates to:
  /// **'20 Mo au maximum, environ 10 secondes en HD'**
  String get videoLimite;

  /// No description provided for @videoLecture.
  ///
  /// In fr, this message translates to:
  /// **'Lire'**
  String get videoLecture;

  /// No description provided for @videoPause.
  ///
  /// In fr, this message translates to:
  /// **'Mettre en pause'**
  String get videoPause;

  /// No description provided for @videoIllisible.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de lire la vidéo.'**
  String get videoIllisible;

  /// No description provided for @videoEnvoi.
  ///
  /// In fr, this message translates to:
  /// **'Envoi de la vidéo : {pourcent} %'**
  String videoEnvoi(int pourcent);

  /// No description provided for @galerieOuvrir.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir la photo {numero} sur {total}'**
  String galerieOuvrir(int numero, int total);

  /// No description provided for @notificationsToutLire.
  ///
  /// In fr, this message translates to:
  /// **'Tout marquer comme lu'**
  String get notificationsToutLire;

  /// No description provided for @notificationsAujourdhui.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd\'hui'**
  String get notificationsAujourdhui;

  /// No description provided for @notificationsHier.
  ///
  /// In fr, this message translates to:
  /// **'Hier'**
  String get notificationsHier;

  /// No description provided for @notificationsPlusTot.
  ///
  /// In fr, this message translates to:
  /// **'Plus tôt'**
  String get notificationsPlusTot;

  /// No description provided for @notificationsInstant.
  ///
  /// In fr, this message translates to:
  /// **'À l\'instant'**
  String get notificationsInstant;

  /// No description provided for @notificationsVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune notification'**
  String get notificationsVide;

  /// No description provided for @notificationsVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Vos commandes, réservations et annonces apparaîtront ici.'**
  String get notificationsVideAide;

  /// No description provided for @notificationsNonLue.
  ///
  /// In fr, this message translates to:
  /// **'Non lue'**
  String get notificationsNonLue;

  /// No description provided for @notificationsAlertesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Être prévenu dans le navigateur'**
  String get notificationsAlertesTitre;

  /// No description provided for @notificationsAlertesAide.
  ///
  /// In fr, this message translates to:
  /// **'Recevez une alerte même quand vous regardez un autre onglet.'**
  String get notificationsAlertesAide;

  /// No description provided for @notificationsAlertesActiver.
  ///
  /// In fr, this message translates to:
  /// **'Activer les alertes'**
  String get notificationsAlertesActiver;

  /// No description provided for @notificationsAlertesActivees.
  ///
  /// In fr, this message translates to:
  /// **'Alertes activées sur ce navigateur.'**
  String get notificationsAlertesActivees;

  /// No description provided for @notificationsAlertesRefusees.
  ///
  /// In fr, this message translates to:
  /// **'Les alertes sont bloquées pour ce site. Vous pouvez les autoriser dans les réglages du navigateur.'**
  String get notificationsAlertesRefusees;

  /// No description provided for @notificationsNombre.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 notification non lue} other{{n} notifications non lues}}'**
  String notificationsNombre(int n);

  /// No description provided for @notificationsIlYA.
  ///
  /// In fr, this message translates to:
  /// **'Il y a {n} min'**
  String notificationsIlYA(int n);

  /// No description provided for @notificationsNouvelles.
  ///
  /// In fr, this message translates to:
  /// **'{n} nouvelles notifications'**
  String notificationsNouvelles(int n);

  /// No description provided for @carteTitre.
  ///
  /// In fr, this message translates to:
  /// **'Restaurants proches'**
  String get carteTitre;

  /// No description provided for @carteVoirCarte.
  ///
  /// In fr, this message translates to:
  /// **'Voir sur la carte'**
  String get carteVoirCarte;

  /// No description provided for @carteMaPosition.
  ///
  /// In fr, this message translates to:
  /// **'Ma position'**
  String get carteMaPosition;

  /// No description provided for @carteAucunRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Aucun restaurant n\'a encore indiqué sa position sur la carte.'**
  String get carteAucunRestaurant;

  /// No description provided for @carteAideDistances.
  ///
  /// In fr, this message translates to:
  /// **'Touchez « Ma position » pour voir les distances.'**
  String get carteAideDistances;

  /// No description provided for @carteHorsZone.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes loin de Dschang : la carte reste centrée sur la ville.'**
  String get carteHorsZone;

  /// No description provided for @carteAttribution.
  ///
  /// In fr, this message translates to:
  /// **'© OpenStreetMap'**
  String get carteAttribution;

  /// No description provided for @distanceMetres.
  ///
  /// In fr, this message translates to:
  /// **'{metres} m'**
  String distanceMetres(String metres);

  /// No description provided for @distanceKm.
  ///
  /// In fr, this message translates to:
  /// **'{km} km'**
  String distanceKm(String km);

  /// No description provided for @localisationDesactivee.
  ///
  /// In fr, this message translates to:
  /// **'La localisation est coupée. Activez-la dans les réglages du téléphone.'**
  String get localisationDesactivee;

  /// No description provided for @localisationRefusee.
  ///
  /// In fr, this message translates to:
  /// **'Sans votre autorisation, l\'app ne peut pas vous situer.'**
  String get localisationRefusee;

  /// No description provided for @localisationBloquee.
  ///
  /// In fr, this message translates to:
  /// **'La localisation est bloquée pour l\'app. Autorisez-la dans les réglages.'**
  String get localisationBloquee;

  /// No description provided for @localisationIndisponible.
  ///
  /// In fr, this message translates to:
  /// **'Position introuvable. Réessayez à l\'extérieur ou placez le repère à la main.'**
  String get localisationIndisponible;

  /// No description provided for @actionOuvrirReglages.
  ///
  /// In fr, this message translates to:
  /// **'Réglages'**
  String get actionOuvrirReglages;

  /// No description provided for @positionLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Position sur la carte (facultatif)'**
  String get positionLivraison;

  /// No description provided for @positionLivraisonAide.
  ///
  /// In fr, this message translates to:
  /// **'Aide le livreur à vous trouver.'**
  String get positionLivraisonAide;

  /// No description provided for @positionResto.
  ///
  /// In fr, this message translates to:
  /// **'Position sur la carte'**
  String get positionResto;

  /// No description provided for @positionRestoAide.
  ///
  /// In fr, this message translates to:
  /// **'Obligatoire. Placez le repère sur votre restaurant : les clients et les livreurs vous trouveront.'**
  String get positionRestoAide;

  /// No description provided for @positionChoisie.
  ///
  /// In fr, this message translates to:
  /// **'Position enregistrée'**
  String get positionChoisie;

  /// No description provided for @positionPlacer.
  ///
  /// In fr, this message translates to:
  /// **'Placer'**
  String get positionPlacer;

  /// No description provided for @positionChoisirTitre.
  ///
  /// In fr, this message translates to:
  /// **'Placer le repère'**
  String get positionChoisirTitre;

  /// No description provided for @positionChoisirAide.
  ///
  /// In fr, this message translates to:
  /// **'Déplacez la carte pour mettre le repère au bon endroit.'**
  String get positionChoisirAide;

  /// No description provided for @positionConfirmer.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer cette position'**
  String get positionConfirmer;

  /// No description provided for @horairesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Horaires d\'ouverture'**
  String get horairesTitre;

  /// No description provided for @horairesAide.
  ///
  /// In fr, this message translates to:
  /// **'Obligatoire. Activez chaque jour où vous êtes ouvert, puis choisissez les heures.'**
  String get horairesAide;

  /// No description provided for @horairesToutPareil.
  ///
  /// In fr, this message translates to:
  /// **'Tous les jours comme {jour}'**
  String horairesToutPareil(String jour);

  /// No description provided for @horairesLendemain.
  ///
  /// In fr, this message translates to:
  /// **'Le lendemain'**
  String get horairesLendemain;

  /// No description provided for @horaires24h.
  ///
  /// In fr, this message translates to:
  /// **'Ouvert 24 h'**
  String get horaires24h;

  /// No description provided for @horairesAjouterPause.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une pause'**
  String get horairesAjouterPause;

  /// No description provided for @horairesRetirerPause.
  ///
  /// In fr, this message translates to:
  /// **'Retirer la pause'**
  String get horairesRetirerPause;

  /// No description provided for @horairesConflit.
  ///
  /// In fr, this message translates to:
  /// **'Deux plages horaires du même jour se chevauchent.'**
  String get horairesConflit;

  /// No description provided for @positionHorsVille.
  ///
  /// In fr, this message translates to:
  /// **'Ce point est trop loin de Dschang. Placez le repère sur votre restaurant.'**
  String get positionHorsVille;

  /// No description provided for @restoBandeauIncomplet.
  ///
  /// In fr, this message translates to:
  /// **'La fiche de {nom} est incomplète. À ajouter : {champs}.'**
  String restoBandeauIncomplet(String nom, String champs);

  /// No description provided for @actionRetirer.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get actionRetirer;

  /// No description provided for @suiviLivreurSurCarte.
  ///
  /// In fr, this message translates to:
  /// **'Position du livreur à {heure}'**
  String suiviLivreurSurCarte(String heure);

  /// No description provided for @suiviCodeRemise.
  ///
  /// In fr, this message translates to:
  /// **'Votre code de remise'**
  String get suiviCodeRemise;

  /// No description provided for @suiviCodeRemiseAide.
  ///
  /// In fr, this message translates to:
  /// **'Donnez-le au livreur seulement quand vous avez reçu votre commande.'**
  String get suiviCodeRemiseAide;

  /// No description provided for @suiviCodeRemiseAttente.
  ///
  /// In fr, this message translates to:
  /// **'Chargement du code. Vérifiez votre connexion s\'il ne s\'affiche pas.'**
  String get suiviCodeRemiseAttente;

  /// No description provided for @suiviLivreurAttente.
  ///
  /// In fr, this message translates to:
  /// **'La position du livreur s\'affichera ici dès qu\'il la partage.'**
  String get suiviLivreurAttente;

  /// No description provided for @repereVous.
  ///
  /// In fr, this message translates to:
  /// **'Vous'**
  String get repereVous;

  /// No description provided for @repereLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Livreur'**
  String get repereLivreur;

  /// No description provided for @repereClient.
  ///
  /// In fr, this message translates to:
  /// **'Client'**
  String get repereClient;

  /// No description provided for @partageActif.
  ///
  /// In fr, this message translates to:
  /// **'Le client voit votre position pendant cette course, tant que l\'app reste ouverte.'**
  String get partageActif;

  /// No description provided for @partageInactif.
  ///
  /// In fr, this message translates to:
  /// **'Votre position n\'est pas partagée avec le client.'**
  String get partageInactif;

  /// No description provided for @partageActiver.
  ///
  /// In fr, this message translates to:
  /// **'Partager'**
  String get partageActiver;

  /// No description provided for @aideTitre.
  ///
  /// In fr, this message translates to:
  /// **'Aide'**
  String get aideTitre;

  /// No description provided for @aideCompte.
  ///
  /// In fr, this message translates to:
  /// **'Compte et confidentialité'**
  String get aideCompte;

  /// No description provided for @aideContact.
  ///
  /// In fr, this message translates to:
  /// **'Nous contacter'**
  String get aideContact;

  /// No description provided for @aideCommanderQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment commander ?'**
  String get aideCommanderQ;

  /// No description provided for @aideCommanderR.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrez un restaurant, ajoutez des plats au panier, puis choisissez la livraison, le retrait ou le service sur place, selon ce que le restaurant propose.'**
  String get aideCommanderR;

  /// No description provided for @aidePayerQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment payer ?'**
  String get aidePayerQ;

  /// No description provided for @aidePayerR.
  ///
  /// In fr, this message translates to:
  /// **'Par MTN Mobile Money ou Orange Money : confirmez le paiement sur votre téléphone avec votre code secret. Ne donnez jamais ce code secret à personne. Vous pouvez aussi payer en espèces, une fois tous les 2 achats payés en ligne et reçus.'**
  String get aidePayerR;

  /// No description provided for @aideSuivreQ.
  ///
  /// In fr, this message translates to:
  /// **'Où en est ma commande ?'**
  String get aideSuivreQ;

  /// No description provided for @aideSuivreR.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrez l\'onglet Commandes puis votre commande. Le suivi montre chaque étape et, quand le livreur la partage, sa position sur la carte.'**
  String get aideSuivreR;

  /// No description provided for @aideCodeQ.
  ///
  /// In fr, this message translates to:
  /// **'À quoi sert le code de remise ?'**
  String get aideCodeQ;

  /// No description provided for @aideCodeR.
  ///
  /// In fr, this message translates to:
  /// **'Ce code à 4 chiffres s\'affiche dans le suivi d\'une livraison. Donnez-le au livreur seulement quand vous avez votre commande : il confirme qu\'elle vous a bien été remise.'**
  String get aideCodeR;

  /// No description provided for @aideReserverQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment réserver ou annuler une table ?'**
  String get aideReserverQ;

  /// No description provided for @aideReserverR.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrez la fiche d\'un restaurant qui accepte les réservations, puis choisissez la date, l\'heure, le nombre de personnes et le type de table. Vous payez la réservation par Mobile Money, puis le restaurant confirme. Pour annuler, ouvrez l\'onglet Réservations : la somme payée n\'est pas remboursée, sauf si c\'est le restaurant qui refuse ou annule.'**
  String get aideReserverR;

  /// No description provided for @aideProchesQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment trouver un restaurant proche ?'**
  String get aideProchesQ;

  /// No description provided for @aideProchesR.
  ///
  /// In fr, this message translates to:
  /// **'Touchez l\'icône de carte sur l\'accueil, puis « Ma position ». Les restaurants sont triés du plus proche au plus éloigné.'**
  String get aideProchesR;

  /// No description provided for @aideRestoValidationQ.
  ///
  /// In fr, this message translates to:
  /// **'Quand mon restaurant sera-t-il visible ?'**
  String get aideRestoValidationQ;

  /// No description provided for @aideRestoValidationR.
  ///
  /// In fr, this message translates to:
  /// **'Dès qu\'un administrateur l\'a validé. En attendant, vous pouvez déjà préparer votre carte et vos photos.'**
  String get aideRestoValidationR;

  /// No description provided for @aideRestoCarteQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment modifier ma carte ?'**
  String get aideRestoCarteQ;

  /// No description provided for @aideRestoCarteR.
  ///
  /// In fr, this message translates to:
  /// **'Dans l\'onglet Carte, ajoutez, modifiez ou supprimez un plat, avec son prix et sa photo.'**
  String get aideRestoCarteR;

  /// No description provided for @aideRestoPositionQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment apparaître sur la carte de la ville ?'**
  String get aideRestoPositionQ;

  /// No description provided for @aideRestoPositionR.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrez la fiche de votre restaurant depuis votre profil et placez son repère à son emplacement exact.'**
  String get aideRestoPositionR;

  /// No description provided for @aideRestoLivreurQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment travailler avec un livreur ?'**
  String get aideRestoLivreurQ;

  /// No description provided for @aideRestoLivreurR.
  ///
  /// In fr, this message translates to:
  /// **'Les demandes des livreurs arrivent dans l\'onglet Livreurs. Acceptez-les, puis confiez-leur vos commandes en livraison.'**
  String get aideRestoLivreurR;

  /// No description provided for @aideLivreurValidationQ.
  ///
  /// In fr, this message translates to:
  /// **'Quand puis-je commencer ?'**
  String get aideLivreurValidationQ;

  /// No description provided for @aideLivreurValidationR.
  ///
  /// In fr, this message translates to:
  /// **'Dès qu\'un administrateur a validé votre dossier. Passez ensuite en ligne pour recevoir des courses.'**
  String get aideLivreurValidationR;

  /// No description provided for @aideLivreurRestaurantQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment travailler avec un restaurant ?'**
  String get aideLivreurRestaurantQ;

  /// No description provided for @aideLivreurRestaurantR.
  ///
  /// In fr, this message translates to:
  /// **'Depuis votre profil, envoyez une demande au restaurant de votre choix. Il l\'accepte ou la refuse.'**
  String get aideLivreurRestaurantR;

  /// No description provided for @aideLivreurPositionQ.
  ///
  /// In fr, this message translates to:
  /// **'Le client voit-il ma position ?'**
  String get aideLivreurPositionQ;

  /// No description provided for @aideLivreurPositionR.
  ///
  /// In fr, this message translates to:
  /// **'Seulement si vous touchez « Partager » pendant une course, et tant que l\'app reste ouverte. La position est effacée à la fin de la course.'**
  String get aideLivreurPositionR;

  /// No description provided for @aideLivreurCodeQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment confirmer une livraison ?'**
  String get aideLivreurCodeQ;

  /// No description provided for @aideLivreurCodeR.
  ///
  /// In fr, this message translates to:
  /// **'Remettez la commande, demandez au client son code à 4 chiffres, puis saisissez-le dans la course. Le client le trouve dans le suivi de sa commande.'**
  String get aideLivreurCodeR;

  /// No description provided for @aideAdminValiderQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment valider un restaurant ou un livreur ?'**
  String get aideAdminValiderQ;

  /// No description provided for @aideAdminValiderR.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrez Restaurants, ou Comptes puis Livreurs, vérifiez le dossier, puis validez-le ou refusez-le avec un motif.'**
  String get aideAdminValiderR;

  /// No description provided for @aideAdminRolesQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment changer les rôles d\'un compte ?'**
  String get aideAdminRolesQ;

  /// No description provided for @aideAdminRolesR.
  ///
  /// In fr, this message translates to:
  /// **'Dans Comptes, cherchez la personne, puis touchez Rôles.'**
  String get aideAdminRolesR;

  /// No description provided for @aideConnexionQ.
  ///
  /// In fr, this message translates to:
  /// **'Je n\'ai pas reçu mon code de connexion'**
  String get aideConnexionQ;

  /// No description provided for @aideConnexionR.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez l\'adresse saisie et le dossier des courriers indésirables, puis demandez un nouveau code. Un code reçu par e-mail est valable 10 minutes.'**
  String get aideConnexionR;

  /// No description provided for @aideLangueQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment changer la langue ?'**
  String get aideLangueQ;

  /// No description provided for @aideLangueR.
  ///
  /// In fr, this message translates to:
  /// **'Dans votre profil, touchez FR ou EN.'**
  String get aideLangueR;

  /// No description provided for @aidePositionQ.
  ///
  /// In fr, this message translates to:
  /// **'Que faites-vous de ma position ?'**
  String get aidePositionQ;

  /// No description provided for @aidePositionR.
  ///
  /// In fr, this message translates to:
  /// **'Elle sert à calculer les distances sur votre appareil. Elle n\'est envoyée que si vous l\'ajoutez à une adresse de livraison, si vous la partagez pendant une course ou si vous signalez un problème de remise.'**
  String get aidePositionR;

  /// No description provided for @aProposTitre.
  ///
  /// In fr, this message translates to:
  /// **'À propos de l\'application'**
  String get aProposTitre;

  /// No description provided for @aProposTexte.
  ///
  /// In fr, this message translates to:
  /// **'Dschang Saveurs réunit les restaurants de Dschang dans une seule application : commander, se faire livrer, retirer sur place ou réserver une table.'**
  String get aProposTexte;

  /// No description provided for @aProposRoles.
  ///
  /// In fr, this message translates to:
  /// **'Les restaurateurs y gèrent leur carte et leurs commandes, et les livreurs leurs courses.'**
  String get aProposRoles;

  /// No description provided for @aProposCarte.
  ///
  /// In fr, this message translates to:
  /// **'Carte : © contributeurs OpenStreetMap'**
  String get aProposCarte;

  /// No description provided for @aProposLicences.
  ///
  /// In fr, this message translates to:
  /// **'Licences des logiciels utilisés'**
  String get aProposLicences;

  /// No description provided for @creditsPhotosTitre.
  ///
  /// In fr, this message translates to:
  /// **'Photos d\'exemple : crédits'**
  String get creditsPhotosTitre;

  /// No description provided for @creditsPhotosTexte.
  ///
  /// In fr, this message translates to:
  /// **'Ces photos de Wikimedia Commons servent d\'exemples pour des restaurants et des plats. Elles montrent des plats ressemblants et ont été recadrées et réduites. Touchez une photo pour voir son auteur.'**
  String get creditsPhotosTexte;

  /// No description provided for @connexionCodeRempli.
  ///
  /// In fr, this message translates to:
  /// **'Le code a été rempli pour vous. Touchez le bouton pour continuer.'**
  String get connexionCodeRempli;

  /// No description provided for @accesRapide.
  ///
  /// In fr, this message translates to:
  /// **'Accès rapide'**
  String get accesRapide;

  /// No description provided for @accesRapideAide.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un espace à découvrir.'**
  String get accesRapideAide;

  /// No description provided for @aProposVersion.
  ///
  /// In fr, this message translates to:
  /// **'Version {version}'**
  String aProposVersion(String version);

  /// No description provided for @reglesConditions.
  ///
  /// In fr, this message translates to:
  /// **'Conditions d\'utilisation'**
  String get reglesConditions;

  /// No description provided for @reglesConfidentialite.
  ///
  /// In fr, this message translates to:
  /// **'Politique de confidentialité'**
  String get reglesConfidentialite;

  /// No description provided for @reglesVersion.
  ///
  /// In fr, this message translates to:
  /// **'Version du {date}'**
  String reglesVersion(String date);

  /// No description provided for @accordConditions.
  ///
  /// In fr, this message translates to:
  /// **'J\'accepte les conditions d\'utilisation et j\'ai lu la politique de confidentialité.'**
  String get accordConditions;

  /// No description provided for @accordAge.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai 18 ans ou plus, ou l\'accord de mon parent ou tuteur.'**
  String get accordAge;

  /// No description provided for @accordManquant.
  ///
  /// In fr, this message translates to:
  /// **'Cochez les deux cases pour créer votre compte.'**
  String get accordManquant;

  /// No description provided for @accordTitreCreation.
  ///
  /// In fr, this message translates to:
  /// **'Avant de créer votre compte'**
  String get accordTitreCreation;

  /// No description provided for @accordTitre.
  ///
  /// In fr, this message translates to:
  /// **'Nos conditions d\'utilisation'**
  String get accordTitre;

  /// No description provided for @accordTexte.
  ///
  /// In fr, this message translates to:
  /// **'Pour continuer, lisez et acceptez les conditions et la politique de confidentialité en vigueur.'**
  String get accordTexte;

  /// No description provided for @accordAction.
  ///
  /// In fr, this message translates to:
  /// **'Accepter et continuer'**
  String get accordAction;

  /// No description provided for @erreurConditions.
  ///
  /// In fr, this message translates to:
  /// **'Acceptez les conditions d\'utilisation en vigueur pour continuer.'**
  String get erreurConditions;

  /// No description provided for @suppressionTitre.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get suppressionTitre;

  /// No description provided for @suppressionTexte.
  ///
  /// In fr, this message translates to:
  /// **'La suppression est définitive. Vous pourrez créer un nouveau compte plus tard, mais rien ne sera récupéré.'**
  String get suppressionTexte;

  /// No description provided for @suppressionEfface.
  ///
  /// In fr, this message translates to:
  /// **'Ce qui est effacé'**
  String get suppressionEfface;

  /// No description provided for @suppressionEffaceTexte.
  ///
  /// In fr, this message translates to:
  /// **'Votre nom, votre e-mail, votre téléphone, vos adresses, vos photos et papiers, vos notifications, vos commentaires et le texte de vos avis. Vos réservations à venir sont annulées. Si vous avez un restaurant, il disparaît de l\'application avec ses photos et ses papiers.'**
  String get suppressionEffaceTexte;

  /// No description provided for @suppressionGarde.
  ///
  /// In fr, this message translates to:
  /// **'Ce qui est gardé, sans votre nom'**
  String get suppressionGarde;

  /// No description provided for @suppressionGardeTexte.
  ///
  /// In fr, this message translates to:
  /// **'Le montant, la date et le quartier des commandes et des livraisons, la date et le nombre de personnes des réservations, les notes données, et le numéro de paiement masqué. Ces lignes servent à la comptabilité des restaurants.'**
  String get suppressionGardeTexte;

  /// No description provided for @suppressionConnexion.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous, puis revenez sur cette page depuis votre profil pour supprimer votre compte.'**
  String get suppressionConnexion;

  /// No description provided for @suppressionAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Un compte administrateur ne se supprime pas ici. Un autre administrateur doit d\'abord lui retirer ce rôle.'**
  String get suppressionAdmin;

  /// No description provided for @suppressionConfirmer.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement votre compte ?'**
  String get suppressionConfirmer;

  /// No description provided for @suppressionAction.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement'**
  String get suppressionAction;

  /// No description provided for @suppressionFaite.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte est supprimé.'**
  String get suppressionFaite;

  /// No description provided for @erreurSuppressionEnCours.
  ///
  /// In fr, this message translates to:
  /// **'Une commande ou une livraison est encore en cours. Réessayez quand elle sera terminée.'**
  String get erreurSuppressionEnCours;

  /// No description provided for @reservationAutreDate.
  ///
  /// In fr, this message translates to:
  /// **'Autre date'**
  String get reservationAutreDate;

  /// No description provided for @reservationVosInfos.
  ///
  /// In fr, this message translates to:
  /// **'Vos coordonnées'**
  String get reservationVosInfos;

  /// No description provided for @reservationVosInfosAide.
  ///
  /// In fr, this message translates to:
  /// **'Le restaurant les utilise pour vous accueillir et vous appeler en cas de besoin.'**
  String get reservationVosInfosAide;

  /// No description provided for @reservationNom.
  ///
  /// In fr, this message translates to:
  /// **'Réservation au nom de'**
  String get reservationNom;

  /// No description provided for @reservationCompleterInfos.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez un nom et un numéro de téléphone valide.'**
  String get reservationCompleterInfos;

  /// No description provided for @reservationRapideAnniversaire.
  ///
  /// In fr, this message translates to:
  /// **'Anniversaire'**
  String get reservationRapideAnniversaire;

  /// No description provided for @reservationRapideBebe.
  ///
  /// In fr, this message translates to:
  /// **'Chaise bébé'**
  String get reservationRapideBebe;

  /// No description provided for @reservationRapideTerrasse.
  ///
  /// In fr, this message translates to:
  /// **'En terrasse'**
  String get reservationRapideTerrasse;

  /// No description provided for @reservationRapideAcces.
  ///
  /// In fr, this message translates to:
  /// **'Accès fauteuil roulant'**
  String get reservationRapideAcces;

  /// No description provided for @reservationTable.
  ///
  /// In fr, this message translates to:
  /// **'Table : {table}'**
  String reservationTable(String table);

  /// No description provided for @reservationMessageResto.
  ///
  /// In fr, this message translates to:
  /// **'Message du restaurant : {message}'**
  String reservationMessageResto(String message);

  /// No description provided for @reservationAuNom.
  ///
  /// In fr, this message translates to:
  /// **'Au nom de {nom}'**
  String reservationAuNom(String nom);

  /// No description provided for @reservationVoirResto.
  ///
  /// In fr, this message translates to:
  /// **'Voir le restaurant'**
  String get reservationVoirResto;

  /// No description provided for @restoReservationsBilan.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =0{Aucune réservation active} =1{1 réservation} other{{n} réservations}} · {personnes, plural, =0{0 personne} =1{1 personne} other{{personnes} personnes}}'**
  String restoReservationsBilan(int n, int personnes);

  /// No description provided for @restoReservationsAConfirmer.
  ///
  /// In fr, this message translates to:
  /// **'{n} à confirmer'**
  String restoReservationsAConfirmer(int n);

  /// No description provided for @restoPlacesPrises.
  ///
  /// In fr, this message translates to:
  /// **'Places prises par heure'**
  String get restoPlacesPrises;

  /// No description provided for @restoAppelerClient.
  ///
  /// In fr, this message translates to:
  /// **'Appeler {telephone}'**
  String restoAppelerClient(String telephone);

  /// No description provided for @restoConfirmerReservation.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer la réservation'**
  String get restoConfirmerReservation;

  /// No description provided for @restoRefuserReservation.
  ///
  /// In fr, this message translates to:
  /// **'Refuser la réservation'**
  String get restoRefuserReservation;

  /// No description provided for @restoTableFacultatif.
  ///
  /// In fr, this message translates to:
  /// **'Table (facultatif)'**
  String get restoTableFacultatif;

  /// No description provided for @restoTableExemple.
  ///
  /// In fr, this message translates to:
  /// **'ex. Table 4, terrasse'**
  String get restoTableExemple;

  /// No description provided for @restoMessageFacultatif.
  ///
  /// In fr, this message translates to:
  /// **'Message au client (facultatif)'**
  String get restoMessageFacultatif;

  /// No description provided for @restoRefusComplet.
  ///
  /// In fr, this message translates to:
  /// **'Nous sommes complets à cette heure.'**
  String get restoRefusComplet;

  /// No description provided for @restoRefusFerme.
  ///
  /// In fr, this message translates to:
  /// **'Le restaurant est fermé ce jour-là.'**
  String get restoRefusFerme;

  /// No description provided for @restoRefusAutreHeure.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une autre heure, s\'il vous plaît.'**
  String get restoRefusAutreHeure;

  /// No description provided for @restoPlacesErreur.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez un nombre de places d\'au moins 1.'**
  String get restoPlacesErreur;

  /// No description provided for @adminCreerCompte.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get adminCreerCompte;

  /// No description provided for @adminModifierCompte.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le compte'**
  String get adminModifierCompte;

  /// No description provided for @adminSupprimerCompte.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le compte'**
  String get adminSupprimerCompte;

  /// No description provided for @adminCompteCree.
  ///
  /// In fr, this message translates to:
  /// **'Compte de {nom} créé.'**
  String adminCompteCree(String nom);

  /// No description provided for @adminCompteModifie.
  ///
  /// In fr, this message translates to:
  /// **'Compte mis à jour.'**
  String get adminCompteModifie;

  /// No description provided for @adminCompteSupprime.
  ///
  /// In fr, this message translates to:
  /// **'Compte supprimé.'**
  String get adminCompteSupprime;

  /// No description provided for @adminCompteNomRequis.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez le nom de la personne.'**
  String get adminCompteNomRequis;

  /// No description provided for @adminCompteContactRequis.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez un téléphone ou un e-mail : il sert à se connecter.'**
  String get adminCompteContactRequis;

  /// No description provided for @adminCompteAdminEmail.
  ///
  /// In fr, this message translates to:
  /// **'Un administrateur a besoin d\'un e-mail pour se connecter.'**
  String get adminCompteAdminEmail;

  /// No description provided for @adminCompteAide.
  ///
  /// In fr, this message translates to:
  /// **'La personne se connecte avec un code reçu sur ce téléphone ou cet e-mail, puis accepte elle-même les conditions.'**
  String get adminCompteAide;

  /// No description provided for @adminCompteAideAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Un administrateur se connecte avec son e-mail et ce mot de passe.'**
  String get adminCompteAideAdmin;

  /// No description provided for @adminCompteModifierAide.
  ///
  /// In fr, this message translates to:
  /// **'Changer le téléphone ou l\'e-mail déconnecte la personne : elle se reconnecte avec le nouveau contact.'**
  String get adminCompteModifierAide;

  /// No description provided for @adminSupprimerTitre.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le compte de {nom} ?'**
  String adminSupprimerTitre(String nom);

  /// No description provided for @adminSupprimerTexte.
  ///
  /// In fr, this message translates to:
  /// **'C\'est définitif. Le nom, les contacts, les adresses, les photos, les papiers, les commentaires et le texte des avis sont effacés, et les réservations à venir sont annulées. Les montants et les dates restent, sans nom, pour la comptabilité. Pour bloquer un compte sans rien effacer, suspendez-le.'**
  String get adminSupprimerTexte;

  /// No description provided for @adminSupprimerResto.
  ///
  /// In fr, this message translates to:
  /// **'Son restaurant disparaît aussi de l\'application, avec ses photos et ses papiers.'**
  String get adminSupprimerResto;

  /// No description provided for @adminSupprimerAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Retirez d\'abord le rôle administrateur de ce compte, puis supprimez-le.'**
  String get adminSupprimerAdmin;

  /// No description provided for @adminRembourseLigne.
  ///
  /// In fr, this message translates to:
  /// **'Remboursé aux clients : {montant}. Commissions gardées sur ces commandes : {commission}.'**
  String adminRembourseLigne(String montant, String commission);

  /// No description provided for @ventesNet.
  ///
  /// In fr, this message translates to:
  /// **'Net pour le restaurant'**
  String get ventesNet;

  /// No description provided for @ventesCommissions.
  ///
  /// In fr, this message translates to:
  /// **'Commissions de la plateforme'**
  String get ventesCommissions;

  /// No description provided for @ventesDontRemboursees.
  ///
  /// In fr, this message translates to:
  /// **'dont commandes remboursées'**
  String get ventesDontRemboursees;

  /// No description provided for @ventesRembourse.
  ///
  /// In fr, this message translates to:
  /// **'Remboursé aux clients'**
  String get ventesRembourse;

  /// No description provided for @ventesNetAide.
  ///
  /// In fr, this message translates to:
  /// **'Ventes terminées moins commissions : 7,5 % du prix des plats payés en ligne, rien sur les espèces. Si vous refusez ou annulez une commande payée, le client est remboursé en entier et la commission reste à votre charge. S\'il annule, vous ne payez rien.'**
  String get ventesNetAide;

  /// No description provided for @restoRefusPayee.
  ///
  /// In fr, this message translates to:
  /// **'Cette commande est déjà payée. Le client sera remboursé de {montant} et la commission de la plateforme restera à votre charge.'**
  String restoRefusPayee(String montant);

  /// No description provided for @suiviRemboursementEnCours.
  ///
  /// In fr, this message translates to:
  /// **'Remboursement de {montant} en cours sur votre Mobile Money.'**
  String suiviRemboursementEnCours(String montant);

  /// No description provided for @suiviAnnuler.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la commande'**
  String get suiviAnnuler;

  /// No description provided for @suiviAnnulerTitre.
  ///
  /// In fr, this message translates to:
  /// **'Annuler cette commande ?'**
  String get suiviAnnulerTitre;

  /// No description provided for @suiviAnnulerTexte.
  ///
  /// In fr, this message translates to:
  /// **'C\'est gratuit tant que le restaurant ne l\'a pas acceptée. Si vous avez payé par Mobile Money, vous êtes remboursé en entier.'**
  String get suiviAnnulerTexte;

  /// No description provided for @suiviGarder.
  ///
  /// In fr, this message translates to:
  /// **'Garder la commande'**
  String get suiviGarder;

  /// No description provided for @suiviAnnuleeMotif.
  ///
  /// In fr, this message translates to:
  /// **'Annulée par le client'**
  String get suiviAnnuleeMotif;

  /// No description provided for @erreurReservationNonPayable.
  ///
  /// In fr, this message translates to:
  /// **'Cette réservation ne peut plus être payée. Faites une nouvelle demande.'**
  String get erreurReservationNonPayable;

  /// No description provided for @erreurTypeTable.
  ///
  /// In fr, this message translates to:
  /// **'Ce type de table n\'est plus proposé. Choisissez-en un autre.'**
  String get erreurTypeTable;

  /// No description provided for @reservationTypeTable.
  ///
  /// In fr, this message translates to:
  /// **'Type de table'**
  String get reservationTypeTable;

  /// No description provided for @reservationTypeTableAide.
  ///
  /// In fr, this message translates to:
  /// **'Le prix est le même quel que soit le nombre de personnes.'**
  String get reservationTypeTableAide;

  /// No description provided for @reservationTypePlaces.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =0{Complet} =1{1 place restante} other{{n} places restantes}}'**
  String reservationTypePlaces(int n);

  /// No description provided for @reservationTypeCapacite.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 place} other{{n} places}}'**
  String reservationTypeCapacite(int n);

  /// No description provided for @reservationHeureFin.
  ///
  /// In fr, this message translates to:
  /// **'à {heure}'**
  String reservationHeureFin(String heure);

  /// No description provided for @reservationChoisirType.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un type de table'**
  String get reservationChoisirType;

  /// No description provided for @actionReserverPayer.
  ///
  /// In fr, this message translates to:
  /// **'Réserver et payer {montant}'**
  String actionReserverPayer(String montant);

  /// No description provided for @reservationNonRemboursee.
  ///
  /// In fr, this message translates to:
  /// **'Si vous annulez, la réservation n\'est pas remboursée. Si le restaurant refuse ou annule, vous êtes remboursé en entier.'**
  String get reservationNonRemboursee;

  /// No description provided for @reservationPayerTitre.
  ///
  /// In fr, this message translates to:
  /// **'Payer la réservation'**
  String get reservationPayerTitre;

  /// No description provided for @reservationPayerAvant.
  ///
  /// In fr, this message translates to:
  /// **'À payer avant {heure}, sinon la demande est annulée.'**
  String reservationPayerAvant(String heure);

  /// No description provided for @reservationValiderTelephone.
  ///
  /// In fr, this message translates to:
  /// **'Validez le paiement sur votre téléphone'**
  String get reservationValiderTelephone;

  /// No description provided for @reservationValiderTelephoneAide.
  ///
  /// In fr, this message translates to:
  /// **'Entrez votre code Mobile Money quand l\'opérateur vous le demande.'**
  String get reservationValiderTelephoneAide;

  /// No description provided for @reservationResteAPayer.
  ///
  /// In fr, this message translates to:
  /// **'Votre table est gardée jusqu\'à {heure}. Payez avant pour envoyer la demande au restaurant.'**
  String reservationResteAPayer(String heure);

  /// No description provided for @reservationStatutAPayer.
  ///
  /// In fr, this message translates to:
  /// **'À payer'**
  String get reservationStatutAPayer;

  /// No description provided for @reservationPayee.
  ///
  /// In fr, this message translates to:
  /// **'Payée : {montant}'**
  String reservationPayee(String montant);

  /// No description provided for @reservationRemboursee.
  ///
  /// In fr, this message translates to:
  /// **'Remboursée : {montant}'**
  String reservationRemboursee(String montant);

  /// No description provided for @reservationRemboursementEnCours.
  ///
  /// In fr, this message translates to:
  /// **'Remboursement en cours : {montant}'**
  String reservationRemboursementEnCours(String montant);

  /// No description provided for @reservationAnnulerSansRemboursement.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez payé {montant}. Cette somme ne sera pas remboursée si vous annulez.'**
  String reservationAnnulerSansRemboursement(String montant);

  /// No description provided for @typesTableTitre.
  ///
  /// In fr, this message translates to:
  /// **'Vos types de table'**
  String get typesTableTitre;

  /// No description provided for @typesTableAide.
  ///
  /// In fr, this message translates to:
  /// **'Le client choisit un type et paie son prix une seule fois, quel que soit le nombre de personnes. La plateforme prend {commission} FCFA par réservation, le reste est pour vous.'**
  String typesTableAide(int commission);

  /// No description provided for @typeTableNom.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get typeTableNom;

  /// No description provided for @typeTableNomExemple.
  ///
  /// In fr, this message translates to:
  /// **'VIP, Terrasse…'**
  String get typeTableNomExemple;

  /// No description provided for @typeTablePrix.
  ///
  /// In fr, this message translates to:
  /// **'Prix'**
  String get typeTablePrix;

  /// No description provided for @typeTablePlaces.
  ///
  /// In fr, this message translates to:
  /// **'Places'**
  String get typeTablePlaces;

  /// No description provided for @typeTableAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un type de table'**
  String get typeTableAjouter;

  /// No description provided for @typeTableRetirer.
  ///
  /// In fr, this message translates to:
  /// **'Retirer ce type de table'**
  String get typeTableRetirer;

  /// No description provided for @typeTableRecevez.
  ///
  /// In fr, this message translates to:
  /// **'Vous recevez {montant}, la plateforme {commission}.'**
  String typeTableRecevez(String montant, String commission);

  /// No description provided for @typeTablePrixMin.
  ///
  /// In fr, this message translates to:
  /// **'Le prix d\'une réservation est d\'au moins {min} FCFA.'**
  String typeTablePrixMin(int min);

  /// No description provided for @typeTablePrixMinCourt.
  ///
  /// In fr, this message translates to:
  /// **'Au moins {min}'**
  String typeTablePrixMinCourt(int min);

  /// No description provided for @typeTableNomRequis.
  ///
  /// In fr, this message translates to:
  /// **'Donnez un nom à chaque type de table.'**
  String get typeTableNomRequis;

  /// No description provided for @typeTableDoublon.
  ///
  /// In fr, this message translates to:
  /// **'Deux types de table portent le même nom.'**
  String get typeTableDoublon;

  /// No description provided for @tranchesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Vos tranches horaires'**
  String get tranchesTitre;

  /// No description provided for @tranchesAide.
  ///
  /// In fr, this message translates to:
  /// **'Les clients réservent seulement sur ces tranches.'**
  String get tranchesAide;

  /// No description provided for @tranchesVide.
  ///
  /// In fr, this message translates to:
  /// **'Sans tranche, les clients réservent pendant vos horaires d\'ouverture.'**
  String get tranchesVide;

  /// No description provided for @trancheAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une tranche'**
  String get trancheAjouter;

  /// No description provided for @trancheRetirer.
  ///
  /// In fr, this message translates to:
  /// **'Retirer cette tranche'**
  String get trancheRetirer;

  /// No description provided for @trancheDebut.
  ///
  /// In fr, this message translates to:
  /// **'De'**
  String get trancheDebut;

  /// No description provided for @trancheFin.
  ///
  /// In fr, this message translates to:
  /// **'À'**
  String get trancheFin;

  /// No description provided for @trancheJourRequis.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez au moins un jour pour chaque tranche.'**
  String get trancheJourRequis;

  /// No description provided for @trancheHeures.
  ///
  /// In fr, this message translates to:
  /// **'Une tranche doit finir à une autre heure que son début.'**
  String get trancheHeures;

  /// No description provided for @trancheDoublon.
  ///
  /// In fr, this message translates to:
  /// **'Deux tranches du même jour commencent à {heure}.'**
  String trancheDoublon(String heure);

  /// No description provided for @restoReservationPart.
  ///
  /// In fr, this message translates to:
  /// **'{montant}, dont {net} pour vous'**
  String restoReservationPart(String montant, String net);

  /// No description provided for @restoRefusRembourse.
  ///
  /// In fr, this message translates to:
  /// **'Le client sera remboursé en entier ({montant}). Les {commission} de la plateforme restent à votre charge.'**
  String restoRefusRembourse(String montant, String commission);

  /// No description provided for @restoAnnulerReservation.
  ///
  /// In fr, this message translates to:
  /// **'Annuler cette réservation'**
  String get restoAnnulerReservation;

  /// No description provided for @ventesReservations.
  ///
  /// In fr, this message translates to:
  /// **'Réservations payées'**
  String get ventesReservations;

  /// No description provided for @ventesReservationsPart.
  ///
  /// In fr, this message translates to:
  /// **'Part de la plateforme sur les réservations'**
  String get ventesReservationsPart;

  /// No description provided for @ventesReservationsRembourse.
  ///
  /// In fr, this message translates to:
  /// **'Réservations remboursées aux clients'**
  String get ventesReservationsRembourse;

  /// No description provided for @ventesReservationsNet.
  ///
  /// In fr, this message translates to:
  /// **'Net des réservations'**
  String get ventesReservationsNet;

  /// No description provided for @ventesReservationsAide.
  ///
  /// In fr, this message translates to:
  /// **'200 FCFA reviennent à la plateforme sur chaque réservation payée, même si vous la refusez ou l\'annulez ensuite.'**
  String get ventesReservationsAide;

  /// No description provided for @adminPartReservations.
  ///
  /// In fr, this message translates to:
  /// **'Part sur les réservations'**
  String get adminPartReservations;

  /// No description provided for @bienvenuePlatsTitre.
  ///
  /// In fr, this message translates to:
  /// **'Une petite faim ?'**
  String get bienvenuePlatsTitre;

  /// No description provided for @bienvenuePlatsTexte.
  ///
  /// In fr, this message translates to:
  /// **'Achu sauce jaune, ndolé, grillades : commandez dans les restaurants de Dschang.'**
  String get bienvenuePlatsTexte;

  /// No description provided for @bienvenueLivraisonTitre.
  ///
  /// In fr, this message translates to:
  /// **'Suivez votre livreur'**
  String get bienvenueLivraisonTitre;

  /// No description provided for @bienvenueLivraisonTexte.
  ///
  /// In fr, this message translates to:
  /// **'Regardez sa position sur la carte, du restaurant jusqu\'à votre porte.'**
  String get bienvenueLivraisonTexte;

  /// No description provided for @bienvenueTableTitre.
  ///
  /// In fr, this message translates to:
  /// **'Réservez votre table'**
  String get bienvenueTableTitre;

  /// No description provided for @bienvenueTableTexte.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez la date, l\'heure et le nombre de places. Le restaurant vous répond dans l\'app.'**
  String get bienvenueTableTexte;

  /// No description provided for @bienvenuePaiementTitre.
  ///
  /// In fr, this message translates to:
  /// **'Payez comme vous voulez'**
  String get bienvenuePaiementTitre;

  /// No description provided for @bienvenuePaiementTexte.
  ///
  /// In fr, this message translates to:
  /// **'Par MTN MoMo ou Orange Money. En espèces aussi, une fois tous les 2 achats en ligne.'**
  String get bienvenuePaiementTexte;

  /// No description provided for @bienvenueEtape.
  ///
  /// In fr, this message translates to:
  /// **'Écran {numero} sur {total}'**
  String bienvenueEtape(int numero, int total);

  /// No description provided for @actionSuivant.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get actionSuivant;

  /// No description provided for @actionPasser.
  ///
  /// In fr, this message translates to:
  /// **'Passer'**
  String get actionPasser;

  /// No description provided for @actionJaiUnCompte.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai déjà un compte'**
  String get actionJaiUnCompte;

  /// No description provided for @erreurEspecesRefusees.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement en espèces n\'est plus possible sur ce compte après 2 livraisons non remises. Choisissez Mobile Money.'**
  String get erreurEspecesRefusees;

  /// No description provided for @erreurClientBloque.
  ///
  /// In fr, this message translates to:
  /// **'Ce compte ne peut plus commander après 3 livraisons non remises. Si c\'est une erreur, contestez depuis le suivi d\'une de ces commandes.'**
  String get erreurClientBloque;

  /// No description provided for @erreurTropLoinDuClient.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes trop loin de l\'adresse du client. Rapprochez-vous à moins de 200 m, puis réessayez.'**
  String get erreurTropLoinDuClient;

  /// No description provided for @erreurProblemeDejaSignale.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà signalé ce problème. Attendez la fin du délai.'**
  String get erreurProblemeDejaSignale;

  /// No description provided for @erreurReclamationExistante.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà envoyé une réclamation pour cette commande.'**
  String get erreurReclamationExistante;

  /// No description provided for @erreurReclamationImpossible.
  ///
  /// In fr, this message translates to:
  /// **'Cette commande ne peut pas faire l\'objet d\'une réclamation. Le délai est de 7 jours après la livraison.'**
  String get erreurReclamationImpossible;

  /// No description provided for @problemeSignaler.
  ///
  /// In fr, this message translates to:
  /// **'Le client ne donne pas le code'**
  String get problemeSignaler;

  /// No description provided for @problemeTitre.
  ///
  /// In fr, this message translates to:
  /// **'Quel est le problème ?'**
  String get problemeTitre;

  /// No description provided for @problemeAbsent.
  ///
  /// In fr, this message translates to:
  /// **'Le client est absent'**
  String get problemeAbsent;

  /// No description provided for @problemeAbsentAide.
  ///
  /// In fr, this message translates to:
  /// **'Le client est prévenu et a 10 minutes pour se montrer.'**
  String get problemeAbsentAide;

  /// No description provided for @problemeCodeRefuse.
  ///
  /// In fr, this message translates to:
  /// **'Il refuse de donner le code'**
  String get problemeCodeRefuse;

  /// No description provided for @problemeCodeRefuseAide.
  ///
  /// In fr, this message translates to:
  /// **'Gardez le repas. Le client est prévenu et a 10 minutes pour donner son code.'**
  String get problemeCodeRefuseAide;

  /// No description provided for @problemeRepasPris.
  ///
  /// In fr, this message translates to:
  /// **'Il a pris le repas sans donner le code'**
  String get problemeRepasPris;

  /// No description provided for @problemeRepasPrisAide.
  ///
  /// In fr, this message translates to:
  /// **'La course se termine tout de suite.'**
  String get problemeRepasPrisAide;

  /// No description provided for @problemePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Photo du lieu'**
  String get problemePhoto;

  /// No description provided for @problemePreuves.
  ///
  /// In fr, this message translates to:
  /// **'Prenez une photo du lieu. Votre position est vérifiée au moment de l\'envoi. Seuls vous et l\'administrateur voyez la photo.'**
  String get problemePreuves;

  /// No description provided for @problemeEspecesRecues.
  ///
  /// In fr, this message translates to:
  /// **'Le client m\'a payé {montant} en espèces'**
  String problemeEspecesRecues(String montant);

  /// No description provided for @problemeEnvoyer.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le signalement'**
  String get problemeEnvoyer;

  /// No description provided for @problemeAttente.
  ///
  /// In fr, this message translates to:
  /// **'Attendez encore {temps}'**
  String problemeAttente(String temps);

  /// No description provided for @problemeAttenteAide.
  ///
  /// In fr, this message translates to:
  /// **'Le client a été prévenu. S\'il donne son code, saisissez-le ci-dessous. Sinon la course se ferme seule et votre gain est compté.'**
  String get problemeAttenteAide;

  /// No description provided for @problemeCloture.
  ///
  /// In fr, this message translates to:
  /// **'Fermeture de la course…'**
  String get problemeCloture;

  /// No description provided for @problemeCodeBloque.
  ///
  /// In fr, this message translates to:
  /// **'Code bloqué après 5 essais. Demandez au restaurant de le débloquer, ou signalez un problème.'**
  String get problemeCodeBloque;

  /// No description provided for @nonRemiseTitre.
  ///
  /// In fr, this message translates to:
  /// **'Livraison non remise'**
  String get nonRemiseTitre;

  /// No description provided for @nonRemiseGain.
  ///
  /// In fr, this message translates to:
  /// **'Votre gain de {montant} est compté.'**
  String nonRemiseGain(String montant);

  /// No description provided for @nonRemiseRapporter.
  ///
  /// In fr, this message translates to:
  /// **'Rapportez le repas au restaurant.'**
  String get nonRemiseRapporter;

  /// No description provided for @nonRemiseContestee.
  ///
  /// In fr, this message translates to:
  /// **'L\'administrateur a donné raison au client pour cette course.'**
  String get nonRemiseContestee;

  /// No description provided for @nonRemiseCourt.
  ///
  /// In fr, this message translates to:
  /// **'Non remise'**
  String get nonRemiseCourt;

  /// No description provided for @suiviNonRemise.
  ///
  /// In fr, this message translates to:
  /// **'Commande non remise'**
  String get suiviNonRemise;

  /// No description provided for @suiviNonRemiseAbsent.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur est venu, mais ne vous a pas trouvé.'**
  String get suiviNonRemiseAbsent;

  /// No description provided for @suiviNonRemiseCode.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur est venu, mais n\'a pas reçu votre code de remise.'**
  String get suiviNonRemiseCode;

  /// No description provided for @suiviNonRemisePris.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur indique que vous avez gardé le repas sans donner votre code.'**
  String get suiviNonRemisePris;

  /// No description provided for @suiviNonRemiseRegle.
  ///
  /// In fr, this message translates to:
  /// **'Après 2 livraisons non remises, vous ne pouvez plus payer en espèces. Après 3, vous ne pouvez plus commander.'**
  String get suiviNonRemiseRegle;

  /// No description provided for @suiviNonRemiseAnnulee.
  ///
  /// In fr, this message translates to:
  /// **'L\'administrateur vous a donné raison : cette livraison ne compte pas contre vous.'**
  String get suiviNonRemiseAnnulee;

  /// No description provided for @suiviAttenteTitre.
  ///
  /// In fr, this message translates to:
  /// **'Votre livreur vous attend'**
  String get suiviAttenteTitre;

  /// No description provided for @suiviAttenteAbsent.
  ///
  /// In fr, this message translates to:
  /// **'Il ne vous trouve pas. Rejoignez-le et donnez-lui votre code avant {heure}, sinon la commande sera notée non remise.'**
  String suiviAttenteAbsent(String heure);

  /// No description provided for @suiviAttenteCode.
  ///
  /// In fr, this message translates to:
  /// **'Donnez-lui votre code quand vous recevez le repas, avant {heure}. Sinon la commande sera notée non remise.'**
  String suiviAttenteCode(String heure);

  /// No description provided for @reclamationOuvrir.
  ///
  /// In fr, this message translates to:
  /// **'Signaler un problème'**
  String get reclamationOuvrir;

  /// No description provided for @reclamationContester.
  ///
  /// In fr, this message translates to:
  /// **'Contester'**
  String get reclamationContester;

  /// No description provided for @reclamationTitre.
  ///
  /// In fr, this message translates to:
  /// **'Que s\'est-il passé ?'**
  String get reclamationTitre;

  /// No description provided for @reclamationAide.
  ///
  /// In fr, this message translates to:
  /// **'Un administrateur lira votre message et vous répondra ici. Une seule réclamation est possible par commande.'**
  String get reclamationAide;

  /// No description provided for @reclamationNonRecue.
  ///
  /// In fr, this message translates to:
  /// **'Je n\'ai rien reçu'**
  String get reclamationNonRecue;

  /// No description provided for @reclamationIncomplete.
  ///
  /// In fr, this message translates to:
  /// **'Il manque des plats'**
  String get reclamationIncomplete;

  /// No description provided for @reclamationMauvaisEtat.
  ///
  /// In fr, this message translates to:
  /// **'Repas abîmé ou mauvais'**
  String get reclamationMauvaisEtat;

  /// No description provided for @reclamationInjuste.
  ///
  /// In fr, this message translates to:
  /// **'Le signalement est faux'**
  String get reclamationInjuste;

  /// No description provided for @reclamationAutre.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get reclamationAutre;

  /// No description provided for @reclamationDescription.
  ///
  /// In fr, this message translates to:
  /// **'Expliquez en quelques mots'**
  String get reclamationDescription;

  /// No description provided for @reclamationDescriptionRequise.
  ///
  /// In fr, this message translates to:
  /// **'Expliquez le problème pour l\'envoyer.'**
  String get reclamationDescriptionRequise;

  /// No description provided for @reclamationPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Photo (facultatif)'**
  String get reclamationPhoto;

  /// No description provided for @reclamationEnvoyer.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer la réclamation'**
  String get reclamationEnvoyer;

  /// No description provided for @reclamationOuverte.
  ///
  /// In fr, this message translates to:
  /// **'Réclamation envoyée'**
  String get reclamationOuverte;

  /// No description provided for @reclamationOuverteAide.
  ///
  /// In fr, this message translates to:
  /// **'Un administrateur va l\'examiner. Sa réponse s\'affichera ici.'**
  String get reclamationOuverteAide;

  /// No description provided for @reclamationAcceptee.
  ///
  /// In fr, this message translates to:
  /// **'Réclamation acceptée'**
  String get reclamationAcceptee;

  /// No description provided for @reclamationRefusee.
  ///
  /// In fr, this message translates to:
  /// **'Réclamation refusée'**
  String get reclamationRefusee;

  /// No description provided for @reclamationRemboursee.
  ///
  /// In fr, this message translates to:
  /// **'Votre paiement Mobile Money est remboursé.'**
  String get reclamationRemboursee;

  /// No description provided for @codeBloqueTitre.
  ///
  /// In fr, this message translates to:
  /// **'Code de remise bloqué'**
  String get codeBloqueTitre;

  /// No description provided for @codeBloqueAide.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur a saisi 5 codes faux. Appelez-le avant de débloquer.'**
  String get codeBloqueAide;

  /// No description provided for @codeDebloquer.
  ///
  /// In fr, this message translates to:
  /// **'Débloquer le code'**
  String get codeDebloquer;

  /// No description provided for @codeDebloque.
  ///
  /// In fr, this message translates to:
  /// **'Code débloqué : le livreur a de nouveau 5 essais.'**
  String get codeDebloque;

  /// No description provided for @restoCourseAttente.
  ///
  /// In fr, this message translates to:
  /// **'attend le client jusqu\'à {heure}'**
  String restoCourseAttente(String heure);

  /// No description provided for @paieTitre.
  ///
  /// In fr, this message translates to:
  /// **'Gains des livreurs'**
  String get paieTitre;

  /// No description provided for @paieAVerser.
  ///
  /// In fr, this message translates to:
  /// **'Gains de vos livreurs'**
  String get paieAVerser;

  /// No description provided for @paieAide.
  ///
  /// In fr, this message translates to:
  /// **'La plateforme les paie, vous n\'avez rien à verser.'**
  String get paieAide;

  /// No description provided for @paieSemaineEnCours.
  ///
  /// In fr, this message translates to:
  /// **'Semaine en cours'**
  String get paieSemaineEnCours;

  /// No description provided for @paieSemainePrecedente.
  ///
  /// In fr, this message translates to:
  /// **'Semaine précédente'**
  String get paieSemainePrecedente;

  /// No description provided for @paieSemaineSuivante.
  ///
  /// In fr, this message translates to:
  /// **'Semaine suivante'**
  String get paieSemaineSuivante;

  /// No description provided for @paieVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune course cette semaine'**
  String get paieVide;

  /// No description provided for @paieVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les courses terminées par vos livreurs apparaîtront ici.'**
  String get paieVideAide;

  /// No description provided for @paieDontNonRemises.
  ///
  /// In fr, this message translates to:
  /// **'dont {nombre} non remise(s)'**
  String paieDontNonRemises(String nombre);

  /// No description provided for @livreurASurveiller.
  ///
  /// In fr, this message translates to:
  /// **'À surveiller : {nombre} courses non remises en 30 jours'**
  String livreurASurveiller(String nombre);

  /// No description provided for @adminReclamations.
  ///
  /// In fr, this message translates to:
  /// **'Réclamations'**
  String get adminReclamations;

  /// No description provided for @adminReclamationsATraiter.
  ///
  /// In fr, this message translates to:
  /// **'{nombre, plural, =1{1 réclamation à trancher} other{{nombre} réclamations à trancher}}'**
  String adminReclamationsATraiter(int nombre);

  /// No description provided for @adminReclamationsOuvertes.
  ///
  /// In fr, this message translates to:
  /// **'À trancher'**
  String get adminReclamationsOuvertes;

  /// No description provided for @adminReclamationsVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune réclamation'**
  String get adminReclamationsVide;

  /// No description provided for @adminReclamationsVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les problèmes signalés par les clients apparaîtront ici.'**
  String get adminReclamationsVideAide;

  /// No description provided for @adminReclamationLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Version du livreur'**
  String get adminReclamationLivreur;

  /// No description provided for @adminReclamationRemise.
  ///
  /// In fr, this message translates to:
  /// **'Code du client saisi : remise confirmée'**
  String get adminReclamationRemise;

  /// No description provided for @adminReclamationDistance.
  ///
  /// In fr, this message translates to:
  /// **'à {metres} m de l\'adresse'**
  String adminReclamationDistance(String metres);

  /// No description provided for @adminReclamationSansDistance.
  ///
  /// In fr, this message translates to:
  /// **'adresse non placée sur la carte'**
  String get adminReclamationSansDistance;

  /// No description provided for @adminReclamationClient.
  ///
  /// In fr, this message translates to:
  /// **'Client : {nombre} livraison(s) non remise(s)'**
  String adminReclamationClient(String nombre);

  /// No description provided for @adminReclamationAntecedents.
  ///
  /// In fr, this message translates to:
  /// **'{nom} : {nombre} non remise(s) en 30 jours'**
  String adminReclamationAntecedents(String nom, String nombre);

  /// No description provided for @adminReclamationAccepter.
  ///
  /// In fr, this message translates to:
  /// **'Donner raison'**
  String get adminReclamationAccepter;

  /// No description provided for @adminReclamationRefuser.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get adminReclamationRefuser;

  /// No description provided for @adminReclamationReponse.
  ///
  /// In fr, this message translates to:
  /// **'Réponse au client (facultatif)'**
  String get adminReclamationReponse;

  /// No description provided for @adminReclamationRembourser.
  ///
  /// In fr, this message translates to:
  /// **'Rembourser {montant} par Mobile Money'**
  String adminReclamationRembourser(String montant);

  /// No description provided for @adminReclamationEspeces.
  ///
  /// In fr, this message translates to:
  /// **'Commande en espèces : l\'application ne peut pas rembourser.'**
  String get adminReclamationEspeces;

  /// No description provided for @adminReclamationRetirerGain.
  ///
  /// In fr, this message translates to:
  /// **'Retirer le gain du livreur, s\'il n\'est pas encore versé'**
  String get adminReclamationRetirerGain;

  /// No description provided for @adminReclamationEnCours.
  ///
  /// In fr, this message translates to:
  /// **'La livraison est encore en cours. Vous pourrez trancher quand elle sera terminée.'**
  String get adminReclamationEnCours;

  /// No description provided for @photoIndisponible.
  ///
  /// In fr, this message translates to:
  /// **'Photo indisponible'**
  String get photoIndisponible;

  /// No description provided for @photoLivreur.
  ///
  /// In fr, this message translates to:
  /// **'Photo du livreur'**
  String get photoLivreur;

  /// No description provided for @photoClient.
  ///
  /// In fr, this message translates to:
  /// **'Photo du client'**
  String get photoClient;

  /// No description provided for @aideNonRemiseQ.
  ///
  /// In fr, this message translates to:
  /// **'Que se passe-t-il si je ne donne pas le code ?'**
  String get aideNonRemiseQ;

  /// No description provided for @aideNonRemiseR.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur peut signaler le problème avec une photo et sa position. Vous avez alors 10 minutes pour donner le code. Sinon la commande est notée non remise. Après 2 cas, plus de paiement en espèces ; après 3, plus de commande. En cas d\'erreur, contestez depuis le suivi.'**
  String get aideNonRemiseR;

  /// No description provided for @aideLivreurProblemeQ.
  ///
  /// In fr, this message translates to:
  /// **'Et si le client est absent ou refuse le code ?'**
  String get aideLivreurProblemeQ;

  /// No description provided for @aideLivreurProblemeR.
  ///
  /// In fr, this message translates to:
  /// **'Dans la course, touchez « Le client ne donne pas le code », près de son adresse, et prenez une photo. Après 10 minutes sans code, la course se ferme seule et votre gain est compté. Rapportez le repas au restaurant.'**
  String get aideLivreurProblemeR;

  /// No description provided for @aideRestoPaieQ.
  ///
  /// In fr, this message translates to:
  /// **'Qui paie mes livreurs ?'**
  String get aideRestoPaieQ;

  /// No description provided for @aideRestoPaieR.
  ///
  /// In fr, this message translates to:
  /// **'La plateforme. Vous choisissez le montant de la livraison dans votre fiche, et le livreur le reçoit en entier. Si le client paie en espèces, le livreur garde ce montant et vous remet le reste. Dans Livreurs, « Gains des livreurs » montre les sommes semaine par semaine.'**
  String get aideRestoPaieR;

  /// No description provided for @aideAdminReclamationQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment trancher une réclamation ?'**
  String get aideAdminReclamationQ;

  /// No description provided for @aideAdminReclamationR.
  ///
  /// In fr, this message translates to:
  /// **'Depuis le tableau de bord, ouvrez Réclamations. Comparez les deux versions, puis donnez raison au client ou refusez. Rien n\'est bloqué en attendant votre décision.'**
  String get aideAdminReclamationR;

  /// No description provided for @offreGain.
  ///
  /// In fr, this message translates to:
  /// **'Vous gagnez'**
  String get offreGain;

  /// No description provided for @offreGainMomo.
  ///
  /// In fr, this message translates to:
  /// **'Envoyé sur votre compte Mobile Money dès que la livraison est confirmée.'**
  String get offreGainMomo;

  /// No description provided for @offreGainEspeces.
  ///
  /// In fr, this message translates to:
  /// **'Le client paie {total} en espèces. Vous gardez {gain} et remettez {reste} au restaurant.'**
  String offreGainEspeces(String total, String gain, String reste);

  /// No description provided for @offreContenu.
  ///
  /// In fr, this message translates to:
  /// **'La commande'**
  String get offreContenu;

  /// No description provided for @offreItineraire.
  ///
  /// In fr, this message translates to:
  /// **'Voir l\'itinéraire'**
  String get offreItineraire;

  /// No description provided for @offreDistance.
  ///
  /// In fr, this message translates to:
  /// **'{distance} à vol d\'oiseau'**
  String offreDistance(String distance);

  /// No description provided for @offreSansPosition.
  ///
  /// In fr, this message translates to:
  /// **'Le client n\'a pas placé son adresse sur la carte.'**
  String get offreSansPosition;

  /// No description provided for @offreItineraireErreur.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d\'ouvrir l\'itinéraire.'**
  String get offreItineraireErreur;

  /// No description provided for @gainEspeces.
  ///
  /// In fr, this message translates to:
  /// **'{montant} gardés sur les espèces'**
  String gainEspeces(String montant);

  /// No description provided for @gainVerse.
  ///
  /// In fr, this message translates to:
  /// **'{montant} envoyés sur votre compte Mobile Money'**
  String gainVerse(String montant);

  /// No description provided for @gainEnCours.
  ///
  /// In fr, this message translates to:
  /// **'Envoi de {montant} en cours vers votre compte Mobile Money'**
  String gainEnCours(String montant);

  /// No description provided for @gainBloque.
  ///
  /// In fr, this message translates to:
  /// **'{montant} en attente : vérifiez votre numéro Mobile Money dans votre profil'**
  String gainBloque(String montant);

  /// No description provided for @gainRetenu.
  ///
  /// In fr, this message translates to:
  /// **'{montant} envoyés 7 jours après la course, si le client ne réclame pas'**
  String gainRetenu(String montant);

  /// No description provided for @gainAnnule.
  ///
  /// In fr, this message translates to:
  /// **'Gain retiré par l\'administrateur'**
  String get gainAnnule;

  /// No description provided for @gainsVerse.
  ///
  /// In fr, this message translates to:
  /// **'Reçu par Mobile Money'**
  String get gainsVerse;

  /// No description provided for @gainsEnAttente.
  ///
  /// In fr, this message translates to:
  /// **'Encore à recevoir'**
  String get gainsEnAttente;

  /// No description provided for @gainsARemettre.
  ///
  /// In fr, this message translates to:
  /// **'Espèces à remettre aux restaurants'**
  String get gainsARemettre;

  /// No description provided for @momoManquant.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez votre numéro Mobile Money pour recevoir vos gains.'**
  String get momoManquant;

  /// No description provided for @momoAjouter.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter mon numéro'**
  String get momoAjouter;

  /// No description provided for @momoTitre.
  ///
  /// In fr, this message translates to:
  /// **'Compte où recevoir vos gains'**
  String get momoTitre;

  /// No description provided for @momoEnregistre.
  ///
  /// In fr, this message translates to:
  /// **'Numéro enregistré.'**
  String get momoEnregistre;

  /// No description provided for @paieARemettre.
  ///
  /// In fr, this message translates to:
  /// **'Espèces à vous remettre : {montant}'**
  String paieARemettre(String montant);

  /// No description provided for @restoFraisAide.
  ///
  /// In fr, this message translates to:
  /// **'Ce montant est payé en entier au livreur. Plus il est attractif, plus vite vous trouvez un livreur.'**
  String get restoFraisAide;

  /// No description provided for @restoCourseGain.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur gagne {montant}, payé par la plateforme.'**
  String restoCourseGain(String montant);

  /// No description provided for @aideLivreurGainQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment suis-je payé ?'**
  String get aideLivreurGainQ;

  /// No description provided for @aideLivreurGainR.
  ///
  /// In fr, this message translates to:
  /// **'Vous voyez le montant avant d\'accepter. Si le client a payé par Mobile Money, la plateforme l\'envoie sur votre compte dès que vous saisissez son code. S\'il paie en espèces, vous gardez votre gain et remettez le reste au restaurant.'**
  String get aideLivreurGainR;

  /// No description provided for @especesManquants.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{Encore 1 achat payé en ligne et reçu pour pouvoir payer en espèces.} other{Encore {n} achats payés en ligne et reçus pour pouvoir payer en espèces.}}'**
  String especesManquants(int n);

  /// No description provided for @especesRegle.
  ///
  /// In fr, this message translates to:
  /// **'Possible une fois tous les {n} achats en ligne.'**
  String especesRegle(int n);

  /// No description provided for @especesUnRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'En espèces, commandez dans un seul restaurant à la fois.'**
  String get especesUnRestaurant;

  /// No description provided for @bonTitre.
  ///
  /// In fr, this message translates to:
  /// **'Bon de {montant}'**
  String bonTitre(String montant);

  /// No description provided for @bonAide.
  ///
  /// In fr, this message translates to:
  /// **'Offert après le retard de {restaurant}. Il est déduit de votre prochaine commande payée par Mobile Money, jusqu\'au {date}.'**
  String bonAide(String restaurant, String date);

  /// No description provided for @panierBon.
  ///
  /// In fr, this message translates to:
  /// **'Bon de retard'**
  String get panierBon;

  /// No description provided for @panierBonMomo.
  ///
  /// In fr, this message translates to:
  /// **'Payez par Mobile Money pour utiliser votre bon de {montant}.'**
  String panierBonMomo(String montant);

  /// No description provided for @ponctualiteTitre.
  ///
  /// In fr, this message translates to:
  /// **'Ma ponctualité'**
  String get ponctualiteTitre;

  /// No description provided for @ponctualiteAvancement.
  ///
  /// In fr, this message translates to:
  /// **'{fait} livraisons à l\'heure sur {objectif}'**
  String ponctualiteAvancement(int fait, int objectif);

  /// No description provided for @ponctualitePrime.
  ///
  /// In fr, this message translates to:
  /// **'Prime de {montant} à la fin, versée sur votre Mobile Money.'**
  String ponctualitePrime(String montant);

  /// No description provided for @ponctualiteRegle.
  ///
  /// In fr, this message translates to:
  /// **'L\'attente au restaurant ne compte jamais contre vous. Un retard ne retire rien de vos gains. Un grand retard de votre fait donne un avertissement.'**
  String get ponctualiteRegle;

  /// No description provided for @avertissementsTitre.
  ///
  /// In fr, this message translates to:
  /// **'Avertissements'**
  String get avertissementsTitre;

  /// No description provided for @avertissementsVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucun avertissement. Continuez comme ça !'**
  String get avertissementsVide;

  /// No description provided for @avertissementsEnCours.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 avertissement en cours.} other{{n} avertissements en cours.}}'**
  String avertissementsEnCours(int n);

  /// No description provided for @avertissementLimite.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{Vous êtes limité à 1 course par jour.} other{Vous êtes limité à {n} courses par jour.}}'**
  String avertissementLimite(int n);

  /// No description provided for @avertissementSeuil.
  ///
  /// In fr, this message translates to:
  /// **'À {n}, votre profil est suspendu.'**
  String avertissementSeuil(int n);

  /// No description provided for @avertissementRetard.
  ///
  /// In fr, this message translates to:
  /// **'{minutes} min de retard'**
  String avertissementRetard(int minutes);

  /// No description provided for @avertissementActif.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get avertissementActif;

  /// No description provided for @avertissementConteste.
  ///
  /// In fr, this message translates to:
  /// **'Raison envoyée'**
  String get avertissementConteste;

  /// No description provided for @avertissementAnnule.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get avertissementAnnule;

  /// No description provided for @avertissementSolde.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get avertissementSolde;

  /// No description provided for @avertissementExpliquer.
  ///
  /// In fr, this message translates to:
  /// **'Donner une raison'**
  String get avertissementExpliquer;

  /// No description provided for @excuseTitre.
  ///
  /// In fr, this message translates to:
  /// **'Que s\'est-il passé ?'**
  String get excuseTitre;

  /// No description provided for @excuseAide.
  ///
  /// In fr, this message translates to:
  /// **'L\'avertissement ne compte plus en attendant la réponse de l\'administrateur. Vous pouvez répondre une seule fois.'**
  String get excuseAide;

  /// No description provided for @excusePluie.
  ///
  /// In fr, this message translates to:
  /// **'Pluie'**
  String get excusePluie;

  /// No description provided for @excusePanne.
  ///
  /// In fr, this message translates to:
  /// **'Panne'**
  String get excusePanne;

  /// No description provided for @excuseAccident.
  ///
  /// In fr, this message translates to:
  /// **'Accident'**
  String get excuseAccident;

  /// No description provided for @excuseClient.
  ///
  /// In fr, this message translates to:
  /// **'Client difficile à joindre'**
  String get excuseClient;

  /// No description provided for @excuseAutre.
  ///
  /// In fr, this message translates to:
  /// **'Autre raison'**
  String get excuseAutre;

  /// No description provided for @excuseDescription.
  ///
  /// In fr, this message translates to:
  /// **'Détails'**
  String get excuseDescription;

  /// No description provided for @excuseDescriptionRequise.
  ///
  /// In fr, this message translates to:
  /// **'Expliquez la raison en quelques mots.'**
  String get excuseDescriptionRequise;

  /// No description provided for @excuseEnvoyer.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer la raison'**
  String get excuseEnvoyer;

  /// No description provided for @excuseEnvoyee.
  ///
  /// In fr, this message translates to:
  /// **'Raison envoyée à l\'administrateur.'**
  String get excuseEnvoyee;

  /// No description provided for @primesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Mes primes'**
  String get primesTitre;

  /// No description provided for @primeEnCours.
  ///
  /// In fr, this message translates to:
  /// **'Envoi en cours'**
  String get primeEnCours;

  /// No description provided for @primeBloquee.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez votre numéro Mobile Money'**
  String get primeBloquee;

  /// No description provided for @primeVersee.
  ///
  /// In fr, this message translates to:
  /// **'Payée'**
  String get primeVersee;

  /// No description provided for @livreurAvertissements.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 grand retard récent} other{{n} grands retards récents}}'**
  String livreurAvertissements(int n);

  /// No description provided for @livreurCoursesLimitees.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 course par jour au plus} other{{n} courses par jour au plus}}'**
  String livreurCoursesLimitees(int n);

  /// No description provided for @adminAvertissements.
  ///
  /// In fr, this message translates to:
  /// **'Retards des livreurs'**
  String get adminAvertissements;

  /// No description provided for @adminAvertissementsAExaminer.
  ///
  /// In fr, this message translates to:
  /// **'À examiner'**
  String get adminAvertissementsAExaminer;

  /// No description provided for @adminAvertissementsTous.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get adminAvertissementsTous;

  /// No description provided for @adminAvertissementsVide.
  ///
  /// In fr, this message translates to:
  /// **'Rien à examiner'**
  String get adminAvertissementsVide;

  /// No description provided for @adminAvertissementsVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les raisons données par les livreurs après un grand retard apparaîtront ici.'**
  String get adminAvertissementsVideAide;

  /// No description provided for @adminAvertissementsATraiter.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 retard à examiner} other{{n} retards à examiner}}'**
  String adminAvertissementsATraiter(int n);

  /// No description provided for @adminAvertissementMaintenir.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get adminAvertissementMaintenir;

  /// No description provided for @adminAvertissementAnnuler.
  ///
  /// In fr, this message translates to:
  /// **'Accepter'**
  String get adminAvertissementAnnuler;

  /// No description provided for @ventesBons.
  ///
  /// In fr, this message translates to:
  /// **'Bons de retard à votre charge'**
  String get ventesBons;

  /// No description provided for @ventesBonsAide.
  ///
  /// In fr, this message translates to:
  /// **'Un bon est offert au client après un grand retard dû surtout à la préparation. Il est déduit ici quand le client l\'utilise.'**
  String get ventesBonsAide;

  /// No description provided for @adminBonsPlateforme.
  ///
  /// In fr, this message translates to:
  /// **'Bons de retard payés par la plateforme'**
  String get adminBonsPlateforme;

  /// No description provided for @adminBonsRestaurants.
  ///
  /// In fr, this message translates to:
  /// **'Bons de retard payés par les restaurants'**
  String get adminBonsRestaurants;

  /// No description provided for @erreurBonInvalide.
  ///
  /// In fr, this message translates to:
  /// **'Ce bon ne peut plus être utilisé. Validez à nouveau la commande.'**
  String get erreurBonInvalide;

  /// No description provided for @erreurAvertissementFerme.
  ///
  /// In fr, this message translates to:
  /// **'Cet avertissement a déjà été traité.'**
  String get erreurAvertissementFerme;

  /// No description provided for @erreurLivreurLimite.
  ///
  /// In fr, this message translates to:
  /// **'Ce livreur a atteint son nombre de courses du jour, à cause de retards répétés. Choisissez-en un autre.'**
  String get erreurLivreurLimite;

  /// No description provided for @erreurPropreRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne pouvez pas noter ni commenter votre propre restaurant.'**
  String get erreurPropreRestaurant;

  /// No description provided for @erreurCourseNonTerminee.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez noter le livreur une fois la livraison terminée.'**
  String get erreurCourseNonTerminee;

  /// No description provided for @avisTitre.
  ///
  /// In fr, this message translates to:
  /// **'Avis et commentaires'**
  String get avisTitre;

  /// No description provided for @avisNotes.
  ///
  /// In fr, this message translates to:
  /// **'Notes'**
  String get avisNotes;

  /// No description provided for @avisCommentaires.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires'**
  String get avisCommentaires;

  /// No description provided for @avisNoter.
  ///
  /// In fr, this message translates to:
  /// **'Noter ce restaurant'**
  String get avisNoter;

  /// No description provided for @avisModifierNote.
  ///
  /// In fr, this message translates to:
  /// **'Modifier ma note'**
  String get avisModifierNote;

  /// No description provided for @avisNoterTitre.
  ///
  /// In fr, this message translates to:
  /// **'Votre note pour {nom}'**
  String avisNoterTitre(String nom);

  /// No description provided for @avisNoterAide.
  ///
  /// In fr, this message translates to:
  /// **'Votre prénom et votre note sont visibles par tous.'**
  String get avisNoterAide;

  /// No description provided for @avisCommentaireFacultatif.
  ///
  /// In fr, this message translates to:
  /// **'Votre avis (facultatif)'**
  String get avisCommentaireFacultatif;

  /// No description provided for @avisEnvoyer.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get avisEnvoyer;

  /// No description provided for @avisMerci.
  ///
  /// In fr, this message translates to:
  /// **'Merci, votre note est publiée.'**
  String get avisMerci;

  /// No description provided for @avisVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune note pour le moment'**
  String get avisVide;

  /// No description provided for @avisVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les clients peuvent noter après une commande.'**
  String get avisVideAide;

  /// No description provided for @avisVotreNote.
  ///
  /// In fr, this message translates to:
  /// **'Votre note'**
  String get avisVotreNote;

  /// No description provided for @avisRetire.
  ///
  /// In fr, this message translates to:
  /// **'Votre avis a été retiré par un administrateur.'**
  String get avisRetire;

  /// No description provided for @avisReponseDe.
  ///
  /// In fr, this message translates to:
  /// **'Réponse du restaurant'**
  String get avisReponseDe;

  /// No description provided for @avisEtoile1.
  ///
  /// In fr, this message translates to:
  /// **'Très mauvais'**
  String get avisEtoile1;

  /// No description provided for @avisEtoile2.
  ///
  /// In fr, this message translates to:
  /// **'Mauvais'**
  String get avisEtoile2;

  /// No description provided for @avisEtoile3.
  ///
  /// In fr, this message translates to:
  /// **'Correct'**
  String get avisEtoile3;

  /// No description provided for @avisEtoile4.
  ///
  /// In fr, this message translates to:
  /// **'Bien'**
  String get avisEtoile4;

  /// No description provided for @avisEtoile5.
  ///
  /// In fr, this message translates to:
  /// **'Excellent'**
  String get avisEtoile5;

  /// No description provided for @avisEtoiles.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 étoile sur 5} other{{n} étoiles sur 5}}'**
  String avisEtoiles(int n);

  /// No description provided for @avisSuiviTitre.
  ///
  /// In fr, this message translates to:
  /// **'Comment était votre commande ?'**
  String get avisSuiviTitre;

  /// No description provided for @avisSuiviAide.
  ///
  /// In fr, this message translates to:
  /// **'Donnez une note à {nom}.'**
  String avisSuiviAide(String nom);

  /// No description provided for @avisSuiviCommenter.
  ///
  /// In fr, this message translates to:
  /// **'Laisser un commentaire sur'**
  String get avisSuiviCommenter;

  /// No description provided for @avisLaLivraison.
  ///
  /// In fr, this message translates to:
  /// **'La livraison'**
  String get avisLaLivraison;

  /// No description provided for @commentaireTous.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get commentaireTous;

  /// No description provided for @commentairePlats.
  ///
  /// In fr, this message translates to:
  /// **'Plats'**
  String get commentairePlats;

  /// No description provided for @commentaireLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Livraison'**
  String get commentaireLivraison;

  /// No description provided for @commentaireEcrire.
  ///
  /// In fr, this message translates to:
  /// **'Écrire un commentaire…'**
  String get commentaireEcrire;

  /// No description provided for @commentaireSur.
  ///
  /// In fr, this message translates to:
  /// **'Commenter : {sujet}'**
  String commentaireSur(String sujet);

  /// No description provided for @commentaireTexte.
  ///
  /// In fr, this message translates to:
  /// **'Votre commentaire'**
  String get commentaireTexte;

  /// No description provided for @commentaireAide.
  ///
  /// In fr, this message translates to:
  /// **'Restez poli et parlez de ce que vous avez vécu. N\'écrivez pas de numéro de téléphone.'**
  String get commentaireAide;

  /// No description provided for @commentairePublie.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire publié.'**
  String get commentairePublie;

  /// No description provided for @commentaireCommanderPlat.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez commenter ce plat après l\'avoir commandé.'**
  String get commentaireCommanderPlat;

  /// No description provided for @commentaireRecevoirLivraison.
  ///
  /// In fr, this message translates to:
  /// **'Vous pourrez commenter la livraison après en avoir reçu une de ce restaurant.'**
  String get commentaireRecevoirLivraison;

  /// No description provided for @commentaireOuvrirPlat.
  ///
  /// In fr, this message translates to:
  /// **'Pour commenter un plat, ouvrez-le depuis la carte du restaurant.'**
  String get commentaireOuvrirPlat;

  /// No description provided for @commentaireVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucun commentaire pour le moment.'**
  String get commentaireVide;

  /// No description provided for @commentaireRestaurant.
  ///
  /// In fr, this message translates to:
  /// **'Restaurant'**
  String get commentaireRestaurant;

  /// No description provided for @commentaireModifie.
  ///
  /// In fr, this message translates to:
  /// **'modifié'**
  String get commentaireModifie;

  /// No description provided for @commentaireJaime.
  ///
  /// In fr, this message translates to:
  /// **'J\'aime'**
  String get commentaireJaime;

  /// No description provided for @commentaireNombreJaime.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 personne aime} other{{n} personnes aiment}}'**
  String commentaireNombreJaime(int n);

  /// No description provided for @commentaireRepondre.
  ///
  /// In fr, this message translates to:
  /// **'Répondre'**
  String get commentaireRepondre;

  /// No description provided for @commentaireRepondreA.
  ///
  /// In fr, this message translates to:
  /// **'Répondre à {nom}'**
  String commentaireRepondreA(String nom);

  /// No description provided for @commentaireVoirReponses.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{Voir 1 autre réponse} other{Voir {n} autres réponses}}'**
  String commentaireVoirReponses(int n);

  /// No description provided for @commentaireModifier.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le commentaire'**
  String get commentaireModifier;

  /// No description provided for @commentaireSupprimer.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get commentaireSupprimer;

  /// No description provided for @commentaireSupprimerTitre.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce commentaire ?'**
  String get commentaireSupprimerTitre;

  /// No description provided for @commentaireSupprimerAide.
  ///
  /// In fr, this message translates to:
  /// **'Ses réponses disparaissent aussi.'**
  String get commentaireSupprimerAide;

  /// No description provided for @commentaireOptions.
  ///
  /// In fr, this message translates to:
  /// **'Options du commentaire'**
  String get commentaireOptions;

  /// No description provided for @commentaireAnonyme.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateur'**
  String get commentaireAnonyme;

  /// No description provided for @signalerAction.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get signalerAction;

  /// No description provided for @signalerTitre.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi signaler ce contenu ?'**
  String get signalerTitre;

  /// No description provided for @signalerAide.
  ///
  /// In fr, this message translates to:
  /// **'Un administrateur l\'examine et peut le supprimer. L\'auteur ne sait pas qui l\'a signalé.'**
  String get signalerAide;

  /// No description provided for @signalerInsulte.
  ///
  /// In fr, this message translates to:
  /// **'Insulte ou menace'**
  String get signalerInsulte;

  /// No description provided for @signalerMensonge.
  ///
  /// In fr, this message translates to:
  /// **'C\'est faux'**
  String get signalerMensonge;

  /// No description provided for @signalerPublicite.
  ///
  /// In fr, this message translates to:
  /// **'Publicité ou arnaque'**
  String get signalerPublicite;

  /// No description provided for @signalerDonnee.
  ///
  /// In fr, this message translates to:
  /// **'Donnée personnelle'**
  String get signalerDonnee;

  /// No description provided for @signalerAutre.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get signalerAutre;

  /// No description provided for @signalerMerci.
  ///
  /// In fr, this message translates to:
  /// **'Merci. Un administrateur va l\'examiner.'**
  String get signalerMerci;

  /// No description provided for @noteLivreurANoter.
  ///
  /// In fr, this message translates to:
  /// **'Livraisons à noter'**
  String get noteLivreurANoter;

  /// No description provided for @noteLivreurNoter.
  ///
  /// In fr, this message translates to:
  /// **'Noter'**
  String get noteLivreurNoter;

  /// No description provided for @noteLivreurTitre.
  ///
  /// In fr, this message translates to:
  /// **'Votre note pour {nom}'**
  String noteLivreurTitre(String nom);

  /// No description provided for @noteLivreurAide.
  ///
  /// In fr, this message translates to:
  /// **'Le livreur voit votre note et votre explication. Les autres restaurants voient seulement sa moyenne.'**
  String get noteLivreurAide;

  /// No description provided for @noteLivreurExplication.
  ///
  /// In fr, this message translates to:
  /// **'Explication'**
  String get noteLivreurExplication;

  /// No description provided for @noteLivreurExplicationRequise.
  ///
  /// In fr, this message translates to:
  /// **'Expliquez pourquoi vous donnez moins de 3 étoiles.'**
  String get noteLivreurExplicationRequise;

  /// No description provided for @noteLivreurEnregistree.
  ///
  /// In fr, this message translates to:
  /// **'Note enregistrée.'**
  String get noteLivreurEnregistree;

  /// No description provided for @noteLivreurPonctuel.
  ///
  /// In fr, this message translates to:
  /// **'Ponctuel'**
  String get noteLivreurPonctuel;

  /// No description provided for @noteLivreurSoigneux.
  ///
  /// In fr, this message translates to:
  /// **'Soigneux'**
  String get noteLivreurSoigneux;

  /// No description provided for @noteLivreurPoli.
  ///
  /// In fr, this message translates to:
  /// **'Poli'**
  String get noteLivreurPoli;

  /// No description provided for @noteLivreurRetard.
  ///
  /// In fr, this message translates to:
  /// **'En retard'**
  String get noteLivreurRetard;

  /// No description provided for @noteLivreurAbime.
  ///
  /// In fr, this message translates to:
  /// **'Repas abîmé'**
  String get noteLivreurAbime;

  /// No description provided for @noteLivreurImpoli.
  ///
  /// In fr, this message translates to:
  /// **'Impoli'**
  String get noteLivreurImpoli;

  /// No description provided for @mesNotesTitre.
  ///
  /// In fr, this message translates to:
  /// **'Mes notes'**
  String get mesNotesTitre;

  /// No description provided for @mesNotesAide.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =0{Aucune note pour le moment} =1{1 note reçue} other{{n} notes reçues}}'**
  String mesNotesAide(int n);

  /// No description provided for @mesNotesVide.
  ///
  /// In fr, this message translates to:
  /// **'Aucune note pour le moment'**
  String get mesNotesVide;

  /// No description provided for @mesNotesVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les restaurants peuvent vous noter après chaque livraison.'**
  String get mesNotesVideAide;

  /// No description provided for @mesNotesContester.
  ///
  /// In fr, this message translates to:
  /// **'Contester'**
  String get mesNotesContester;

  /// No description provided for @mesNotesContesterTitre.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi contester cette note ?'**
  String get mesNotesContesterTitre;

  /// No description provided for @mesNotesContesterAide.
  ///
  /// In fr, this message translates to:
  /// **'Un administrateur l\'examine. S\'il vous donne raison, elle ne compte plus dans votre moyenne.'**
  String get mesNotesContesterAide;

  /// No description provided for @moderationSignales.
  ///
  /// In fr, this message translates to:
  /// **'Signalés'**
  String get moderationSignales;

  /// No description provided for @moderationLivreurs.
  ///
  /// In fr, this message translates to:
  /// **'Livreurs'**
  String get moderationLivreurs;

  /// No description provided for @moderationSupprimer.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get moderationSupprimer;

  /// No description provided for @moderationSupprimerTitre.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce contenu ?'**
  String get moderationSupprimerTitre;

  /// No description provided for @moderationSupprimerAide.
  ///
  /// In fr, this message translates to:
  /// **'Il disparaît de l\'application et son auteur reçoit le motif. Vous pourrez le remettre en ligne.'**
  String get moderationSupprimerAide;

  /// No description provided for @moderationGarder.
  ///
  /// In fr, this message translates to:
  /// **'Garder'**
  String get moderationGarder;

  /// No description provided for @moderationRemettre.
  ///
  /// In fr, this message translates to:
  /// **'Remettre en ligne'**
  String get moderationRemettre;

  /// No description provided for @moderationSupprime.
  ///
  /// In fr, this message translates to:
  /// **'Supprimé'**
  String get moderationSupprime;

  /// No description provided for @moderationSignalePar.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{Signalé 1 fois} other{Signalé {n} fois}} : {motifs}'**
  String moderationSignalePar(int n, String motifs);

  /// No description provided for @moderationVide.
  ///
  /// In fr, this message translates to:
  /// **'Rien à examiner'**
  String get moderationVide;

  /// No description provided for @moderationVideAide.
  ///
  /// In fr, this message translates to:
  /// **'Les avis, commentaires et notes signalés arrivent ici.'**
  String get moderationVideAide;

  /// No description provided for @moderationListeVide.
  ///
  /// In fr, this message translates to:
  /// **'Rien dans cette liste.'**
  String get moderationListeVide;

  /// No description provided for @moderationASupprimer.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 contenu signalé} other{{n} contenus signalés}}'**
  String moderationASupprimer(int n);

  /// No description provided for @moderationNoteDe.
  ///
  /// In fr, this message translates to:
  /// **'{restaurant} note {livreur}'**
  String moderationNoteDe(String restaurant, String livreur);

  /// No description provided for @aideClientAvisQ.
  ///
  /// In fr, this message translates to:
  /// **'Comment noter un restaurant ou commenter un plat ?'**
  String get aideClientAvisQ;

  /// No description provided for @aideClientAvisR.
  ///
  /// In fr, this message translates to:
  /// **'Après une commande livrée ou servie, ouvrez son suivi : donnez de 1 à 5 étoiles et commentez un plat ou la livraison. Un contenu choquant ? Touchez les trois points, puis Signaler.'**
  String get aideClientAvisR;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
