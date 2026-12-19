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
  String get modeDemo => 'Demo mode (simulated data)';

  @override
  String get modeDemoAide => 'Pick a role to explore the app without a server.';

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
  String espaceEnPreparation(String role) {
    return '$role area';
  }

  @override
  String get espaceEnPreparationAide => 'These screens arrive as soon as their design is approved.';

  @override
  String get actionReessayer => 'Try again';

  @override
  String montantXaf(String montant) {
    return '$montant FCFA';
  }

  @override
  String get erreurReseau => 'No connection. Check your network and try again.';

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
  String get erreurPaiementEchoue => 'The payment failed. Try again or pay cash.';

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
  String actionReserverPour(String jour, String heure) {
    return 'Book for $jour at $heure';
  }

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
  String get filtreLivraison => 'Delivery';

  @override
  String get filtreQuartier => 'Neighbourhood';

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
  String get panierNouveauTitre => 'Start a new basket?';

  @override
  String panierNouveauTexte(String ancien, String nouveau) {
    return 'Your basket has dishes from $ancien. Remove them to order from $nouveau?';
  }

  @override
  String get panierNouveauConfirmer => 'New basket';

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
  String suiviArriveeVers(String heure) {
    return 'Arriving around $heure';
  }

  @override
  String suiviPreteVers(String heure) {
    return 'Ready around $heure';
  }

  @override
  String suiviNumero(String numero) {
    return 'Order $numero';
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
  String get suiviPaiementRembourse => 'Payment refunded.';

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
  String reservationPlacesRestantes(int n, String heure) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n seats left at $heure',
      one: '1 seat left at $heure',
    );
    return '$_temp0';
  }

  @override
  String get reservationChoisirHeure => 'Pick a time';

  @override
  String get reservationGratuit => 'Free · the restaurant confirms your table';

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
  String get erreurCommandeRequise => 'You can rate this restaurant after a delivered or served order.';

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
  String get profilModeDemoAide =>
      'Restaurants, orders, bookings and Mobile Money payment are simulated on this phone. Nothing is sent to a server and no money is charged. Data is cleared when the app is closed.';

  @override
  String get profilTelephone => 'Phone';
}
