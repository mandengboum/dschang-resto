// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get nomApp => 'Dschang Saveurs';

  @override
  String get connexionTitre => 'Sign in';

  @override
  String get connexionSousTitre => 'Order, book and manage restaurants in Dschang.';

  @override
  String get champEmail => 'Email';

  @override
  String get champMotDePasse => 'Password';

  @override
  String get actionSeConnecter => 'Sign in';

  @override
  String get actionSeDeconnecter => 'Sign out';

  @override
  String get roleClient => 'Customer';

  @override
  String get roleRestaurateur => 'Restaurant owner';

  @override
  String get roleLivreur => 'Delivery rider';

  @override
  String get roleAdmin => 'Administrator';

  @override
  String get langue => 'Language';

  @override
  String get actionReessayer => 'Try again';

  @override
  String montantXaf(String montant) {
    return '$montant FCFA';
  }

  @override
  String get erreurReseau => 'No connection. Check your network and try again.';

  @override
  String get reveilServeur => 'Connecting to the server. This can take 1 to 2 minutes.';

  @override
  String get erreurInconnue => 'Something went wrong. Try again in a moment.';

  @override
  String get erreurIdentifiants => 'Wrong email or password.';

  @override
  String get erreurSessionExpiree => 'Your session has expired. Sign in again.';

  @override
  String get erreurAccesRefuse => 'You don\'t have access to this action.';

  @override
  String get erreurIntrouvable => 'Not found.';

  @override
  String get erreurTropDeTentatives => 'Too many attempts. Wait a few minutes.';

  @override
  String get erreurCodeInvalide => 'Wrong or expired code.';

  @override
  String get erreurTransitionInterdite => 'This order can no longer change status this way.';

  @override
  String get erreurPlatIndisponible => 'A dish in your basket is no longer available.';

  @override
  String get erreurRestaurantFerme => 'This restaurant is closed right now.';

  @override
  String get erreurHorsZone => 'The restaurant doesn\'t deliver to this neighbourhood.';

  @override
  String get erreurPaiementEnAttente => 'The payment isn\'t confirmed yet.';

  @override
  String get erreurPaiementEchoue => 'The payment failed. Please try again.';

  @override
  String get erreurCreneauComplet => 'This time slot is full. Pick another time.';

  @override
  String get erreurReservationsFermees => 'This restaurant isn\'t taking bookings right now.';

  @override
  String get erreurDatePassee => 'This date has already passed.';

  @override
  String get erreurCreneauInvalide => 'This time slot doesn\'t exist for this restaurant.';

  @override
  String get erreurDonneesInvalides => 'Some details are incorrect. Check the form.';

  @override
  String get erreurModeNonPropose => 'This restaurant doesn\'t offer this order type.';

  @override
  String get erreurServiceIndisponible => 'The service is temporarily unavailable. Try again in a moment.';

  @override
  String get erreurMotifRequis => 'Give a reason.';

  @override
  String get accueilLivrerA => 'Deliver to';

  @override
  String accueilQuartierDschang(String quartier) {
    return '$quartier, Dschang';
  }

  @override
  String accueilTitre(String prenom) {
    return 'What\'s for dinner tonight, $prenom?';
  }

  @override
  String get accueilTitreAnonyme => 'What\'s for dinner tonight?';

  @override
  String get accueilPlatDuJour => 'Dish of the day';

  @override
  String get accueilPopulaires => 'Popular in Dschang';

  @override
  String get notifications => 'Notifications';

  @override
  String get actionToutVoir => 'See all';

  @override
  String get actionAjouter => 'Add';

  @override
  String actionAjouterPlat(String plat) {
    return 'Add $plat to basket';
  }

  @override
  String get actionAjouterUn => 'Add one';

  @override
  String get actionRetirerUn => 'Remove one';

  @override
  String get actionAnnuler => 'Cancel';

  @override
  String get actionCommander => 'Place order';

  @override
  String get actionCompris => 'Got it';

  @override
  String get actionEffacer => 'Clear';

  @override
  String get actionEnregistrer => 'Save';

  @override
  String get actionModifier => 'Edit';

  @override
  String actionPayer(String montant) {
    return 'Pay $montant';
  }

  @override
  String get actionReserver => 'Book';

  @override
  String get actionRetour => 'Back';

  @override
  String get actionValider => 'Confirm';

  @override
  String get actionVoirPanier => 'View basket';

  @override
  String get ongletAccueil => 'Home';

  @override
  String get ongletRecherche => 'Search';

  @override
  String get ongletCommandes => 'Orders';

  @override
  String get ongletReservations => 'Bookings';

  @override
  String get ongletProfil => 'Profile';

  @override
  String get rechercheIndication => 'Ndolé, poulet DG, soya…';

  @override
  String rechercheServiDans(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'served in $n restaurants',
      one: 'served in 1 restaurant',
      zero: 'served nowhere',
    );
    return '$_temp0';
  }

  @override
  String get rechercheAucunResultat => 'No results. Try another dish or remove a filter.';

  @override
  String get actionRechercher => 'Search';

  @override
  String get rechercheEffacerFiltres => 'Clear filters';

  @override
  String get chargementEnCours => 'Loading';

  @override
  String get filtreLivraison => 'Delivery';

  @override
  String get filtreQuartier => 'Neighbourhood';

  @override
  String get quartierAutre => 'Other';

  @override
  String get quartierAutreNom => 'Neighbourhood name';

  @override
  String get quartierAutreErreur => 'Enter the neighbourhood name (2 to 40 characters).';

  @override
  String get filtrePrix => 'Price';

  @override
  String filtrePrixMax(String montant) {
    return 'Up to $montant';
  }

  @override
  String get filtreNote4 => 'Rating 4+';

  @override
  String get filtreTous => 'All';

  @override
  String get restaurantOuvert => 'Open';

  @override
  String get restaurantFerme => 'Closed';

  @override
  String get platIndisponible => 'Unavailable';

  @override
  String get infoAujourdhui => 'Today';

  @override
  String get infoFraisLivraison => 'Delivery fee';

  @override
  String get infoUneTable => 'a table';

  @override
  String get modeLivraison => 'Delivery';

  @override
  String get modeEmporter => 'Takeaway';

  @override
  String get modeSurPlace => 'Dine in';

  @override
  String get categoriePlats => 'Mains';

  @override
  String get categorieGrillades => 'Grills';

  @override
  String get categorieEntrees => 'Starters';

  @override
  String get categorieDesserts => 'Desserts';

  @override
  String get categorieBoissons => 'Drinks';

  @override
  String get categorieAutres => 'Other';

  @override
  String get panierTitre => 'Your order';

  @override
  String get panierVide => 'Your basket is empty.';

  @override
  String get panierAjouterPlat => 'Add a dish';

  @override
  String get panierSousTotal => 'Subtotal';

  @override
  String get panierLivraison => 'Delivery';

  @override
  String get panierTotal => 'Total';

  @override
  String modeLivraisonAide(String montant) {
    return 'Delivery: $montant for the whole order, however many dishes.';
  }

  @override
  String get modeEmporterAide => 'You pick up your order at the restaurant: no delivery fee.';

  @override
  String get modeSurPlaceAide => 'You eat at the restaurant: no delivery fee.';

  @override
  String panierRestaurants(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n restaurants', one: '1 restaurant');
    return '$_temp0';
  }

  @override
  String panierPlusieurs(int n) {
    return '$n restaurants, one order for each';
  }

  @override
  String get panierAutreRestaurant => 'Add another restaurant';

  @override
  String get panierTotalRestaurant => 'Total for this restaurant';

  @override
  String panierEnvoyees(int n) {
    return '$n orders sent, one per restaurant.';
  }

  @override
  String panierEnvoiPartiel(String envoyees, String echecs) {
    return 'Order sent: $envoyees. Not sent yet: $echecs.';
  }

  @override
  String get paiementEspecesRemise => 'Cash on receipt';

  @override
  String paiementConfirmerPlusieurs(int n) {
    return 'You will receive $n payment requests, one per restaurant. Confirm each with your MoMo code.';
  }

  @override
  String get platAjouter => 'Add to basket';

  @override
  String get platAgrandirPhoto => 'Enlarge the photo';

  @override
  String get platSansDescription => 'The restaurant has not described this dish yet.';

  @override
  String platVoirRestaurant(String restaurant) {
    return 'See the menu of $restaurant';
  }

  @override
  String get suiviPaiementEspecesRecu => 'Paid in cash.';

  @override
  String get adresseTitre => 'Delivery address';

  @override
  String get adresseAjouter => 'Add your address';

  @override
  String get adresseAide => 'A landmark is enough: the rider calls you on arrival.';

  @override
  String get adresseRepere => 'Landmark (e.g. near the pharmacy)';

  @override
  String get adresseIndications => 'Directions (e.g. blue gate)';

  @override
  String get adresseTelephone => 'Phone';

  @override
  String get adresseRequise => 'Give a landmark.';

  @override
  String get erreurTelephone => 'A 9-digit Cameroon number, e.g. 690 12 34 41.';

  @override
  String get paiementTitre => 'Payment';

  @override
  String get paiementMtn => 'MTN Mobile Money';

  @override
  String get paiementOrange => 'Orange Money';

  @override
  String get paiementEspecesLivraison => 'Cash on delivery';

  @override
  String get paiementEspecesRetrait => 'Cash on pickup';

  @override
  String get paiementEspecesSurPlace => 'Cash at the restaurant';

  @override
  String get paiementNumeroMomo => 'Mobile Money number';

  @override
  String paiementDebitSur(String numero) {
    return 'Charged to $numero · Edit';
  }

  @override
  String get paiementAjouterNumero => 'Add the number to charge';

  @override
  String get paiementConfirmerTelephone => 'Then confirm on your phone with your MoMo PIN.';

  @override
  String get suiviRecue => 'Order sent';

  @override
  String get suiviAcceptee => 'Order accepted';

  @override
  String get suiviEnPreparation => 'Being prepared';

  @override
  String get suiviPreteLivraison => 'Ready, leaving soon';

  @override
  String get suiviPreteRetrait => 'Your order is ready';

  @override
  String get suiviEnRoute => 'Your order is on its way';

  @override
  String get suiviLivree => 'Order delivered';

  @override
  String get suiviRecuperee => 'Order collected';

  @override
  String get suiviServie => 'Enjoy your meal!';

  @override
  String get suiviRefusee => 'Order declined';

  @override
  String get suiviAnnulee => 'Order cancelled';

  @override
  String suiviNumero(String numero) {
    return 'Order $numero';
  }

  @override
  String suiviArriveeEntre(String debut, String fin) {
    return 'Arriving between $debut and $fin';
  }

  @override
  String suiviPreteEntre(String debut, String fin) {
    return 'Ready between $debut and $fin';
  }

  @override
  String suiviFourchette(int min, int max) {
    return '$min to $max';
  }

  @override
  String suiviRetard(String heure) {
    return 'Your order is running late. New expected time: $heure at the latest.';
  }

  @override
  String get suiviAnnulerRetardAide => 'The restaurant has not started your order. You can cancel it free of charge.';

  @override
  String get suiviAnnulerRetardTexte =>
      'The restaurant is too late: cancelling is free. If you paid by Mobile Money, you are refunded in full.';

  @override
  String get restoTempsTitre => 'How long until the meal is ready?';

  @override
  String get restoTempsAide => 'The customer sees this time, plus the courier\'s trip.';

  @override
  String restoTempsMinutes(int n) {
    return '$n min';
  }

  @override
  String restoPretPour(String heure) {
    return 'Ready for $heure';
  }

  @override
  String restoPretEnRetard(String heure) {
    return 'Due at $heure, running late';
  }

  @override
  String get restoAjouterTemps => 'Add time';

  @override
  String get restoAjouterTempsTitre => 'How many more minutes?';

  @override
  String get restoAjouterTempsAide => 'The customer gets the new time.';

  @override
  String restoTempsPlus(int n) {
    return '+ $n min';
  }

  @override
  String get restoMomentLivreur => 'The meal is almost ready: now is the time to offer the delivery.';

  @override
  String get restoPlatRemis => 'Meal handed to the courier';

  @override
  String restoPlatRemisAttente(String heure) {
    return 'Meal handed over at $heure. The courier must confirm.';
  }

  @override
  String get restoPlatRemisConfirme => 'Handover confirmed by both sides.';

  @override
  String get restoPlatRemisOubli => 'The courier says they have the meal. Confirm the handover.';

  @override
  String livreurPlatPretVers(String heure) {
    return 'Meal ready around $heure';
  }

  @override
  String get livreurPlatPasPret => 'You can confirm once the restaurant has marked the meal as ready.';

  @override
  String get livreurPlatPret => 'The meal is ready';

  @override
  String livreurPlatRemis(String heure) {
    return 'The restaurant says it handed you the meal at $heure. Confirm if you have it.';
  }

  @override
  String get adminRetard => 'Delivery delay';

  @override
  String adminRetardDetail(int total, int resto, int livreur) {
    return '$total min (restaurant $resto, courier $livreur)';
  }

  @override
  String get suiviMin => 'min';

  @override
  String suiviMotif(String motif) {
    return 'Reason: $motif';
  }

  @override
  String get suiviEchecAide =>
      'The restaurant couldn\'t take your order. If you paid by Mobile Money, you will be refunded.';

  @override
  String suiviArticles(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n items', one: '1 item');
    return '$_temp0';
  }

  @override
  String get suiviPaiementReussi => 'Mobile Money payment received.';

  @override
  String get suiviPaiementEnAttente => 'Payment pending: approve the request on your phone.';

  @override
  String get suiviPaiementRembourse => 'Payment refunded in full to your Mobile Money.';

  @override
  String suiviPaiementEspeces(String montant) {
    return 'To pay in cash: $montant';
  }

  @override
  String get etapeRecue => 'Received';

  @override
  String get etapePreparee => 'Prepared';

  @override
  String get etapePrete => 'Ready';

  @override
  String get etapeEnRoute => 'On the way';

  @override
  String get etapeLivree => 'Delivered';

  @override
  String get etapeRecuperee => 'Collected';

  @override
  String get etapeServie => 'Served';

  @override
  String get reservationTitre => 'Book a table';

  @override
  String get reservationDate => 'Date';

  @override
  String get reservationHeure => 'Time';

  @override
  String get reservationPersonnes => 'Guests';

  @override
  String get reservationDemande => 'Special request';

  @override
  String get reservationDemandeExemple => 'Birthday, a quiet table if possible';

  @override
  String get reservationAucunCreneau => 'No time slots that day. Try another date.';

  @override
  String reservationComplet(String heures) {
    return '$heures full';
  }

  @override
  String get reservationChoisirHeure => 'Pick a time';

  @override
  String get reservationEnvoyee => 'Request sent';

  @override
  String reservationEnvoyeeAide(String restaurant, String jour, String heure, int personnes) {
    String _temp0 = intl.Intl.pluralLogic(personnes, locale: localeName, other: '$personnes guests', one: '1 guest');
    return '$restaurant will confirm your table for $jour at $heure ($_temp0).';
  }

  @override
  String get erreurNomRequis => 'Enter your name to create the account.';

  @override
  String get erreurEmailDejaUtilise => 'An account already exists with this email.';

  @override
  String get erreurTelephoneDejaUtilise => 'An account already exists with this number.';

  @override
  String get erreurPaiementDejaReussi => 'This order is already paid.';

  @override
  String get erreurCommandeNonPayable => 'This order can\'t be paid by Mobile Money.';

  @override
  String get erreurIdempotenceConflit => 'This request was already sent with different details. Try again.';

  @override
  String get erreurModeNonLivraison => 'This order isn\'t a delivery.';

  @override
  String get erreurCreneauNonCommence => 'This time slot hasn\'t started yet.';

  @override
  String get erreurLivreurDejaInscrit => 'You\'re already registered as a rider.';

  @override
  String get erreurLivreurNonValide => 'Your rider account isn\'t approved yet.';

  @override
  String get erreurLivreurIndisponible => 'This rider isn\'t available right now.';

  @override
  String get erreurLivreurNonRattache => 'This rider doesn\'t deliver for this restaurant.';

  @override
  String get erreurCollaborationExistante => 'A request already exists with this restaurant.';

  @override
  String get erreurCodeRemiseInvalide => 'Wrong handover code. Ask the customer again.';

  @override
  String get erreurTropDEssaisCode => 'Too many wrong codes. The restaurant must unlock the delivery.';

  @override
  String get erreurCommandeRequise => 'You can give your opinion after an order is delivered or served.';

  @override
  String get erreurPeriodeInvalide => 'This period isn\'t valid.';

  @override
  String get erreurPeriodeTropLongue => 'Pick a shorter period.';

  @override
  String nombreAvis(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n reviews', one: '1 review');
    return '$_temp0';
  }

  @override
  String get commandesVide => 'No orders yet.';

  @override
  String get commandesVideAide => 'Pick a restaurant and place your first order.';

  @override
  String get commandesExplorer => 'Find a restaurant';

  @override
  String get commandesEnCours => 'In progress';

  @override
  String get commandesTerminees => 'Completed';

  @override
  String get reservationsVide => 'No bookings yet.';

  @override
  String get reservationsVideAide => 'Book a table from a restaurant\'s page.';

  @override
  String get reservationStatutDemandee => 'Pending';

  @override
  String get reservationStatutConfirmee => 'Confirmed';

  @override
  String get reservationStatutRefusee => 'Declined';

  @override
  String get reservationStatutAnnulee => 'Cancelled';

  @override
  String get reservationStatutHonoree => 'Honoured';

  @override
  String get reservationStatutAbsent => 'No-show';

  @override
  String get reservationAnnuler => 'Cancel booking';

  @override
  String get reservationAnnulerConfirmer => 'Cancel this booking?';

  @override
  String get reservationGarder => 'Keep';

  @override
  String reservationLigne(String jour, String heure, int personnes) {
    String _temp0 = intl.Intl.pluralLogic(personnes, locale: localeName, other: '$personnes people', one: '1 person');
    return '$jour at $heure · $_temp0';
  }

  @override
  String get profilTelephone => 'Phone';

  @override
  String get actionAccepter => 'Accept';

  @override
  String get actionConfirmer => 'Confirm';

  @override
  String get actionRefuser => 'Decline';

  @override
  String get proMotif => 'Reason';

  @override
  String get proDisponible => 'Available';

  @override
  String get proIndisponible => 'Unavailable';

  @override
  String get proLivreurIndependant => 'Independent';

  @override
  String get proLivreurRestaurant => 'In-house';

  @override
  String get proMoyenMoto => 'Motorbike';

  @override
  String get proMoyenVelo => 'Bicycle';

  @override
  String get proMoyenVoiture => 'Car';

  @override
  String get proMoyenPied => 'On foot';

  @override
  String get proPeriodeJour => 'Day';

  @override
  String get proPeriodeSemaine => 'Week';

  @override
  String get proPeriodeMois => 'Month';

  @override
  String proIlYASecondes(int n) {
    return '$n s ago';
  }

  @override
  String proIlYAMinutes(int n) {
    return '$n min ago';
  }

  @override
  String proIlYAHeures(int n) {
    return '$n h ago';
  }

  @override
  String proDuAu(String du, String au) {
    return '$du to $au';
  }

  @override
  String get proChiffreAffaires => 'Revenue';

  @override
  String proCommandesPanierMoyen(int n, String panier) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n orders · average $panier',
      one: '1 order · average $panier',
      zero: 'No orders',
    );
    return '$_temp0';
  }

  @override
  String get proPlatsLesPlusVendus => 'Best-selling dishes';

  @override
  String get proAucuneVente => 'No sales in this period.';

  @override
  String proVendus(int n) {
    return '$n sold';
  }

  @override
  String get proGraphiqueVentes => 'Revenue per day';

  @override
  String get proTelechargerRapport => 'Download the PDF report';

  @override
  String get restoEspace => 'Restaurant area';

  @override
  String get restoOngletCommandes => 'Orders';

  @override
  String get restoOngletCarte => 'Menu';

  @override
  String get restoOngletLivreurs => 'Riders';

  @override
  String get restoOngletStats => 'Stats';

  @override
  String get restoTuileCommandes => 'orders today';

  @override
  String get restoTuileChiffre => 'FCFA today';

  @override
  String get restoTuileReservations => 'bookings today';

  @override
  String get restoFileNouvelles => 'New';

  @override
  String get restoFileEnCours => 'In progress';

  @override
  String get restoFilePretes => 'Ready';

  @override
  String get restoCommandesVide => 'No orders here for now.';

  @override
  String get restoCommandesVideAide => 'New orders show up live, no refresh needed.';

  @override
  String get restoPaiementEspeces => 'Cash';

  @override
  String get restoPaiementMomoPaye => 'MoMo paid';

  @override
  String get restoPaiementMomoAttente => 'MoMo pending';

  @override
  String restoRefuserTitre(String numero) {
    return 'Decline order $numero';
  }

  @override
  String get restoMotifRupture => 'Dish sold out';

  @override
  String get restoMotifTropDeCommandes => 'Too many orders';

  @override
  String get restoMotifFermeture => 'Closing';

  @override
  String get restoLancerPreparation => 'Start preparing';

  @override
  String get restoMarquerPrete => 'Mark as ready';

  @override
  String get restoRemiseClient => 'Handed to customer';

  @override
  String get restoServie => 'Served';

  @override
  String get restoAttribuerLivreur => 'Assign a rider';

  @override
  String get restoChoisirLivreur => 'Choose a rider';

  @override
  String restoCourseProposee(String nom) {
    return 'Delivery offered to $nom.';
  }

  @override
  String get restoCourseEnAttente => 'waiting for reply';

  @override
  String get restoCourseAcceptee => 'heading to the restaurant';

  @override
  String get restoCourseEnRoute => 'heading to the customer';

  @override
  String get restoCarteTitre => 'My menu';

  @override
  String get restoAjouterPlat => 'Add';

  @override
  String get restoCarteVide => 'Your menu is empty.';

  @override
  String get restoCarteVideAide => 'Add your dishes to start receiving orders.';

  @override
  String get restoCategorieEntrees => 'Starters';

  @override
  String get restoCategoriePlats => 'Mains';

  @override
  String get restoCategorieGrillades => 'Grills';

  @override
  String get restoCategorieBoissons => 'Drinks';

  @override
  String get restoCategorieDesserts => 'Desserts';

  @override
  String get restoCategorieAutres => 'Other';

  @override
  String get restoPlatIndisponible => 'Unavailable today';

  @override
  String restoDisponibiliteDe(String plat) {
    return 'Availability of $plat';
  }

  @override
  String get restoNouveauPlat => 'New dish';

  @override
  String get restoModifierPlat => 'Edit dish';

  @override
  String get restoChampNomPlat => 'Dish name';

  @override
  String get restoChampPrix => 'Price';

  @override
  String get restoChampDescription => 'Description (optional)';

  @override
  String get restoSupprimerPlat => 'Delete dish';

  @override
  String restoSupprimerPlatTitre(String plat) {
    return 'Delete “$plat”?';
  }

  @override
  String get restoSupprimerPlatTexte => 'The dish disappears from the menu. Past orders are not affected.';

  @override
  String restoPersonnes(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n guests', one: '1 guest');
    return '$_temp0';
  }

  @override
  String get restoClientArrive => 'Arrived';

  @override
  String get restoReservationsVide => 'No bookings that day.';

  @override
  String get restoReservationsVideAide => 'Customer requests show up here, to confirm or decline.';

  @override
  String get restoLivreursTitre => 'Riders';

  @override
  String get restoAjouterLivreur => 'Add a rider';

  @override
  String get restoAjouterLivreurAide => 'An in-house rider who only delivers your orders.';

  @override
  String get restoChampNomLivreur => 'Rider name';

  @override
  String get restoDemandesCollaboration => 'Partnership requests';

  @override
  String get restoMesLivreurs => 'My riders';

  @override
  String get restoLivreursVide => 'No riders yet.';

  @override
  String get restoLivreursVideAide => 'Add an in-house rider or accept a request.';

  @override
  String get restoVentesTitre => 'Sales';

  @override
  String get livreurEspace => 'Rider area';

  @override
  String livreurBonjour(String prenom) {
    return 'Hello $prenom';
  }

  @override
  String get livreurOngletCourses => 'Deliveries';

  @override
  String get livreurHorsLigne => 'You are offline. Switch to available to receive deliveries.';

  @override
  String get livreurCourseEnCours => 'Current delivery';

  @override
  String get livreurCoursesProposees => 'Offered deliveries';

  @override
  String get livreurOuvrir => 'Open';

  @override
  String get livreurAucuneCourse => 'No delivery offered.';

  @override
  String get livreurAucuneCourseAide => 'Partner restaurants offer you their deliveries here.';

  @override
  String get livreurAucuneCourseHorsLigne => 'Switch to available to receive some.';

  @override
  String livreurRetrait(String resto) {
    return 'Pick-up: $resto';
  }

  @override
  String livreurLivraisonA(String lieu) {
    return 'Drop-off: $lieu';
  }

  @override
  String livreurAEncaisser(String montant) {
    return 'To collect: $montant';
  }

  @override
  String get livreurStatutAAttribuer => 'To assign';

  @override
  String get livreurStatutProposee => 'Offered';

  @override
  String get livreurStatutAcceptee => 'Accepted';

  @override
  String get livreurStatutRecuperee => 'Picked up';

  @override
  String livreurDirectionResto(String resto) {
    return 'Pick up at $resto';
  }

  @override
  String livreurDirectionClient(String quartier) {
    return 'Deliver to $quartier';
  }

  @override
  String livreurRecupererCommande(String numero) {
    return 'Order $numero to pick up';
  }

  @override
  String get livreurAppelerClient => 'Call the customer';

  @override
  String get livreurCopierNumero => 'Copy number';

  @override
  String get livreurJaiRecupere => 'I picked up the meal';

  @override
  String get livreurCodeRemise => 'Handover code from the customer';

  @override
  String livreurCodeIncorrect(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Wrong code, $n tries left.',
      one: 'Wrong code, 1 try left.',
      zero: 'Wrong code. No tries left: call the restaurant.',
    );
    return '$_temp0';
  }

  @override
  String get livreurConfirmerLivraison => 'Confirm delivery';

  @override
  String livreurCourseTerminee(String gain) {
    return 'Delivery done · + $gain';
  }

  @override
  String get livreurHistorique => 'History';

  @override
  String get livreurGains => 'Earnings';

  @override
  String livreurEspecesEncaissees(String montant) {
    return 'Cash received from customers: $montant';
  }

  @override
  String get livreurParRestaurant => 'By restaurant';

  @override
  String livreurNombreCourses(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n deliveries', one: '1 delivery');
    return '$_temp0';
  }

  @override
  String get livreurCoursesTerminees => 'Completed deliveries';

  @override
  String get livreurHistoriqueVide => 'No completed delivery in this period.';

  @override
  String get livreurHistoriqueVideAide => 'Your deliveries show up here once handed over.';

  @override
  String get livreurMoyen => 'Vehicle';

  @override
  String get livreurRestaurantsPartenaires => 'Partner restaurants';

  @override
  String get livreurAucunPartenaire => 'None yet.';

  @override
  String get adminEspace => 'Administration';

  @override
  String get adminTableauTitre => 'Dashboard';

  @override
  String get adminOngletTableau => 'Dashboard';

  @override
  String get adminOngletRestaurants => 'Restaurants';

  @override
  String get adminOngletComptes => 'Accounts';

  @override
  String get adminOngletRapports => 'Reports';

  @override
  String get adminTuileCommandes => 'Orders';

  @override
  String adminTuileRestaurants(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'active restaurants · $n pending',
      zero: 'active restaurants',
    );
    return '$_temp0';
  }

  @override
  String get adminTuileCommissions => 'Commissions';

  @override
  String get adminATraiter => 'To do';

  @override
  String adminRestaurantsAValider(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n restaurants to approve',
      one: '1 restaurant to approve',
    );
    return '$_temp0';
  }

  @override
  String adminLivreursAValider(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n riders to approve',
      one: '1 rider to approve',
    );
    return '$_temp0';
  }

  @override
  String get adminCommandesParStatut => 'Orders by status';

  @override
  String get adminStatutPrete => 'Ready';

  @override
  String get adminParMode => 'By mode';

  @override
  String adminNombreCommandes(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n orders', one: '1 order');
    return '$_temp0';
  }

  @override
  String get adminVentesParJour => 'Revenue per day';

  @override
  String get adminRestaurantsTitre => 'Restaurants';

  @override
  String get adminEnAttente => 'Pending';

  @override
  String get adminValides => 'Approved';

  @override
  String get adminSuspendus => 'Suspended';

  @override
  String get adminRefuses => 'Declined';

  @override
  String get adminValider => 'Approve';

  @override
  String get adminValide => 'Approved';

  @override
  String get adminSuspendre => 'Suspend';

  @override
  String get adminReactiver => 'Reactivate';

  @override
  String get adminVoirAvis => 'See reviews';

  @override
  String adminRefuserTitre(String nom) {
    return 'Decline $nom';
  }

  @override
  String adminSuspendreTitre(String nom) {
    return 'Suspend $nom';
  }

  @override
  String get adminMotifPieces => 'Missing documents';

  @override
  String get adminMotifAdresse => 'Address not found';

  @override
  String get adminMotifPlaintes => 'Repeated complaints';

  @override
  String get adminMotifPieceIllisible => 'Unreadable ID';

  @override
  String get adminMotifInjurieux => 'Abusive language';

  @override
  String get adminMotifHorsSujet => 'Off-topic';

  @override
  String get adminDecisionEnregistree => 'Decision saved.';

  @override
  String get adminRestaurantsVide => 'No restaurant in this list.';

  @override
  String get adminRestaurantsVideAide => 'New sign-ups arrive in “Pending”.';

  @override
  String get adminComptesTitre => 'Accounts';

  @override
  String get adminLivreurs => 'Riders';

  @override
  String get adminAvis => 'Reviews';

  @override
  String get adminLivreursVide => 'No rider in this list.';

  @override
  String get adminLivreursVideAide => 'Registered independent riders show up here.';

  @override
  String get adminAvisVide => 'No reviews yet.';

  @override
  String get adminRapportsTitre => 'Reports';

  @override
  String get adminRapportGlobal => 'Platform report';

  @override
  String get adminAnnonce => 'Announcement';

  @override
  String get adminAnnonceAide => 'Sent as a notification, in French and English depending on each person\'s language.';

  @override
  String get adminCibleTous => 'Everyone';

  @override
  String get adminCibleClients => 'Customers';

  @override
  String get adminCibleRestaurateurs => 'Restaurants';

  @override
  String get adminCibleLivreurs => 'Riders';

  @override
  String get adminTitreFr => 'Title (French)';

  @override
  String get adminTitreEn => 'Title (English)';

  @override
  String get adminTexteFr => 'Text (French)';

  @override
  String get adminTexteEn => 'Text (English)';

  @override
  String get adminPublierAnnonce => 'Publish announcement';

  @override
  String get adminAnnoncePubliee => 'Announcement published.';

  @override
  String get proStatutLivree => 'Delivered';

  @override
  String get proStatutAnnulee => 'Cancelled';

  @override
  String get adminStatutRecue => 'Received';

  @override
  String get adminStatutAcceptee => 'Accepted';

  @override
  String get adminStatutEnPreparation => 'Preparing';

  @override
  String get adminStatutEnRoute => 'On the way';

  @override
  String get adminStatutServie => 'Served';

  @override
  String get adminStatutRefusee => 'Declined';

  @override
  String get adminReservations => 'Bookings';

  @override
  String get adminUtilisateurs => 'Users';

  @override
  String get adminRechercherCompte => 'Search accounts';

  @override
  String get adminRechercherCompteAide => 'Name, phone or email';

  @override
  String get adminTousRoles => 'All';

  @override
  String adminSuspendreCompte(String nom) {
    return 'Suspend $nom\'s account';
  }

  @override
  String get adminMotifImpayes => 'Unpaid orders';

  @override
  String get adminMotifComportement => 'Abusive behaviour';

  @override
  String get adminMotifFauxCompte => 'Fake account';

  @override
  String get adminComptesVide => 'No accounts found';

  @override
  String get adminComptesVideAide => 'Change the role or the search.';

  @override
  String adminNombreComptes(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n accounts', one: '1 account');
    return '$_temp0';
  }

  @override
  String get adminVoirPlus => 'Show more';

  @override
  String get adminVous => 'you';

  @override
  String get adminCompteSuspendu => 'Suspended';

  @override
  String adminInscritLe(String date) {
    return 'Joined $date';
  }

  @override
  String get adminFiltreToutes => 'All';

  @override
  String get adminFiltreEchouees => 'Refused or cancelled';

  @override
  String get adminCommandesTitre => 'All orders';

  @override
  String get adminVoirCommandes => 'See all';

  @override
  String get adminRestaurant => 'Restaurant';

  @override
  String get adminTousRestaurants => 'All restaurants';

  @override
  String get adminCommandesVide => 'No orders in this period';

  @override
  String get adminCommandesVideAide => 'Pick another period, status or restaurant.';

  @override
  String get adminHistorique => 'History';

  @override
  String get adminPaiementMomo => 'Mobile Money';

  @override
  String get adminPaiementEspeces => 'Cash';

  @override
  String get adminPaiementEnAttente => 'pending';

  @override
  String get adminPaiementReussi => 'paid';

  @override
  String get adminPaiementEchoue => 'failed';

  @override
  String get adminPaiementRembourse => 'refunded';

  @override
  String get adminPaiementAEncaisser => 'to collect';

  @override
  String get livreurToutesCourses => 'All my deliveries';

  @override
  String get livreurToutesCoursesVideAide => 'Deliveries you accept, complete or that get cancelled show up here.';

  @override
  String get livreurFiltreLivrees => 'Delivered';

  @override
  String get livreurFiltreAnnulees => 'Cancelled';

  @override
  String proRapportEnregistre(String nom) {
    return 'Report saved: $nom';
  }

  @override
  String get proPartager => 'Share';

  @override
  String get erreurCompteSuspendu => 'This account is suspended. Please contact the Dschang Saveurs team.';

  @override
  String get actionAfficher => 'Show password';

  @override
  String get actionMasquer => 'Hide password';

  @override
  String get actionChangerNumero => 'Use another number';

  @override
  String get actionCreerMonCompte => 'Create my account';

  @override
  String get actionCreerUnCompte => 'Create an account';

  @override
  String get actionRecevoirCode => 'Get the code by SMS';

  @override
  String get adminModifierRoles => 'Roles';

  @override
  String get adminRoleAdminSoiMeme => 'You can\'t remove your own administrator role.';

  @override
  String get adminRoleAideAdmin => 'Manages accounts, restaurants and reports.';

  @override
  String get adminRoleAideClient => 'Always on: every account can order and book.';

  @override
  String get adminRoleAideLivreur => 'Delivers orders (courier profile to complete).';

  @override
  String get adminRoleAideRestaurateur => 'Runs a restaurant (to register, then approve).';

  @override
  String adminRolesDe(String nom) {
    return 'Roles of $nom';
  }

  @override
  String get adminRolesEffet => 'The account sees its new roles within 15 minutes, or at its next sign-in.';

  @override
  String get adminRolesEnregistres => 'Roles updated.';

  @override
  String get aideMotDePasse => 'At least 8 characters';

  @override
  String get authAccroche => 'The flavours of Dschang, at your fingertips.';

  @override
  String get authAtoutCommander => 'Order from restaurants in your neighbourhood, delivered or to take away.';

  @override
  String get authAtoutReserver => 'Book your table in seconds.';

  @override
  String get authAtoutPayer => 'Pay with MTN MoMo or Orange Money.';

  @override
  String get champCodeSms => 'Code received by SMS (6 digits)';

  @override
  String get champNom => 'Full name';

  @override
  String get champRequis => 'Required';

  @override
  String get champTelephoneFacultatif => 'Phone (optional)';

  @override
  String get compteActionInscrireRestaurant => 'Register my restaurant';

  @override
  String get compteDevenirRestaurateur => 'Become a restaurant owner';

  @override
  String get compteDevenirRestaurateurTexte =>
      'You keep your customer account and open a restaurant space. Your restaurant becomes visible to customers once the team approves it.';

  @override
  String get compteModifierNom => 'Edit my name';

  @override
  String get compteRejoindre => 'Join Dschang Saveurs';

  @override
  String get connexionAide => 'With Google or a code sent by email.';

  @override
  String connexionCodeEnvoye(String telephone) {
    return 'Code sent to $telephone. It is valid for 5 minutes.';
  }

  @override
  String get connexionParSms => 'By SMS';

  @override
  String get connexionPasDeCompte => 'No account yet?';

  @override
  String get connexionPremiereFois =>
      'First sign-in with this number: enter your name to create your customer account.';

  @override
  String get erreurEmailFormat => 'Enter a valid email address, for example name@example.cm.';

  @override
  String get erreurIdentifiantsVides => 'Enter your email and password.';

  @override
  String get erreurMotDePasseCourt => 'The password must be at least 8 characters.';

  @override
  String get erreurTelephoneFormat => 'Enter the 9 digits of the number, for example 690 12 34 56.';

  @override
  String get erreurTelephoneRequis => 'A phone number is required for couriers.';

  @override
  String espaceAller(String espace) {
    return 'Go to the $espace space';
  }

  @override
  String get espaceRetourClient => 'Back to customer space';

  @override
  String get espacesAide => 'One account: order as a customer and run your business.';

  @override
  String get espacesTitre => 'My spaces';

  @override
  String get inscriptionClientAide => 'Order and book';

  @override
  String get inscriptionClientSuite => 'You can also become a restaurant owner or courier later, from your profile.';

  @override
  String get inscriptionDejaUnCompte => 'Already have an account?';

  @override
  String get inscriptionJeSuis => 'Choose the type of account.';

  @override
  String get inscriptionLivreurAide => 'Deliver orders';

  @override
  String get inscriptionLivreurSuite => 'The team checks your courier profile before your first deliveries.';

  @override
  String get inscriptionRestaurateurAide => 'Run my restaurant';

  @override
  String get inscriptionRestaurateurSuite =>
      'Right after, you\'ll register your restaurant. Customers will see it once the team approves it.';

  @override
  String get inscriptionTitre => 'Create an account';

  @override
  String get livreurActionEnvoyer => 'Send my request';

  @override
  String get livreurBandeauEnAttente =>
      'Your courier profile is awaiting approval by the team. You\'ll get deliveries as soon as it\'s approved.';

  @override
  String get livreurBandeauRefuse =>
      'Your courier request was declined. Contact the Dschang Saveurs team to learn more.';

  @override
  String get livreurBandeauSuspendu => 'Your courier profile is suspended. Contact the Dschang Saveurs team.';

  @override
  String get livreurDevenirAide =>
      'Deliver orders for Dschang restaurants. The team checks each profile before the first deliveries.';

  @override
  String get livreurDevenirTitre => 'Become a courier';

  @override
  String get restoActionSoumettre => 'Send for approval';

  @override
  String restoBandeauEnAttente(String nom) {
    return '$nom is awaiting approval by the team. Prepare your menu now: it goes live once approved.';
  }

  @override
  String restoBandeauRefuse(String nom) {
    return '$nom was not approved. Fix its details from your profile, then contact the team.';
  }

  @override
  String restoBandeauSuspendu(String nom) {
    return '$nom is suspended and hidden from customers. Contact the Dschang Saveurs team.';
  }

  @override
  String get restoChampAdresse => 'Address';

  @override
  String get restoChampAdresseExemple => 'E.g. Marché A, opposite the pharmacy';

  @override
  String get restoChampCuisines => 'Cuisines';

  @override
  String get restoChampFraisLivraison => 'Delivery fee';

  @override
  String get restoChampHoraires => 'Opening days and hours';

  @override
  String get restoChampNom => 'Restaurant name';

  @override
  String get restoChampQuartier => 'Neighbourhood';

  @override
  String get restoChampServices => 'Services offered';

  @override
  String get restoEnregistre => 'Restaurant details saved.';

  @override
  String get restoFermeture => 'Closing';

  @override
  String restoFormulaireIncomplet(String champs) {
    return 'Still missing: $champs.';
  }

  @override
  String get restoInscrireAide =>
      'Introduce your restaurant. The team checks it, then makes it visible to Dschang customers.';

  @override
  String get restoInscrireTitre => 'Register my restaurant';

  @override
  String get restoMonRestaurant => 'My restaurant';

  @override
  String get restoMonRestaurantAide => 'Photos, video, cuisines, hours and services';

  @override
  String get restoOuverture => 'Opening';

  @override
  String get actionChangerEmail => 'Change email';

  @override
  String get actionContinuerGoogle => 'Continue with Google';

  @override
  String get actionModifierInformations => 'Edit my details';

  @override
  String get actionRecevoirMonCode => 'Get my code';

  @override
  String get actionRenvoyerCode => 'Resend code';

  @override
  String get champCodeEmail => 'Code received by email';

  @override
  String get champNumeroMobileMoney => 'Mobile Money number';

  @override
  String get connexionMotDePasseAide => 'For accounts that have a password, such as the administrator.';

  @override
  String get connexionParEmail => 'Email code';

  @override
  String get connexionParMotDePasse => 'Password';

  @override
  String get connexionPremiereFoisEmail =>
      'No account with this email yet? Enter your name to create your customer account.';

  @override
  String get erreurGoogle => 'Google sign-in failed. Try again or use an email code.';

  @override
  String get motDePasseChanger => 'Change my password';

  @override
  String get motDePasseActuel => 'Current password';

  @override
  String get motDePasseNouveau => 'New password';

  @override
  String get motDePasseConfirmation => 'Repeat the new password';

  @override
  String get motDePasseAfficher => 'Show passwords';

  @override
  String get motDePasseActuelRequis => 'Enter your current password.';

  @override
  String get motDePasseDifferents => 'The two new passwords do not match.';

  @override
  String get motDePasseChange => 'Password changed. Your other devices are signed out.';

  @override
  String get erreurMotDePasseIncorrect => 'The current password is incorrect.';

  @override
  String motDePasseLongueur(int min) {
    return 'At least $min characters';
  }

  @override
  String motDePasseTropCourt(int min) {
    return 'The new password must have at least $min characters.';
  }

  @override
  String get erreurMotDePasseRequis => 'This account can only sign in with its password.';

  @override
  String get googleNonConfigure => 'Google sign-in is not set up in this version of the app yet.';

  @override
  String get inscriptionAdresseFacultative => 'Address or landmark (optional)';

  @override
  String get inscriptionEmailAide => 'We\'ll send you a 6-digit code to confirm.';

  @override
  String get inscriptionFormulaireIncomplet => 'Fill in the required fields before continuing.';

  @override
  String get inscriptionGoogleCompleter => 'First fill in the fields for your role, then continue with Google.';

  @override
  String get inscriptionQuartierFacultatif => 'Neighbourhood (optional)';

  @override
  String get livreurChampCni => 'National ID card number';

  @override
  String get livreurChampImmatriculation => 'Motorbike plate number (optional)';

  @override
  String get livreurChampPermis => 'Driving licence number (optional)';

  @override
  String get livreurChampUrgenceNom => 'Emergency contact name';

  @override
  String get livreurChampUrgenceTel => 'Emergency contact phone';

  @override
  String get livreurChampZones => 'Neighbourhoods you deliver to';

  @override
  String get livreurErreurCni => 'Enter your ID card number.';

  @override
  String get livreurErreurZones => 'Choose at least one neighbourhood.';

  @override
  String get livreurMomoAide => 'The platform sends your earnings here.';

  @override
  String get livreurPaiementAide => 'The number you want to be paid on.';

  @override
  String get livreurPhotoCni => 'ID card photo';

  @override
  String get livreurPhotoProfil => 'Your photo';

  @override
  String get livreurPhotosAide =>
      'Your photo helps customers recognise you. The ID photo is only visible to the administrator.';

  @override
  String get livreurSectionIdentite => 'Identity and vehicle';

  @override
  String get livreurSectionPaiement => 'Payment';

  @override
  String get livreurSectionUrgence => 'In case of emergency';

  @override
  String get operateurMtn => 'MTN Mobile Money';

  @override
  String get operateurOrange => 'Orange Money';

  @override
  String get ou => 'or';

  @override
  String get photoAppareil => 'Take a photo';

  @override
  String get photoGalerie => 'Choose from gallery';

  @override
  String get photoRetirer => 'Remove photo';

  @override
  String get restoFormulaireFormats => 'Check the format of the WhatsApp, email or Mobile Money number.';

  @override
  String get restoSectionPhotos => 'Photos';

  @override
  String get restoPhotosAide =>
      'Add your logo and a few photos of the room or dishes. The first photo is used as the cover.';

  @override
  String get restoLogo => 'Logo';

  @override
  String get restoPhotoCouverture => 'Cover';

  @override
  String get restoAjouterPhoto => 'Add a photo';

  @override
  String get restoSectionContact => 'Contact';

  @override
  String get restoChampWhatsapp => 'WhatsApp (optional)';

  @override
  String get restoChampEmail => 'Restaurant email (optional)';

  @override
  String get restoSectionResponsable => 'Person in charge';

  @override
  String get restoPriveAide => 'Only visible to you and the administrator.';

  @override
  String get restoChampResponsable => 'Name of the person in charge';

  @override
  String get restoFonctionProprietaire => 'Owner';

  @override
  String get restoFonctionGerant => 'Manager';

  @override
  String get restoSectionPapiers => 'Business documents';

  @override
  String get restoPapiersAide => 'Optional, but speeds up approval. Only visible to you and the administrator.';

  @override
  String get restoChampCni => 'National ID card number (optional)';

  @override
  String get restoAideCni => 'Sensitive information: type NA if you prefer not to share it.';

  @override
  String get restoChampNiu => 'NIU, tax ID number (optional)';

  @override
  String get restoAideNiu => 'No NIU? Type NA or leave it empty.';

  @override
  String adminNiu(String valeur) {
    return 'NIU: $valeur';
  }

  @override
  String get adminCniFournie => 'ID card: provided';

  @override
  String get adminCniNa => 'ID card: NA';

  @override
  String get restoChampRccm => 'RCCM number (trade register)';

  @override
  String get restoAideRccm => 'No trade register number? Type NA and the administrator will review your file.';

  @override
  String adminRccm(String valeur) {
    return 'RCCM: $valeur';
  }

  @override
  String get adminRccmNa => 'RCCM: NA (no trade register, to review)';

  @override
  String get adminRccmVide => 'RCCM: not provided';

  @override
  String get restoSectionEncaissement => 'Mobile Money payouts';

  @override
  String get restoEncaissementAide => 'The account where you receive money from orders.';

  @override
  String get restoChampTitulaire => 'Account holder name';

  @override
  String get restoPhotoPlat => 'Dish photo';

  @override
  String connexionCodeEmailEnvoye(String email) {
    return 'Code sent to $email. It is valid for 10 minutes.';
  }

  @override
  String photoAjouter(String libelle) {
    return 'Add: $libelle';
  }

  @override
  String photoChanger(String libelle) {
    return 'Change: $libelle';
  }

  @override
  String restoPhotoNumero(int numero) {
    return 'Photo $numero';
  }

  @override
  String get travaillerTitre => 'Ask to work with a restaurant';

  @override
  String get travaillerAide =>
      'Pick a restaurant: the owner receives your request and can accept it. You will then see its deliveries.';

  @override
  String get travaillerAttenteValidation => 'You can send requests as soon as the team approves your profile.';

  @override
  String get travaillerMessageFacultatif => 'Message to the owner (optional)';

  @override
  String get travaillerActionEnvoyer => 'Send request';

  @override
  String get travaillerActionDemander => 'Request';

  @override
  String get travaillerDemandeEnvoyee => 'Request sent to the restaurant.';

  @override
  String get travaillerStatutDemandee => 'Request sent';

  @override
  String get travaillerStatutAcceptee => 'Partner';

  @override
  String get travaillerStatutRefusee => 'Declined';

  @override
  String get travaillerStatutTerminee => 'Ended';

  @override
  String travaillerDemandeTitre(String nom) {
    return 'Work with $nom';
  }

  @override
  String get cuisineAjouter => 'Add a type';

  @override
  String get cuisineAjouterTitre => 'Add a cuisine type';

  @override
  String get cuisineChampNom => 'Cuisine type';

  @override
  String get cuisineChampExemple => 'E.g. Senegalese';

  @override
  String get cuisineErreurNom => 'Enter a name of 2 to 40 letters, for example “Senegalese”.';

  @override
  String get erreurFichierTropLourd =>
      'This video is over 20 MB. Choose a shorter one, or send it to yourself on WhatsApp to make it lighter.';

  @override
  String get erreurVideoInvalide => 'This video format is not supported. Choose an MP4, MOV or WebM video.';

  @override
  String get erreurTropDeCuisines => 'You have already added 20 cuisine types. Choose from the list.';

  @override
  String get galerieFermer => 'Close';

  @override
  String get galeriePrecedent => 'Previous';

  @override
  String get galerieSuivant => 'Next';

  @override
  String get photoMettreEnCouverture => 'Use as cover';

  @override
  String get restoMaFiche => 'My page';

  @override
  String get restoMaFicheAide => 'Photos, video and cuisine types';

  @override
  String get videoSection => 'Video (optional)';

  @override
  String get videoAide => 'Show the room, the kitchen or a dish. Customers play it from your page.';

  @override
  String get videoAjouter => 'Add a video';

  @override
  String get videoChanger => 'Change video';

  @override
  String get videoRetirer => 'Remove video';

  @override
  String get videoRegarder => 'Watch the video';

  @override
  String get videoFilmer => 'Record a video';

  @override
  String get videoLimite => '20 MB at most, about 10 seconds in HD';

  @override
  String get videoLecture => 'Play';

  @override
  String get videoPause => 'Pause';

  @override
  String get videoIllisible => 'The video can\'t be played.';

  @override
  String videoEnvoi(int pourcent) {
    return 'Uploading video: $pourcent%';
  }

  @override
  String galerieOuvrir(int numero, int total) {
    return 'Open photo $numero of $total';
  }

  @override
  String get notificationsToutLire => 'Mark all as read';

  @override
  String get notificationsAujourdhui => 'Today';

  @override
  String get notificationsHier => 'Yesterday';

  @override
  String get notificationsPlusTot => 'Earlier';

  @override
  String get notificationsInstant => 'Just now';

  @override
  String get notificationsVide => 'No notifications';

  @override
  String get notificationsVideAide => 'Your orders, bookings and announcements will show up here.';

  @override
  String get notificationsNonLue => 'Unread';

  @override
  String get notificationsAlertesTitre => 'Get alerts in your browser';

  @override
  String get notificationsAlertesAide => 'Get an alert even while you are on another tab.';

  @override
  String get notificationsAlertesActiver => 'Turn on alerts';

  @override
  String get notificationsAlertesActivees => 'Alerts are on in this browser.';

  @override
  String get notificationsAlertesRefusees =>
      'Alerts are blocked for this site. You can allow them in your browser settings.';

  @override
  String notificationsNombre(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n unread notifications',
      one: '1 unread notification',
    );
    return '$_temp0';
  }

  @override
  String notificationsIlYA(int n) {
    return '$n min ago';
  }

  @override
  String notificationsNouvelles(int n) {
    return '$n new notifications';
  }

  @override
  String get carteTitre => 'Nearby restaurants';

  @override
  String get carteVoirCarte => 'View on map';

  @override
  String get carteMaPosition => 'My location';

  @override
  String get carteAucunRestaurant => 'No restaurant has set its location on the map yet.';

  @override
  String get carteAideDistances => 'Tap “My location” to see distances.';

  @override
  String get carteHorsZone => 'You are far from Dschang: the map stays centred on the town.';

  @override
  String get carteAttribution => '© OpenStreetMap';

  @override
  String distanceMetres(String metres) {
    return '$metres m';
  }

  @override
  String distanceKm(String km) {
    return '$km km';
  }

  @override
  String get localisationDesactivee => 'Location is turned off. Turn it on in your phone settings.';

  @override
  String get localisationRefusee => 'Without your permission, the app cannot locate you.';

  @override
  String get localisationBloquee => 'Location is blocked for the app. Allow it in the settings.';

  @override
  String get localisationIndisponible => 'Location not found. Try again outdoors or place the pin by hand.';

  @override
  String get actionOuvrirReglages => 'Settings';

  @override
  String get positionLivraison => 'Location on the map (optional)';

  @override
  String get positionLivraisonAide => 'Helps the courier find you.';

  @override
  String get positionResto => 'Location on the map';

  @override
  String get positionRestoAide => 'Required. Put the pin on your restaurant so customers and couriers can find you.';

  @override
  String get positionChoisie => 'Location saved';

  @override
  String get positionPlacer => 'Place';

  @override
  String get positionChoisirTitre => 'Place the pin';

  @override
  String get positionChoisirAide => 'Move the map to put the pin in the right spot.';

  @override
  String get positionConfirmer => 'Confirm this location';

  @override
  String get horairesTitre => 'Opening hours';

  @override
  String get horairesAide => 'Required. Turn on each day you are open, then choose the hours.';

  @override
  String horairesToutPareil(String jour) {
    return 'Every day like $jour';
  }

  @override
  String get horairesLendemain => 'The next day';

  @override
  String get horaires24h => 'Open 24 h';

  @override
  String get horairesAjouterPause => 'Add a break';

  @override
  String get horairesRetirerPause => 'Remove the break';

  @override
  String get horairesConflit => 'Two time slots on the same day overlap.';

  @override
  String get positionHorsVille => 'This point is too far from Dschang. Put the pin on your restaurant.';

  @override
  String restoBandeauIncomplet(String nom, String champs) {
    return '$nom\'s page is incomplete. To add: $champs.';
  }

  @override
  String get actionRetirer => 'Remove';

  @override
  String suiviLivreurSurCarte(String heure) {
    return 'Courier\'s location at $heure';
  }

  @override
  String get suiviCodeRemise => 'Your handover code';

  @override
  String get suiviCodeRemiseAide => 'Give it to the courier only once you have received your order.';

  @override
  String get suiviCodeRemiseAttente => 'Loading the code. Check your connection if it does not appear.';

  @override
  String get suiviLivreurAttente => 'The courier\'s location will show here once they share it.';

  @override
  String get repereVous => 'You';

  @override
  String get repereLivreur => 'Courier';

  @override
  String get repereClient => 'Customer';

  @override
  String get partageActif => 'The customer sees your location during this delivery, as long as the app stays open.';

  @override
  String get partageInactif => 'Your location is not shared with the customer.';

  @override
  String get partageActiver => 'Share';

  @override
  String get aideTitre => 'Help';

  @override
  String get aideCompte => 'Account and privacy';

  @override
  String get aideContact => 'Contact us';

  @override
  String get aideCommanderQ => 'How do I order?';

  @override
  String get aideCommanderR =>
      'Open a restaurant, add dishes to your cart, then choose delivery, pickup or eating in, depending on what the restaurant offers.';

  @override
  String get aidePayerQ => 'How do I pay?';

  @override
  String get aidePayerR =>
      'With MTN Mobile Money or Orange Money: confirm the payment on your phone with your PIN. Never share your PIN with anyone. You can also pay in cash, once for every 2 purchases paid online and received.';

  @override
  String get aideSuivreQ => 'Where is my order?';

  @override
  String get aideSuivreR =>
      'Open the Orders tab, then your order. Tracking shows each step and, when the courier shares it, their location on the map.';

  @override
  String get aideCodeQ => 'What is the handover code for?';

  @override
  String get aideCodeR =>
      'This 4-digit code appears in the tracking of a delivery. Give it to the courier only once you have your order: it confirms that you received it.';

  @override
  String get aideReserverQ => 'How do I book or cancel a table?';

  @override
  String get aideReserverR =>
      'Open a restaurant that takes bookings, then choose the date, time, number of people and table type. You pay for the booking by Mobile Money, then the restaurant confirms. To cancel, open the Bookings tab: the amount paid is not refunded, unless the restaurant declines or cancels.';

  @override
  String get aideProchesQ => 'How do I find a restaurant nearby?';

  @override
  String get aideProchesR =>
      'Tap the map icon on the home page, then “My location”. Restaurants are sorted from nearest to farthest.';

  @override
  String get aideRestoValidationQ => 'When will my restaurant be visible?';

  @override
  String get aideRestoValidationR =>
      'As soon as an administrator approves it. In the meantime you can already prepare your menu and photos.';

  @override
  String get aideRestoCarteQ => 'How do I edit my menu?';

  @override
  String get aideRestoCarteR => 'In the Menu tab, add, edit or delete a dish, with its price and photo.';

  @override
  String get aideRestoPositionQ => 'How do I appear on the city map?';

  @override
  String get aideRestoPositionR =>
      'Open your restaurant page from your profile and place its marker at its exact location.';

  @override
  String get aideRestoLivreurQ => 'How do I work with a courier?';

  @override
  String get aideRestoLivreurR =>
      'Courier requests arrive in the Couriers tab. Accept them, then assign your delivery orders to them.';

  @override
  String get aideLivreurValidationQ => 'When can I start?';

  @override
  String get aideLivreurValidationR =>
      'As soon as an administrator approves your file. Then go online to receive deliveries.';

  @override
  String get aideLivreurRestaurantQ => 'How do I work with a restaurant?';

  @override
  String get aideLivreurRestaurantR =>
      'From your profile, send a request to the restaurant of your choice. It accepts or declines.';

  @override
  String get aideLivreurPositionQ => 'Can the customer see my location?';

  @override
  String get aideLivreurPositionR =>
      'Only if you tap “Share” during a delivery, and while the app stays open. The location is erased when the delivery ends.';

  @override
  String get aideLivreurCodeQ => 'How do I confirm a delivery?';

  @override
  String get aideLivreurCodeR =>
      'Hand over the order, ask the customer for their 4-digit code, then enter it in the delivery. The customer finds it in their order tracking.';

  @override
  String get aideAdminValiderQ => 'How do I approve a restaurant or a courier?';

  @override
  String get aideAdminValiderR =>
      'Open Restaurants, or Accounts then Couriers, check the file, then approve it or decline it with a reason.';

  @override
  String get aideAdminRolesQ => 'How do I change an account\'s roles?';

  @override
  String get aideAdminRolesR => 'In Accounts, find the person, then tap Roles.';

  @override
  String get aideConnexionQ => 'I did not receive my sign-in code';

  @override
  String get aideConnexionR =>
      'Check the address you entered and your spam folder, then request a new code. A code sent by email is valid for 10 minutes.';

  @override
  String get aideLangueQ => 'How do I change the language?';

  @override
  String get aideLangueR => 'In your profile, tap FR or EN.';

  @override
  String get aidePositionQ => 'What do you do with my location?';

  @override
  String get aidePositionR =>
      'It is used to work out distances on your device. It is sent only if you add it to a delivery address, share it during a delivery or report a handover problem.';

  @override
  String get aProposTitre => 'About the app';

  @override
  String get aProposTexte =>
      'Dschang Saveurs brings the restaurants of Dschang together in one app: order, get it delivered, pick it up or book a table.';

  @override
  String get aProposRoles => 'Restaurant owners manage their menu and orders in it, and couriers their deliveries.';

  @override
  String get aProposCarte => 'Map: © OpenStreetMap contributors';

  @override
  String get aProposLicences => 'Software licences';

  @override
  String get creditsPhotosTitre => 'Sample photos: credits';

  @override
  String get creditsPhotosTexte =>
      'These photos from Wikimedia Commons serve as samples for restaurants and dishes. They show similar dishes and have been cropped and resized. Tap a photo to see its author.';

  @override
  String get connexionCodeRempli => 'The code has been filled in for you. Tap the button to continue.';

  @override
  String get accesRapide => 'Quick access';

  @override
  String get accesRapideAide => 'Choose a space to explore.';

  @override
  String aProposVersion(String version) {
    return 'Version $version';
  }

  @override
  String get reglesConditions => 'Terms of use';

  @override
  String get reglesConfidentialite => 'Privacy policy';

  @override
  String reglesVersion(String date) {
    return 'Version of $date';
  }

  @override
  String get accordConditions => 'I accept the terms of use and I have read the privacy policy.';

  @override
  String get accordAge => 'I am 18 or older, or I have my parent\'s or guardian\'s permission.';

  @override
  String get accordManquant => 'Tick both boxes to create your account.';

  @override
  String get accordTitreCreation => 'Before creating your account';

  @override
  String get accordTitre => 'Our terms of use';

  @override
  String get accordTexte => 'To continue, read and accept the current terms of use and privacy policy.';

  @override
  String get accordAction => 'Accept and continue';

  @override
  String get erreurConditions => 'Accept the current terms of use to continue.';

  @override
  String get suppressionTitre => 'Delete my account';

  @override
  String get suppressionTexte =>
      'Deletion is permanent. You can create a new account later, but nothing will be recovered.';

  @override
  String get suppressionEfface => 'What is erased';

  @override
  String get suppressionEffaceTexte =>
      'Your name, e-mail, phone number, addresses, photos and documents, notifications, comments and the text of your reviews. Your upcoming bookings are cancelled. If you have a restaurant, it is removed from the app with its photos and documents.';

  @override
  String get suppressionGarde => 'What is kept, without your name';

  @override
  String get suppressionGardeTexte =>
      'The amount, date and neighbourhood of orders and deliveries, the date and number of people of bookings, the ratings given, and the masked payment number. These records are used for the restaurants\' accounts.';

  @override
  String get suppressionConnexion => 'Sign in, then come back to this page from your profile to delete your account.';

  @override
  String get suppressionAdmin =>
      'An administrator account cannot be deleted here. Another administrator must first remove that role.';

  @override
  String get suppressionConfirmer => 'Permanently delete your account?';

  @override
  String get suppressionAction => 'Delete permanently';

  @override
  String get suppressionFaite => 'Your account has been deleted.';

  @override
  String get erreurSuppressionEnCours => 'An order or delivery is still in progress. Try again once it is finished.';

  @override
  String get reservationAutreDate => 'Other date';

  @override
  String get reservationVosInfos => 'Your details';

  @override
  String get reservationVosInfosAide => 'The restaurant uses them to welcome you and to call you if needed.';

  @override
  String get reservationNom => 'Booking name';

  @override
  String get reservationCompleterInfos => 'Enter a name and a valid phone number.';

  @override
  String get reservationRapideAnniversaire => 'Birthday';

  @override
  String get reservationRapideBebe => 'High chair';

  @override
  String get reservationRapideTerrasse => 'Outdoor seating';

  @override
  String get reservationRapideAcces => 'Wheelchair access';

  @override
  String reservationTable(String table) {
    return 'Table: $table';
  }

  @override
  String reservationMessageResto(String message) {
    return 'Message from the restaurant: $message';
  }

  @override
  String reservationAuNom(String nom) {
    return 'Booked for $nom';
  }

  @override
  String get reservationVoirResto => 'View restaurant';

  @override
  String restoReservationsBilan(int n, int personnes) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n bookings',
      one: '1 booking',
      zero: 'No active booking',
    );
    String _temp1 = intl.Intl.pluralLogic(personnes, locale: localeName, other: '$personnes people', one: '1 person');
    return '$_temp0 · $_temp1';
  }

  @override
  String restoReservationsAConfirmer(int n) {
    return '$n to confirm';
  }

  @override
  String get restoPlacesPrises => 'Seats taken by time';

  @override
  String restoAppelerClient(String telephone) {
    return 'Call $telephone';
  }

  @override
  String get restoConfirmerReservation => 'Confirm the booking';

  @override
  String get restoRefuserReservation => 'Decline the booking';

  @override
  String get restoTableFacultatif => 'Table (optional)';

  @override
  String get restoTableExemple => 'e.g. Table 4, terrace';

  @override
  String get restoMessageFacultatif => 'Message to the customer (optional)';

  @override
  String get restoRefusComplet => 'We are fully booked at that time.';

  @override
  String get restoRefusFerme => 'The restaurant is closed that day.';

  @override
  String get restoRefusAutreHeure => 'Please choose another time.';

  @override
  String get restoPlacesErreur => 'Enter at least 1 seat.';

  @override
  String get adminCreerCompte => 'Create an account';

  @override
  String get adminModifierCompte => 'Edit account';

  @override
  String get adminSupprimerCompte => 'Delete account';

  @override
  String adminCompteCree(String nom) {
    return 'Account created for $nom.';
  }

  @override
  String get adminCompteModifie => 'Account updated.';

  @override
  String get adminCompteSupprime => 'Account deleted.';

  @override
  String get adminCompteNomRequis => 'Enter the person\'s name.';

  @override
  String get adminCompteContactRequis => 'Enter a phone number or an e-mail: it is used to sign in.';

  @override
  String get adminCompteAdminEmail => 'An administrator needs an e-mail to sign in.';

  @override
  String get adminCompteAide =>
      'The person signs in with a code sent to this phone or e-mail, then accepts the terms themselves.';

  @override
  String get adminCompteAideAdmin => 'An administrator signs in with their e-mail and this password.';

  @override
  String get adminCompteModifierAide =>
      'Changing the phone number or e-mail signs the person out: they sign in again with the new contact.';

  @override
  String adminSupprimerTitre(String nom) {
    return 'Delete the account of $nom?';
  }

  @override
  String get adminSupprimerTexte =>
      'This is permanent. The name, contact details, addresses, photos, documents, comments and review texts are erased, and upcoming bookings are cancelled. Amounts and dates remain, without a name, for accounting. To block an account without erasing anything, suspend it.';

  @override
  String get adminSupprimerResto => 'Their restaurant also disappears from the app, with its photos and documents.';

  @override
  String get adminSupprimerAdmin => 'First remove the administrator role from this account, then delete it.';

  @override
  String adminRembourseLigne(String montant, String commission) {
    return 'Refunded to customers: $montant. Commissions kept on these orders: $commission.';
  }

  @override
  String get ventesNet => 'Net for the restaurant';

  @override
  String get ventesCommissions => 'Platform commissions';

  @override
  String get ventesDontRemboursees => 'of which refunded orders';

  @override
  String get ventesRembourse => 'Refunded to customers';

  @override
  String get ventesNetAide =>
      'Completed sales minus commissions: 7.5% of the price of dishes paid online, nothing on cash. If you decline or cancel a paid order, the customer is refunded in full and you still owe the commission. If they cancel, you pay nothing.';

  @override
  String restoRefusPayee(String montant) {
    return 'This order is already paid. The customer will be refunded $montant and the platform commission will remain payable by you.';
  }

  @override
  String suiviRemboursementEnCours(String montant) {
    return 'Refund of $montant in progress to your Mobile Money.';
  }

  @override
  String get suiviAnnuler => 'Cancel the order';

  @override
  String get suiviAnnulerTitre => 'Cancel this order?';

  @override
  String get suiviAnnulerTexte =>
      'It is free until the restaurant accepts it. If you paid by Mobile Money, you are refunded in full.';

  @override
  String get suiviGarder => 'Keep the order';

  @override
  String get suiviAnnuleeMotif => 'Cancelled by the customer';

  @override
  String get erreurReservationNonPayable => 'This booking can no longer be paid. Please make a new request.';

  @override
  String get erreurTypeTable => 'This table type is no longer offered. Choose another one.';

  @override
  String get reservationTypeTable => 'Table type';

  @override
  String get reservationTypeTableAide => 'The price is the same whatever the number of guests.';

  @override
  String reservationTypePlaces(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n seats left',
      one: '1 seat left',
      zero: 'Full',
    );
    return '$_temp0';
  }

  @override
  String reservationTypeCapacite(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n seats', one: '1 seat');
    return '$_temp0';
  }

  @override
  String reservationHeureFin(String heure) {
    return 'to $heure';
  }

  @override
  String get reservationChoisirType => 'Choose a table type';

  @override
  String actionReserverPayer(String montant) {
    return 'Book and pay $montant';
  }

  @override
  String get reservationNonRemboursee =>
      'If you cancel, the booking is not refunded. If the restaurant declines or cancels, you are refunded in full.';

  @override
  String get reservationPayerTitre => 'Pay for the booking';

  @override
  String reservationPayerAvant(String heure) {
    return 'Pay before $heure, otherwise the request is cancelled.';
  }

  @override
  String get reservationValiderTelephone => 'Approve the payment on your phone';

  @override
  String get reservationValiderTelephoneAide => 'Enter your Mobile Money PIN when the operator asks for it.';

  @override
  String reservationResteAPayer(String heure) {
    return 'Your table is held until $heure. Pay before then to send the request to the restaurant.';
  }

  @override
  String get reservationStatutAPayer => 'To pay';

  @override
  String reservationPayee(String montant) {
    return 'Paid: $montant';
  }

  @override
  String reservationRemboursee(String montant) {
    return 'Refunded: $montant';
  }

  @override
  String reservationRemboursementEnCours(String montant) {
    return 'Refund in progress: $montant';
  }

  @override
  String reservationAnnulerSansRemboursement(String montant) {
    return 'You paid $montant. This amount will not be refunded if you cancel.';
  }

  @override
  String get typesTableTitre => 'Your table types';

  @override
  String typesTableAide(int commission) {
    return 'The customer picks a type and pays its price once, whatever the number of guests. The platform takes $commission FCFA per booking, the rest is yours.';
  }

  @override
  String get typeTableNom => 'Name';

  @override
  String get typeTableNomExemple => 'VIP, Terrace…';

  @override
  String get typeTablePrix => 'Price';

  @override
  String get typeTablePlaces => 'Seats';

  @override
  String get typeTableAjouter => 'Add a table type';

  @override
  String get typeTableRetirer => 'Remove this table type';

  @override
  String typeTableRecevez(String montant, String commission) {
    return 'You receive $montant, the platform $commission.';
  }

  @override
  String typeTablePrixMin(int min) {
    return 'A booking costs at least $min FCFA.';
  }

  @override
  String typeTablePrixMinCourt(int min) {
    return 'At least $min';
  }

  @override
  String get typeTableNomRequis => 'Give each table type a name.';

  @override
  String get typeTableDoublon => 'Two table types have the same name.';

  @override
  String get tranchesTitre => 'Your time slots';

  @override
  String get tranchesAide => 'Customers can only book these slots.';

  @override
  String get tranchesVide => 'Without slots, customers book during your opening hours.';

  @override
  String get trancheAjouter => 'Add a time slot';

  @override
  String get trancheRetirer => 'Remove this time slot';

  @override
  String get trancheDebut => 'From';

  @override
  String get trancheFin => 'To';

  @override
  String get trancheJourRequis => 'Choose at least one day for each time slot.';

  @override
  String get trancheHeures => 'A time slot must not end at the time it starts.';

  @override
  String trancheDoublon(String heure) {
    return 'Two slots on the same day start at $heure.';
  }

  @override
  String restoReservationPart(String montant, String net) {
    return '$montant, of which $net for you';
  }

  @override
  String restoRefusRembourse(String montant, String commission) {
    return 'The customer will be refunded in full ($montant). The platform\'s $commission remain payable by you.';
  }

  @override
  String get restoAnnulerReservation => 'Cancel this booking';

  @override
  String get ventesReservations => 'Paid bookings';

  @override
  String get ventesReservationsPart => 'Platform share on bookings';

  @override
  String get ventesReservationsRembourse => 'Bookings refunded to customers';

  @override
  String get ventesReservationsNet => 'Net from bookings';

  @override
  String get ventesReservationsAide =>
      '200 FCFA go to the platform on each paid booking, even if you decline or cancel it afterwards.';

  @override
  String get adminPartReservations => 'Share on bookings';

  @override
  String get bienvenuePlatsTitre => 'Feeling hungry?';

  @override
  String get bienvenuePlatsTexte => 'Achu with yellow soup, ndolé, grills: order from restaurants in Dschang.';

  @override
  String get bienvenueLivraisonTitre => 'Follow your rider';

  @override
  String get bienvenueLivraisonTexte => 'See their position on the map, from the restaurant to your door.';

  @override
  String get bienvenueTableTitre => 'Book your table';

  @override
  String get bienvenueTableTexte =>
      'Pick the date, the time and the number of seats. The restaurant replies in the app.';

  @override
  String get bienvenuePaiementTitre => 'Pay the way you like';

  @override
  String get bienvenuePaiementTexte => 'With MTN MoMo or Orange Money. Cash too, once every 2 online purchases.';

  @override
  String bienvenueEtape(int numero, int total) {
    return 'Screen $numero of $total';
  }

  @override
  String get actionSuivant => 'Next';

  @override
  String get actionPasser => 'Skip';

  @override
  String get actionJaiUnCompte => 'I already have an account';

  @override
  String get erreurEspecesRefusees =>
      'Cash is no longer available on this account after 2 deliveries that could not be handed over. Choose Mobile Money.';

  @override
  String get erreurClientBloque =>
      'This account can no longer order after 3 deliveries that could not be handed over. If this is a mistake, dispute it from the tracking page of one of those orders.';

  @override
  String get erreurTropLoinDuClient =>
      'You are too far from the customer\'s address. Move to within 200 m, then try again.';

  @override
  String get erreurProblemeDejaSignale => 'You have already reported this problem. Wait for the time to run out.';

  @override
  String get erreurReclamationExistante => 'You have already sent a complaint for this order.';

  @override
  String get erreurReclamationImpossible => 'You cannot complain about this order. The limit is 7 days after delivery.';

  @override
  String get problemeSignaler => 'The customer is not giving the code';

  @override
  String get problemeTitre => 'What is the problem?';

  @override
  String get problemeAbsent => 'The customer is not there';

  @override
  String get problemeAbsentAide => 'The customer is notified and has 10 minutes to show up.';

  @override
  String get problemeCodeRefuse => 'They refuse to give the code';

  @override
  String get problemeCodeRefuseAide => 'Keep the meal. The customer is notified and has 10 minutes to give their code.';

  @override
  String get problemeRepasPris => 'They took the meal without giving the code';

  @override
  String get problemeRepasPrisAide => 'The delivery ends immediately.';

  @override
  String get problemePhoto => 'Photo of the place';

  @override
  String get problemePreuves =>
      'Take a photo of the place. Your location is checked when you send. Only you and the administrator see the photo.';

  @override
  String problemeEspecesRecues(String montant) {
    return 'The customer paid me $montant in cash';
  }

  @override
  String get problemeEnvoyer => 'Send the report';

  @override
  String problemeAttente(String temps) {
    return 'Wait another $temps';
  }

  @override
  String get problemeAttenteAide =>
      'The customer has been notified. If they give their code, enter it below. Otherwise the delivery closes by itself and your pay is counted.';

  @override
  String get problemeCloture => 'Closing the delivery…';

  @override
  String get problemeCodeBloque =>
      'Code locked after 5 attempts. Ask the restaurant to unlock it, or report a problem.';

  @override
  String get nonRemiseTitre => 'Not handed over';

  @override
  String nonRemiseGain(String montant) {
    return 'Your pay of $montant is counted.';
  }

  @override
  String get nonRemiseRapporter => 'Bring the meal back to the restaurant.';

  @override
  String get nonRemiseContestee => 'The administrator sided with the customer for this delivery.';

  @override
  String get nonRemiseCourt => 'Not handed over';

  @override
  String get suiviNonRemise => 'Order not handed over';

  @override
  String get suiviNonRemiseAbsent => 'The courier came but did not find you.';

  @override
  String get suiviNonRemiseCode => 'The courier came but did not receive your handover code.';

  @override
  String get suiviNonRemisePris => 'The courier says you kept the meal without giving your code.';

  @override
  String get suiviNonRemiseRegle =>
      'After 2 deliveries that could not be handed over, you can no longer pay cash. After 3, you can no longer order.';

  @override
  String get suiviNonRemiseAnnulee => 'The administrator sided with you: this delivery does not count against you.';

  @override
  String get suiviAttenteTitre => 'Your courier is waiting for you';

  @override
  String suiviAttenteAbsent(String heure) {
    return 'They cannot find you. Meet them and give your code before $heure, or the order will be recorded as not handed over.';
  }

  @override
  String suiviAttenteCode(String heure) {
    return 'Give them your code when you receive the meal, before $heure. Otherwise the order will be recorded as not handed over.';
  }

  @override
  String get reclamationOuvrir => 'Report a problem';

  @override
  String get reclamationContester => 'Dispute this';

  @override
  String get reclamationTitre => 'What happened?';

  @override
  String get reclamationAide =>
      'An administrator will read your message and reply here. Only one complaint is possible per order.';

  @override
  String get reclamationNonRecue => 'I received nothing';

  @override
  String get reclamationIncomplete => 'Some dishes are missing';

  @override
  String get reclamationMauvaisEtat => 'Damaged or bad meal';

  @override
  String get reclamationInjuste => 'The report is false';

  @override
  String get reclamationAutre => 'Other';

  @override
  String get reclamationDescription => 'Explain in a few words';

  @override
  String get reclamationDescriptionRequise => 'Explain the problem to send it.';

  @override
  String get reclamationPhoto => 'Photo (optional)';

  @override
  String get reclamationEnvoyer => 'Send the complaint';

  @override
  String get reclamationOuverte => 'Complaint sent';

  @override
  String get reclamationOuverteAide => 'An administrator will review it. The reply will appear here.';

  @override
  String get reclamationAcceptee => 'Complaint accepted';

  @override
  String get reclamationRefusee => 'Complaint declined';

  @override
  String get reclamationRemboursee => 'Your Mobile Money payment is refunded.';

  @override
  String get codeBloqueTitre => 'Handover code locked';

  @override
  String get codeBloqueAide => 'The courier entered 5 wrong codes. Call them before unlocking.';

  @override
  String get codeDebloquer => 'Unlock the code';

  @override
  String get codeDebloque => 'Code unlocked: the courier has 5 attempts again.';

  @override
  String restoCourseAttente(String heure) {
    return 'waiting for the customer until $heure';
  }

  @override
  String get paieTitre => 'Courier earnings';

  @override
  String get paieAVerser => 'Your couriers\' earnings';

  @override
  String get paieAide => 'The platform pays them, you have nothing to pay.';

  @override
  String get paieSemaineEnCours => 'Current week';

  @override
  String get paieSemainePrecedente => 'Previous week';

  @override
  String get paieSemaineSuivante => 'Next week';

  @override
  String get paieVide => 'No deliveries this week';

  @override
  String get paieVideAide => 'Deliveries completed by your couriers will appear here.';

  @override
  String paieDontNonRemises(String nombre) {
    return 'including $nombre not handed over';
  }

  @override
  String livreurASurveiller(String nombre) {
    return 'To watch: $nombre deliveries not handed over in 30 days';
  }

  @override
  String get adminReclamations => 'Complaints';

  @override
  String adminReclamationsATraiter(int nombre) {
    String _temp0 = intl.Intl.pluralLogic(
      nombre,
      locale: localeName,
      other: '$nombre complaints to settle',
      one: '1 complaint to settle',
    );
    return '$_temp0';
  }

  @override
  String get adminReclamationsOuvertes => 'To settle';

  @override
  String get adminReclamationsVide => 'No complaints';

  @override
  String get adminReclamationsVideAide => 'Problems reported by customers will appear here.';

  @override
  String get adminReclamationLivreur => 'The courier\'s account';

  @override
  String get adminReclamationRemise => 'Customer\'s code entered: handover confirmed';

  @override
  String adminReclamationDistance(String metres) {
    return '$metres m from the address';
  }

  @override
  String get adminReclamationSansDistance => 'address not placed on the map';

  @override
  String adminReclamationClient(String nombre) {
    return 'Customer: $nombre delivery(ies) not handed over';
  }

  @override
  String adminReclamationAntecedents(String nom, String nombre) {
    return '$nom: $nombre not handed over in 30 days';
  }

  @override
  String get adminReclamationAccepter => 'Side with customer';

  @override
  String get adminReclamationRefuser => 'Decline';

  @override
  String get adminReclamationReponse => 'Reply to the customer (optional)';

  @override
  String adminReclamationRembourser(String montant) {
    return 'Refund $montant by Mobile Money';
  }

  @override
  String get adminReclamationEspeces => 'Cash order: the app cannot refund it.';

  @override
  String get adminReclamationRetirerGain => 'Withdraw the courier\'s pay, if not sent yet';

  @override
  String get adminReclamationEnCours => 'The delivery is still in progress. You can settle this once it ends.';

  @override
  String get photoIndisponible => 'Photo unavailable';

  @override
  String get photoLivreur => 'Courier\'s photo';

  @override
  String get photoClient => 'Customer\'s photo';

  @override
  String get aideNonRemiseQ => 'What happens if I don\'t give the code?';

  @override
  String get aideNonRemiseR =>
      'The courier can report the problem with a photo and their location. You then have 10 minutes to give the code. Otherwise the order is recorded as not handed over. After 2 cases you can no longer pay cash; after 3 you can no longer order. If it is a mistake, dispute it from the tracking page.';

  @override
  String get aideLivreurProblemeQ => 'What if the customer is absent or refuses the code?';

  @override
  String get aideLivreurProblemeR =>
      'In the delivery, tap “The customer is not giving the code” near their address and take a photo. After 10 minutes without the code, the delivery closes by itself and your pay is counted. Bring the meal back to the restaurant.';

  @override
  String get aideRestoPaieQ => 'Who pays my couriers?';

  @override
  String get aideRestoPaieR =>
      'The platform. You choose the delivery amount in your restaurant details, and the courier receives it in full. If the customer pays in cash, the courier keeps that amount and hands you the rest. In Couriers, “Courier earnings” shows the amounts week by week.';

  @override
  String get aideAdminReclamationQ => 'How do I settle a complaint?';

  @override
  String get aideAdminReclamationR =>
      'From the dashboard, open Complaints. Compare both accounts, then side with the customer or decline. Nothing is blocked while waiting for your decision.';

  @override
  String get offreGain => 'You earn';

  @override
  String get offreGainMomo => 'Sent to your Mobile Money account as soon as the delivery is confirmed.';

  @override
  String offreGainEspeces(String total, String gain, String reste) {
    return 'The customer pays $total in cash. You keep $gain and hand $reste to the restaurant.';
  }

  @override
  String get offreContenu => 'The order';

  @override
  String get offreItineraire => 'See the route';

  @override
  String offreDistance(String distance) {
    return '$distance as the crow flies';
  }

  @override
  String get offreSansPosition => 'The customer has not placed their address on the map.';

  @override
  String get offreItineraireErreur => 'Could not open the route.';

  @override
  String gainEspeces(String montant) {
    return '$montant kept from the cash';
  }

  @override
  String gainVerse(String montant) {
    return '$montant sent to your Mobile Money account';
  }

  @override
  String gainEnCours(String montant) {
    return 'Sending $montant to your Mobile Money account';
  }

  @override
  String gainBloque(String montant) {
    return '$montant on hold: check your Mobile Money number in your profile';
  }

  @override
  String gainRetenu(String montant) {
    return '$montant sent 7 days after the delivery, unless the customer complains';
  }

  @override
  String get gainAnnule => 'Pay withdrawn by the administrator';

  @override
  String get gainsVerse => 'Received by Mobile Money';

  @override
  String get gainsEnAttente => 'Still to receive';

  @override
  String get gainsARemettre => 'Cash to hand to restaurants';

  @override
  String get momoManquant => 'Add your Mobile Money number to receive your earnings.';

  @override
  String get momoAjouter => 'Add my number';

  @override
  String get momoTitre => 'Account for your earnings';

  @override
  String get momoEnregistre => 'Number saved.';

  @override
  String paieARemettre(String montant) {
    return 'Cash to hand to you: $montant';
  }

  @override
  String get restoFraisAide =>
      'This amount goes in full to the courier. The more attractive it is, the faster you find one.';

  @override
  String restoCourseGain(String montant) {
    return 'The courier earns $montant, paid by the platform.';
  }

  @override
  String get aideLivreurGainQ => 'How am I paid?';

  @override
  String get aideLivreurGainR =>
      'You see the amount before accepting. If the customer paid by Mobile Money, the platform sends it to your account as soon as you enter their code. If they pay in cash, you keep your pay and hand the rest to the restaurant.';

  @override
  String especesManquants(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more purchases paid online and received before you can pay in cash.',
      one: '1 more purchase paid online and received before you can pay in cash.',
    );
    return '$_temp0';
  }

  @override
  String especesRegle(int n) {
    return 'Available once every $n online purchases.';
  }

  @override
  String get especesUnRestaurant => 'To pay in cash, order from one restaurant at a time.';

  @override
  String bonTitre(String montant) {
    return '$montant voucher';
  }

  @override
  String bonAide(String restaurant, String date) {
    return 'Offered after the $restaurant delay. It will be taken off your next order paid with Mobile Money, until $date.';
  }

  @override
  String get panierBon => 'Late-delivery voucher';

  @override
  String panierBonMomo(String montant) {
    return 'Pay with Mobile Money to use your $montant voucher.';
  }

  @override
  String get ponctualiteTitre => 'My punctuality';

  @override
  String ponctualiteAvancement(int fait, int objectif) {
    return '$fait of $objectif deliveries on time';
  }

  @override
  String ponctualitePrime(String montant) {
    return '$montant bonus at the end, sent to your Mobile Money.';
  }

  @override
  String get ponctualiteRegle =>
      'Waiting at the restaurant never counts against you. A delay takes nothing from your earnings. A very late delivery on your side gives a warning.';

  @override
  String get avertissementsTitre => 'Warnings';

  @override
  String get avertissementsVide => 'No warnings. Keep it up!';

  @override
  String avertissementsEnCours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n active warnings.',
      one: '1 active warning.',
    );
    return '$_temp0';
  }

  @override
  String avertissementLimite(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'You are limited to $n deliveries a day.',
      one: 'You are limited to 1 delivery a day.',
    );
    return '$_temp0';
  }

  @override
  String avertissementSeuil(int n) {
    return 'At $n, your profile is suspended.';
  }

  @override
  String avertissementRetard(int minutes) {
    return '$minutes min late';
  }

  @override
  String get avertissementActif => 'Active';

  @override
  String get avertissementConteste => 'Reason sent';

  @override
  String get avertissementAnnule => 'Cancelled';

  @override
  String get avertissementSolde => 'Closed';

  @override
  String get avertissementExpliquer => 'Give a reason';

  @override
  String get excuseTitre => 'What happened?';

  @override
  String get excuseAide => 'The warning stops counting until the administrator replies. You can answer only once.';

  @override
  String get excusePluie => 'Rain';

  @override
  String get excusePanne => 'Breakdown';

  @override
  String get excuseAccident => 'Accident';

  @override
  String get excuseClient => 'Customer hard to reach';

  @override
  String get excuseAutre => 'Other reason';

  @override
  String get excuseDescription => 'Details';

  @override
  String get excuseDescriptionRequise => 'Explain the reason in a few words.';

  @override
  String get excuseEnvoyer => 'Send the reason';

  @override
  String get excuseEnvoyee => 'Reason sent to the administrator.';

  @override
  String get primesTitre => 'My bonuses';

  @override
  String get primeEnCours => 'Being sent';

  @override
  String get primeBloquee => 'Check your Mobile Money number';

  @override
  String get primeVersee => 'Paid';

  @override
  String livreurAvertissements(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n recent long delays',
      one: '1 recent long delay',
    );
    return '$_temp0';
  }

  @override
  String livreurCoursesLimitees(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n deliveries a day at most',
      one: '1 delivery a day at most',
    );
    return '$_temp0';
  }

  @override
  String get adminAvertissements => 'Courier delays';

  @override
  String get adminAvertissementsAExaminer => 'To review';

  @override
  String get adminAvertissementsTous => 'All';

  @override
  String get adminAvertissementsVide => 'Nothing to review';

  @override
  String get adminAvertissementsVideAide => 'Reasons given by couriers after a long delay will appear here.';

  @override
  String adminAvertissementsATraiter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n delays to review',
      one: '1 delay to review',
    );
    return '$_temp0';
  }

  @override
  String get adminAvertissementMaintenir => 'Decline';

  @override
  String get adminAvertissementAnnuler => 'Accept';

  @override
  String get ventesBons => 'Late-delivery vouchers you pay';

  @override
  String get ventesBonsAide =>
      'A customer gets a voucher after a long delay caused mostly by the preparation. It is deducted here when they use it.';

  @override
  String get adminBonsPlateforme => 'Late-delivery vouchers paid by the platform';

  @override
  String get adminBonsRestaurants => 'Late-delivery vouchers paid by restaurants';

  @override
  String get erreurBonInvalide => 'This voucher can no longer be used. Please confirm the order again.';

  @override
  String get erreurAvertissementFerme => 'This warning has already been handled.';

  @override
  String get erreurLivreurLimite =>
      'This courier has reached today\'s delivery limit because of repeated delays. Please choose another one.';

  @override
  String get erreurPropreRestaurant => 'You can\'t rate or comment on your own restaurant.';

  @override
  String get erreurCourseNonTerminee => 'You can rate the courier once the delivery is finished.';

  @override
  String get avisTitre => 'Reviews and comments';

  @override
  String get avisNotes => 'Ratings';

  @override
  String get avisCommentaires => 'Comments';

  @override
  String get avisNoter => 'Rate this restaurant';

  @override
  String get avisModifierNote => 'Change my rating';

  @override
  String avisNoterTitre(String nom) {
    return 'Your rating for $nom';
  }

  @override
  String get avisNoterAide => 'Your first name and rating are visible to everyone.';

  @override
  String get avisCommentaireFacultatif => 'Your review (optional)';

  @override
  String get avisEnvoyer => 'Post';

  @override
  String get avisMerci => 'Thank you, your rating is posted.';

  @override
  String get avisVide => 'No ratings yet';

  @override
  String get avisVideAide => 'Customers can rate after an order.';

  @override
  String get avisVotreNote => 'Your rating';

  @override
  String get avisRetire => 'Your review was removed by an administrator.';

  @override
  String get avisReponseDe => 'Restaurant\'s reply';

  @override
  String get avisEtoile1 => 'Very bad';

  @override
  String get avisEtoile2 => 'Bad';

  @override
  String get avisEtoile3 => 'Okay';

  @override
  String get avisEtoile4 => 'Good';

  @override
  String get avisEtoile5 => 'Excellent';

  @override
  String avisEtoiles(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n stars out of 5', one: '1 star out of 5');
    return '$_temp0';
  }

  @override
  String get avisSuiviTitre => 'How was your order?';

  @override
  String avisSuiviAide(String nom) {
    return 'Rate $nom.';
  }

  @override
  String get avisSuiviCommenter => 'Leave a comment on';

  @override
  String get avisLaLivraison => 'Delivery';

  @override
  String get commentaireTous => 'All';

  @override
  String get commentairePlats => 'Dishes';

  @override
  String get commentaireLivraison => 'Delivery';

  @override
  String get commentaireEcrire => 'Write a comment…';

  @override
  String commentaireSur(String sujet) {
    return 'Comment on: $sujet';
  }

  @override
  String get commentaireTexte => 'Your comment';

  @override
  String get commentaireAide => 'Be polite and talk about your own experience. Don\'t post phone numbers.';

  @override
  String get commentairePublie => 'Comment posted.';

  @override
  String get commentaireCommanderPlat => 'You can comment on this dish after ordering it.';

  @override
  String get commentaireRecevoirLivraison => 'You can comment on delivery after receiving one from this restaurant.';

  @override
  String get commentaireOuvrirPlat => 'To comment on a dish, open it from the restaurant\'s menu.';

  @override
  String get commentaireVide => 'No comments yet.';

  @override
  String get commentaireRestaurant => 'Restaurant';

  @override
  String get commentaireModifie => 'edited';

  @override
  String get commentaireJaime => 'Like';

  @override
  String commentaireNombreJaime(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n people like this',
      one: '1 person likes this',
    );
    return '$_temp0';
  }

  @override
  String get commentaireRepondre => 'Reply';

  @override
  String commentaireRepondreA(String nom) {
    return 'Reply to $nom';
  }

  @override
  String commentaireVoirReponses(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'View $n more replies',
      one: 'View 1 more reply',
    );
    return '$_temp0';
  }

  @override
  String get commentaireModifier => 'Edit comment';

  @override
  String get commentaireSupprimer => 'Delete';

  @override
  String get commentaireSupprimerTitre => 'Delete this comment?';

  @override
  String get commentaireSupprimerAide => 'Its replies disappear too.';

  @override
  String get commentaireOptions => 'Comment options';

  @override
  String get commentaireAnonyme => 'User';

  @override
  String get signalerAction => 'Report';

  @override
  String get signalerTitre => 'Why are you reporting this?';

  @override
  String get signalerAide => 'An administrator reviews it and can delete it. The author won\'t know who reported it.';

  @override
  String get signalerInsulte => 'Insult or threat';

  @override
  String get signalerMensonge => 'It\'s false';

  @override
  String get signalerPublicite => 'Advertising or scam';

  @override
  String get signalerDonnee => 'Personal information';

  @override
  String get signalerAutre => 'Other';

  @override
  String get signalerMerci => 'Thank you. An administrator will review it.';

  @override
  String get noteLivreurANoter => 'Deliveries to rate';

  @override
  String get noteLivreurNoter => 'Rate';

  @override
  String noteLivreurTitre(String nom) {
    return 'Your rating for $nom';
  }

  @override
  String get noteLivreurAide => 'The courier sees your rating and explanation. Other restaurants only see the average.';

  @override
  String get noteLivreurExplication => 'Explanation';

  @override
  String get noteLivreurExplicationRequise => 'Explain why you are giving fewer than 3 stars.';

  @override
  String get noteLivreurEnregistree => 'Rating saved.';

  @override
  String get noteLivreurPonctuel => 'On time';

  @override
  String get noteLivreurSoigneux => 'Careful';

  @override
  String get noteLivreurPoli => 'Polite';

  @override
  String get noteLivreurRetard => 'Late';

  @override
  String get noteLivreurAbime => 'Damaged meal';

  @override
  String get noteLivreurImpoli => 'Rude';

  @override
  String get mesNotesTitre => 'My ratings';

  @override
  String mesNotesAide(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ratings received',
      one: '1 rating received',
      zero: 'No ratings yet',
    );
    return '$_temp0';
  }

  @override
  String get mesNotesVide => 'No ratings yet';

  @override
  String get mesNotesVideAide => 'Restaurants can rate you after each delivery.';

  @override
  String get mesNotesContester => 'Dispute';

  @override
  String get mesNotesContesterTitre => 'Why are you disputing this rating?';

  @override
  String get mesNotesContesterAide =>
      'An administrator reviews it. If they agree with you, it no longer counts in your average.';

  @override
  String get moderationSignales => 'Reported';

  @override
  String get moderationLivreurs => 'Couriers';

  @override
  String get moderationSupprimer => 'Delete';

  @override
  String get moderationSupprimerTitre => 'Delete this content?';

  @override
  String get moderationSupprimerAide =>
      'It disappears from the app and its author receives the reason. You can restore it later.';

  @override
  String get moderationGarder => 'Keep';

  @override
  String get moderationRemettre => 'Restore';

  @override
  String get moderationSupprime => 'Deleted';

  @override
  String moderationSignalePar(int n, String motifs) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Reported $n times', one: 'Reported once');
    return '$_temp0: $motifs';
  }

  @override
  String get moderationVide => 'Nothing to review';

  @override
  String get moderationVideAide => 'Reported reviews, comments and ratings show up here.';

  @override
  String get moderationListeVide => 'Nothing in this list.';

  @override
  String moderationASupprimer(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n reported posts', one: '1 reported post');
    return '$_temp0';
  }

  @override
  String moderationNoteDe(String restaurant, String livreur) {
    return '$restaurant rated $livreur';
  }

  @override
  String get aideClientAvisQ => 'How do I rate a restaurant or comment on a dish?';

  @override
  String get aideClientAvisR =>
      'After an order is delivered or served, open its tracking page: give 1 to 5 stars and comment on a dish or the delivery. Something offensive? Tap the three dots, then Report.';
}
