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

  /// No description provided for @modeDemo.
  ///
  /// In fr, this message translates to:
  /// **'Mode démo (données simulées)'**
  String get modeDemo;

  /// No description provided for @modeDemoAide.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un rôle pour parcourir l\'application sans serveur.'**
  String get modeDemoAide;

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

  /// No description provided for @espaceEnPreparation.
  ///
  /// In fr, this message translates to:
  /// **'Espace {role}'**
  String espaceEnPreparation(String role);

  /// No description provided for @espaceEnPreparationAide.
  ///
  /// In fr, this message translates to:
  /// **'Ces écrans arrivent dès que leur maquette est validée.'**
  String get espaceEnPreparationAide;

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
  /// **'Le paiement a échoué. Réessayez ou payez en espèces.'**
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

  /// No description provided for @actionReserverPour.
  ///
  /// In fr, this message translates to:
  /// **'Réserver pour {jour} à {heure}'**
  String actionReserverPour(String jour, String heure);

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

  /// No description provided for @panierNouveauTitre.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau panier ?'**
  String get panierNouveauTitre;

  /// No description provided for @panierNouveauTexte.
  ///
  /// In fr, this message translates to:
  /// **'Votre panier contient des plats de {ancien}. Les retirer pour commander chez {nouveau} ?'**
  String panierNouveauTexte(String ancien, String nouveau);

  /// No description provided for @panierNouveauConfirmer.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau panier'**
  String get panierNouveauConfirmer;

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

  /// No description provided for @suiviArriveeVers.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée vers {heure}'**
  String suiviArriveeVers(String heure);

  /// No description provided for @suiviPreteVers.
  ///
  /// In fr, this message translates to:
  /// **'Prête vers {heure}'**
  String suiviPreteVers(String heure);

  /// No description provided for @suiviNumero.
  ///
  /// In fr, this message translates to:
  /// **'Commande {numero}'**
  String suiviNumero(String numero);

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
  /// **'Paiement remboursé.'**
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

  /// No description provided for @reservationPlacesRestantes.
  ///
  /// In fr, this message translates to:
  /// **'{n, plural, =1{1 place restante à {heure}} other{{n} places restantes à {heure}}}'**
  String reservationPlacesRestantes(int n, String heure);

  /// No description provided for @reservationChoisirHeure.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une heure'**
  String get reservationChoisirHeure;

  /// No description provided for @reservationGratuit.
  ///
  /// In fr, this message translates to:
  /// **'Gratuit · le restaurant confirme votre table'**
  String get reservationGratuit;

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
  /// **'Vous pourrez noter ce restaurant après une commande livrée ou servie.'**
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

  /// No description provided for @profilModeDemoAide.
  ///
  /// In fr, this message translates to:
  /// **'Les restaurants, les commandes, les réservations et le paiement Mobile Money sont simulés sur ce téléphone. Rien n\'est envoyé à un serveur et aucun argent n\'est débité. Les données s\'effacent quand l\'app est fermée.'**
  String get profilModeDemoAide;

  /// No description provided for @profilTelephone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get profilTelephone;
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
