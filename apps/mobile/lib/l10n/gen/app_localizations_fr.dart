// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get nomApp => 'Dschang Saveurs';

  @override
  String get connexionTitre => 'Connexion';

  @override
  String get connexionSousTitre => 'Commandez, réservez et gérez vos restaurants à Dschang.';

  @override
  String get champEmail => 'E-mail';

  @override
  String get champMotDePasse => 'Mot de passe';

  @override
  String get actionSeConnecter => 'Se connecter';

  @override
  String get actionSeDeconnecter => 'Se déconnecter';

  @override
  String get roleClient => 'Client';

  @override
  String get roleRestaurateur => 'Restaurateur';

  @override
  String get roleLivreur => 'Livreur';

  @override
  String get roleAdmin => 'Administrateur';

  @override
  String get langue => 'Langue';

  @override
  String get actionReessayer => 'Réessayer';

  @override
  String montantXaf(String montant) {
    return '$montant FCFA';
  }

  @override
  String get erreurReseau => 'Pas de connexion. Vérifiez votre réseau puis réessayez.';

  @override
  String get reveilServeur => 'Connexion au serveur en cours. Cela peut prendre 1 à 2 minutes.';

  @override
  String get erreurInconnue => 'Un problème est survenu. Réessayez dans un instant.';

  @override
  String get erreurIdentifiants => 'E-mail ou mot de passe incorrect.';

  @override
  String get erreurSessionExpiree => 'Votre session a expiré. Reconnectez-vous.';

  @override
  String get erreurAccesRefuse => 'Vous n\'avez pas accès à cette action.';

  @override
  String get erreurIntrouvable => 'Élément introuvable.';

  @override
  String get erreurTropDeTentatives => 'Trop de tentatives. Patientez quelques minutes.';

  @override
  String get erreurCodeInvalide => 'Code incorrect ou expiré.';

  @override
  String get erreurTransitionInterdite => 'Cette commande ne peut plus changer de statut ainsi.';

  @override
  String get erreurPlatIndisponible => 'Un plat de votre panier n\'est plus disponible.';

  @override
  String get erreurRestaurantFerme => 'Ce restaurant est fermé pour le moment.';

  @override
  String get erreurHorsZone => 'Ce quartier n\'est pas desservi par le restaurant.';

  @override
  String get erreurPaiementEnAttente => 'Le paiement n\'est pas encore confirmé.';

  @override
  String get erreurPaiementEchoue => 'Le paiement a échoué. Réessayez.';

  @override
  String get erreurCreneauComplet => 'Ce créneau est complet. Choisissez une autre heure.';

  @override
  String get erreurReservationsFermees => 'Ce restaurant ne prend pas de réservation pour l\'instant.';

  @override
  String get erreurDatePassee => 'Cette date est déjà passée.';

  @override
  String get erreurCreneauInvalide => 'Ce créneau n\'existe pas pour ce restaurant.';

  @override
  String get erreurDonneesInvalides => 'Certaines informations sont incorrectes. Vérifiez le formulaire.';

  @override
  String get erreurModeNonPropose => 'Ce restaurant ne propose pas ce mode de commande.';

  @override
  String get erreurServiceIndisponible => 'Le service est momentanément indisponible. Réessayez dans un instant.';

  @override
  String get erreurMotifRequis => 'Indiquez un motif.';

  @override
  String get accueilLivrerA => 'Livrer à';

  @override
  String accueilQuartierDschang(String quartier) {
    return '$quartier, Dschang';
  }

  @override
  String accueilTitre(String prenom) {
    return 'On mange quoi ce soir, $prenom ?';
  }

  @override
  String get accueilTitreAnonyme => 'On mange quoi ce soir ?';

  @override
  String get accueilPlatDuJour => 'Plat du jour';

  @override
  String get accueilPopulaires => 'Populaires à Dschang';

  @override
  String get notifications => 'Notifications';

  @override
  String get actionToutVoir => 'Tout voir';

  @override
  String get actionAjouter => 'Ajouter';

  @override
  String actionAjouterPlat(String plat) {
    return 'Ajouter $plat au panier';
  }

  @override
  String get actionAjouterUn => 'Ajouter un';

  @override
  String get actionRetirerUn => 'Retirer un';

  @override
  String get actionAnnuler => 'Annuler';

  @override
  String get actionCommander => 'Commander';

  @override
  String get actionCompris => 'Compris';

  @override
  String get actionEffacer => 'Effacer';

  @override
  String get actionEnregistrer => 'Enregistrer';

  @override
  String get actionModifier => 'Modifier';

  @override
  String actionPayer(String montant) {
    return 'Payer $montant';
  }

  @override
  String get actionReserver => 'Réserver';

  @override
  String get actionRetour => 'Retour';

  @override
  String get actionValider => 'Valider';

  @override
  String get actionVoirPanier => 'Voir le panier';

  @override
  String get ongletAccueil => 'Accueil';

  @override
  String get ongletRecherche => 'Recherche';

  @override
  String get ongletCommandes => 'Commandes';

  @override
  String get ongletReservations => 'Réservations';

  @override
  String get ongletProfil => 'Profil';

  @override
  String get rechercheIndication => 'Ndolé, poulet DG, soya…';

  @override
  String rechercheServiDans(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'servi dans $n restaurants',
      one: 'servi dans 1 restaurant',
      zero: 'servi dans aucun restaurant',
    );
    return '$_temp0';
  }

  @override
  String get rechercheAucunResultat => 'Aucun résultat. Essayez un autre plat ou retirez un filtre.';

  @override
  String get actionRechercher => 'Rechercher';

  @override
  String get rechercheEffacerFiltres => 'Retirer les filtres';

  @override
  String get chargementEnCours => 'Chargement en cours';

  @override
  String get filtreLivraison => 'Livraison';

  @override
  String get filtreQuartier => 'Quartier';

  @override
  String get quartierAutre => 'Autre';

  @override
  String get quartierAutreNom => 'Nom du quartier';

  @override
  String get quartierAutreErreur => 'Écrivez le nom du quartier (2 à 40 caractères).';

  @override
  String get filtrePrix => 'Prix';

  @override
  String filtrePrixMax(String montant) {
    return 'Jusqu\'à $montant';
  }

  @override
  String get filtreNote4 => 'Note 4+';

  @override
  String get filtreTous => 'Tous';

  @override
  String get restaurantOuvert => 'Ouvert';

  @override
  String get restaurantFerme => 'Fermé';

  @override
  String get platIndisponible => 'Indisponible';

  @override
  String get infoAujourdhui => 'Aujourd\'hui';

  @override
  String get infoFraisLivraison => 'Frais de livraison';

  @override
  String get infoUneTable => 'une table';

  @override
  String get modeLivraison => 'Livraison';

  @override
  String get modeEmporter => 'À emporter';

  @override
  String get modeSurPlace => 'Sur place';

  @override
  String get categoriePlats => 'Plats';

  @override
  String get categorieGrillades => 'Grillades';

  @override
  String get categorieEntrees => 'Entrées';

  @override
  String get categorieDesserts => 'Desserts';

  @override
  String get categorieBoissons => 'Boissons';

  @override
  String get categorieAutres => 'Autres';

  @override
  String get panierTitre => 'Votre commande';

  @override
  String get panierVide => 'Votre panier est vide.';

  @override
  String get panierAjouterPlat => 'Ajouter un plat';

  @override
  String get panierSousTotal => 'Sous-total';

  @override
  String get panierLivraison => 'Livraison';

  @override
  String get panierTotal => 'Total';

  @override
  String modeLivraisonAide(String montant) {
    return 'Livraison : $montant pour toute la commande, quel que soit le nombre de plats.';
  }

  @override
  String get modeEmporterAide => 'Vous venez chercher votre commande au restaurant : pas de frais de livraison.';

  @override
  String get modeSurPlaceAide => 'Vous mangez au restaurant : pas de frais de livraison.';

  @override
  String panierRestaurants(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n restaurants', one: '1 restaurant');
    return '$_temp0';
  }

  @override
  String panierPlusieurs(int n) {
    return '$n restaurants, une commande pour chacun';
  }

  @override
  String get panierAutreRestaurant => 'Ajouter un autre restaurant';

  @override
  String get panierTotalRestaurant => 'Total de ce restaurant';

  @override
  String panierEnvoyees(int n) {
    return '$n commandes envoyées, une par restaurant.';
  }

  @override
  String panierEnvoiPartiel(String envoyees, String echecs) {
    return 'Commande envoyée : $envoyees. Pas encore envoyée : $echecs.';
  }

  @override
  String get paiementEspecesRemise => 'Espèces à la remise';

  @override
  String paiementConfirmerPlusieurs(int n) {
    return 'Vous recevrez $n demandes de paiement, une par restaurant. Confirmez chacune avec votre code MoMo.';
  }

  @override
  String get platAjouter => 'Ajouter au panier';

  @override
  String get platAgrandirPhoto => 'Agrandir la photo';

  @override
  String get platSansDescription => 'Le restaurant n\'a pas encore décrit ce plat.';

  @override
  String platVoirRestaurant(String restaurant) {
    return 'Voir la carte de $restaurant';
  }

  @override
  String get suiviPaiementEspecesRecu => 'Payé en espèces.';

  @override
  String get adresseTitre => 'Adresse de livraison';

  @override
  String get adresseAjouter => 'Ajoutez votre adresse';

  @override
  String get adresseAide => 'Un repère suffit : le livreur vous appelle en arrivant.';

  @override
  String get adresseRepere => 'Repère (ex. près de la pharmacie)';

  @override
  String get adresseIndications => 'Indications (ex. portail bleu)';

  @override
  String get adresseTelephone => 'Téléphone';

  @override
  String get adresseRequise => 'Indiquez un repère.';

  @override
  String get erreurTelephone => 'Numéro camerounais à 9 chiffres, par ex. 690 12 34 41.';

  @override
  String get paiementTitre => 'Paiement';

  @override
  String get paiementMtn => 'MTN Mobile Money';

  @override
  String get paiementOrange => 'Orange Money';

  @override
  String get paiementEspecesLivraison => 'Espèces à la livraison';

  @override
  String get paiementEspecesRetrait => 'Espèces au retrait';

  @override
  String get paiementEspecesSurPlace => 'Espèces sur place';

  @override
  String get paiementNumeroMomo => 'Numéro Mobile Money';

  @override
  String paiementDebitSur(String numero) {
    return 'Débit sur $numero · Modifier';
  }

  @override
  String get paiementAjouterNumero => 'Ajouter le numéro à débiter';

  @override
  String get paiementConfirmerTelephone => 'Confirmez ensuite sur votre téléphone avec votre code MoMo.';

  @override
  String get suiviRecue => 'Commande envoyée';

  @override
  String get suiviAcceptee => 'Commande acceptée';

  @override
  String get suiviEnPreparation => 'En préparation';

  @override
  String get suiviPreteLivraison => 'Prête, bientôt en route';

  @override
  String get suiviPreteRetrait => 'Votre commande est prête';

  @override
  String get suiviEnRoute => 'Votre commande est en route';

  @override
  String get suiviLivree => 'Commande livrée';

  @override
  String get suiviRecuperee => 'Commande récupérée';

  @override
  String get suiviServie => 'Bon appétit !';

  @override
  String get suiviRefusee => 'Commande refusée';

  @override
  String get suiviAnnulee => 'Commande annulée';

  @override
  String suiviNumero(String numero) {
    return 'Commande $numero';
  }

  @override
  String suiviArriveeEntre(String debut, String fin) {
    return 'Arrivée entre $debut et $fin';
  }

  @override
  String suiviPreteEntre(String debut, String fin) {
    return 'Prête entre $debut et $fin';
  }

  @override
  String suiviFourchette(int min, int max) {
    return '$min à $max';
  }

  @override
  String suiviRetard(String heure) {
    return 'Votre commande a du retard. Nouvelle heure prévue : $heure au plus tard.';
  }

  @override
  String get suiviAnnulerRetardAide =>
      'Le restaurant n\'a pas commencé votre commande. Vous pouvez l\'annuler gratuitement.';

  @override
  String get suiviAnnulerRetardTexte =>
      'Le restaurant a trop de retard : l\'annulation est gratuite. Si vous avez payé par Mobile Money, vous êtes remboursé en entier.';

  @override
  String get restoTempsTitre => 'Dans combien de temps le plat sera-t-il prêt ?';

  @override
  String get restoTempsAide => 'Le client voit cette heure, avec le trajet du livreur en plus.';

  @override
  String restoTempsMinutes(int n) {
    return '$n min';
  }

  @override
  String restoPretPour(String heure) {
    return 'Prêt pour $heure';
  }

  @override
  String restoPretEnRetard(String heure) {
    return 'Prévu à $heure, en retard';
  }

  @override
  String get restoAjouterTemps => 'Ajouter du temps';

  @override
  String get restoAjouterTempsTitre => 'Combien de minutes en plus ?';

  @override
  String get restoAjouterTempsAide => 'Le client reçoit la nouvelle heure.';

  @override
  String restoTempsPlus(int n) {
    return '+ $n min';
  }

  @override
  String get restoMomentLivreur => 'Le plat est bientôt prêt : c\'est le moment de proposer la course.';

  @override
  String get restoPlatRemis => 'Plat remis au livreur';

  @override
  String restoPlatRemisAttente(String heure) {
    return 'Plat remis à $heure. Le livreur doit confirmer.';
  }

  @override
  String get restoPlatRemisConfirme => 'Remise confirmée des deux côtés.';

  @override
  String get restoPlatRemisOubli => 'Le livreur dit avoir le plat. Confirmez la remise.';

  @override
  String livreurPlatPretVers(String heure) {
    return 'Plat prêt vers $heure';
  }

  @override
  String get livreurPlatPasPret => 'Vous pourrez confirmer quand le restaurant aura marqué le plat prêt.';

  @override
  String get livreurPlatPret => 'Le plat est prêt';

  @override
  String livreurPlatRemis(String heure) {
    return 'Le restaurant indique vous avoir remis le plat à $heure. Confirmez si vous l\'avez.';
  }

  @override
  String get adminRetard => 'Retard de livraison';

  @override
  String adminRetardDetail(int total, int resto, int livreur) {
    return '$total min (restaurant $resto, livreur $livreur)';
  }

  @override
  String get suiviMin => 'min';

  @override
  String suiviMotif(String motif) {
    return 'Motif : $motif';
  }

  @override
  String get suiviEchecAide =>
      'Le restaurant n\'a pas pu prendre votre commande. Si vous avez payé par Mobile Money, vous êtes remboursé.';

  @override
  String suiviArticles(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n articles', one: '1 article');
    return '$_temp0';
  }

  @override
  String get suiviPaiementReussi => 'Paiement Mobile Money reçu.';

  @override
  String get suiviPaiementEnAttente => 'Paiement en attente : validez la demande sur votre téléphone.';

  @override
  String get suiviPaiementRembourse => 'Paiement remboursé en entier sur votre Mobile Money.';

  @override
  String suiviPaiementEspeces(String montant) {
    return 'À payer en espèces : $montant';
  }

  @override
  String get etapeRecue => 'Reçue';

  @override
  String get etapePreparee => 'Préparée';

  @override
  String get etapePrete => 'Prête';

  @override
  String get etapeEnRoute => 'En route';

  @override
  String get etapeLivree => 'Livrée';

  @override
  String get etapeRecuperee => 'Récupérée';

  @override
  String get etapeServie => 'Servie';

  @override
  String get reservationTitre => 'Réserver une table';

  @override
  String get reservationDate => 'Date';

  @override
  String get reservationHeure => 'Heure';

  @override
  String get reservationPersonnes => 'Personnes';

  @override
  String get reservationDemande => 'Demande particulière';

  @override
  String get reservationDemandeExemple => 'Anniversaire, table au calme si possible';

  @override
  String get reservationAucunCreneau => 'Aucun créneau ce jour-là. Essayez une autre date.';

  @override
  String reservationComplet(String heures) {
    return '$heures complet';
  }

  @override
  String get reservationChoisirHeure => 'Choisissez une heure';

  @override
  String get reservationEnvoyee => 'Demande envoyée';

  @override
  String reservationEnvoyeeAide(String restaurant, String jour, String heure, int personnes) {
    String _temp0 = intl.Intl.pluralLogic(
      personnes,
      locale: localeName,
      other: '$personnes personnes',
      one: '1 personne',
    );
    return '$restaurant confirme votre table pour le $jour à $heure ($_temp0).';
  }

  @override
  String get erreurNomRequis => 'Indiquez votre nom pour créer le compte.';

  @override
  String get erreurEmailDejaUtilise => 'Un compte existe déjà avec cet e-mail.';

  @override
  String get erreurTelephoneDejaUtilise => 'Un compte existe déjà avec ce numéro.';

  @override
  String get erreurPaiementDejaReussi => 'Cette commande est déjà payée.';

  @override
  String get erreurCommandeNonPayable => 'Cette commande ne peut pas être payée par Mobile Money.';

  @override
  String get erreurIdempotenceConflit => 'Cette demande a déjà été envoyée avec d\'autres informations. Réessayez.';

  @override
  String get erreurModeNonLivraison => 'Cette commande n\'est pas en livraison.';

  @override
  String get erreurCreneauNonCommence => 'Ce créneau n\'a pas encore commencé.';

  @override
  String get erreurLivreurDejaInscrit => 'Vous êtes déjà inscrit comme livreur.';

  @override
  String get erreurLivreurNonValide => 'Votre compte livreur n\'est pas encore validé.';

  @override
  String get erreurLivreurIndisponible => 'Ce livreur n\'est pas disponible pour le moment.';

  @override
  String get erreurLivreurNonRattache => 'Ce livreur ne livre pas pour ce restaurant.';

  @override
  String get erreurCollaborationExistante => 'Une demande existe déjà avec ce restaurant.';

  @override
  String get erreurCodeRemiseInvalide => 'Code de remise incorrect. Demandez-le à nouveau au client.';

  @override
  String get erreurTropDEssaisCode => 'Trop de codes faux. Le restaurant doit débloquer la course.';

  @override
  String get erreurCommandeRequise => 'Vous pourrez donner votre avis après une commande livrée ou servie.';

  @override
  String get erreurPeriodeInvalide => 'Cette période n\'est pas valide.';

  @override
  String get erreurPeriodeTropLongue => 'Choisissez une période plus courte.';

  @override
  String nombreAvis(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n avis', one: '1 avis');
    return '$_temp0';
  }

  @override
  String get commandesVide => 'Aucune commande pour l\'instant.';

  @override
  String get commandesVideAide => 'Choisissez un restaurant et passez votre première commande.';

  @override
  String get commandesExplorer => 'Trouver un restaurant';

  @override
  String get commandesEnCours => 'En cours';

  @override
  String get commandesTerminees => 'Terminées';

  @override
  String get reservationsVide => 'Aucune réservation pour l\'instant.';

  @override
  String get reservationsVideAide => 'Réservez une table depuis la fiche d\'un restaurant.';

  @override
  String get reservationStatutDemandee => 'En attente';

  @override
  String get reservationStatutConfirmee => 'Confirmée';

  @override
  String get reservationStatutRefusee => 'Refusée';

  @override
  String get reservationStatutAnnulee => 'Annulée';

  @override
  String get reservationStatutHonoree => 'Honorée';

  @override
  String get reservationStatutAbsent => 'Absent';

  @override
  String get reservationAnnuler => 'Annuler la réservation';

  @override
  String get reservationAnnulerConfirmer => 'Annuler cette réservation ?';

  @override
  String get reservationGarder => 'Garder';

  @override
  String reservationLigne(String jour, String heure, int personnes) {
    String _temp0 = intl.Intl.pluralLogic(
      personnes,
      locale: localeName,
      other: '$personnes personnes',
      one: '1 personne',
    );
    return '$jour à $heure · $_temp0';
  }

  @override
  String get profilTelephone => 'Téléphone';

  @override
  String get actionAccepter => 'Accepter';

  @override
  String get actionConfirmer => 'Confirmer';

  @override
  String get actionRefuser => 'Refuser';

  @override
  String get proMotif => 'Motif';

  @override
  String get proDisponible => 'Disponible';

  @override
  String get proIndisponible => 'Indisponible';

  @override
  String get proLivreurIndependant => 'Indépendant';

  @override
  String get proLivreurRestaurant => 'Du restaurant';

  @override
  String get proMoyenMoto => 'Moto';

  @override
  String get proMoyenVelo => 'Vélo';

  @override
  String get proMoyenVoiture => 'Voiture';

  @override
  String get proMoyenPied => 'À pied';

  @override
  String get proPeriodeJour => 'Jour';

  @override
  String get proPeriodeSemaine => 'Semaine';

  @override
  String get proPeriodeMois => 'Mois';

  @override
  String proIlYASecondes(int n) {
    return 'il y a $n s';
  }

  @override
  String proIlYAMinutes(int n) {
    return 'il y a $n min';
  }

  @override
  String proIlYAHeures(int n) {
    return 'il y a $n h';
  }

  @override
  String proDuAu(String du, String au) {
    return '$du au $au';
  }

  @override
  String get proChiffreAffaires => 'Chiffre d\'affaires';

  @override
  String proCommandesPanierMoyen(int n, String panier) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n commandes · panier moyen $panier',
      one: '1 commande · panier moyen $panier',
      zero: 'Aucune commande',
    );
    return '$_temp0';
  }

  @override
  String get proPlatsLesPlusVendus => 'Plats les plus vendus';

  @override
  String get proAucuneVente => 'Aucune vente sur cette période.';

  @override
  String proVendus(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n vendus', one: '1 vendu');
    return '$_temp0';
  }

  @override
  String get proGraphiqueVentes => 'Chiffre d\'affaires par jour';

  @override
  String get proTelechargerRapport => 'Télécharger le rapport PDF';

  @override
  String get restoEspace => 'Espace restaurateur';

  @override
  String get restoOngletCommandes => 'Commandes';

  @override
  String get restoOngletCarte => 'Carte';

  @override
  String get restoOngletLivreurs => 'Livreurs';

  @override
  String get restoOngletStats => 'Stats';

  @override
  String get restoTuileCommandes => 'commandes aujourd\'hui';

  @override
  String get restoTuileChiffre => 'FCFA aujourd\'hui';

  @override
  String get restoTuileReservations => 'réservations aujourd\'hui';

  @override
  String get restoFileNouvelles => 'Nouvelles';

  @override
  String get restoFileEnCours => 'En cours';

  @override
  String get restoFilePretes => 'Prêtes';

  @override
  String get restoCommandesVide => 'Aucune commande ici pour le moment.';

  @override
  String get restoCommandesVideAide => 'Les nouvelles commandes arrivent en direct, sans recharger.';

  @override
  String get restoPaiementEspeces => 'Espèces';

  @override
  String get restoPaiementMomoPaye => 'MoMo payé';

  @override
  String get restoPaiementMomoAttente => 'MoMo en attente';

  @override
  String restoRefuserTitre(String numero) {
    return 'Refuser la commande $numero';
  }

  @override
  String get restoMotifRupture => 'Plat en rupture';

  @override
  String get restoMotifTropDeCommandes => 'Trop de commandes';

  @override
  String get restoMotifFermeture => 'Fermeture';

  @override
  String get restoLancerPreparation => 'Lancer la préparation';

  @override
  String get restoMarquerPrete => 'Marquer prête';

  @override
  String get restoRemiseClient => 'Remise au client';

  @override
  String get restoServie => 'Servie';

  @override
  String get restoAttribuerLivreur => 'Attribuer un livreur';

  @override
  String get restoChoisirLivreur => 'Choisir un livreur';

  @override
  String restoCourseProposee(String nom) {
    return 'Course proposée à $nom.';
  }

  @override
  String get restoCourseEnAttente => 'en attente de réponse';

  @override
  String get restoCourseAcceptee => 'en route vers le restaurant';

  @override
  String get restoCourseEnRoute => 'en route vers le client';

  @override
  String get restoCarteTitre => 'Ma carte';

  @override
  String get restoAjouterPlat => 'Ajouter';

  @override
  String get restoCarteVide => 'Votre carte est vide.';

  @override
  String get restoCarteVideAide => 'Ajoutez vos plats pour recevoir des commandes.';

  @override
  String get restoCategorieEntrees => 'Entrées';

  @override
  String get restoCategoriePlats => 'Plats';

  @override
  String get restoCategorieGrillades => 'Grillades';

  @override
  String get restoCategorieBoissons => 'Boissons';

  @override
  String get restoCategorieDesserts => 'Desserts';

  @override
  String get restoCategorieAutres => 'Autres';

  @override
  String get restoPlatIndisponible => 'Indisponible aujourd\'hui';

  @override
  String restoDisponibiliteDe(String plat) {
    return 'Disponibilité de $plat';
  }

  @override
  String get restoNouveauPlat => 'Nouveau plat';

  @override
  String get restoModifierPlat => 'Modifier le plat';

  @override
  String get restoChampNomPlat => 'Nom du plat';

  @override
  String get restoChampPrix => 'Prix';

  @override
  String get restoChampDescription => 'Description (facultatif)';

  @override
  String get restoSupprimerPlat => 'Supprimer le plat';

  @override
  String restoSupprimerPlatTitre(String plat) {
    return 'Supprimer « $plat » ?';
  }

  @override
  String get restoSupprimerPlatTexte => 'Le plat disparaît de la carte. Les commandes passées ne changent pas.';

  @override
  String restoPersonnes(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n personnes', one: '1 personne');
    return '$_temp0';
  }

  @override
  String get restoClientArrive => 'Arrivé';

  @override
  String get restoReservationsVide => 'Aucune réservation ce jour-là.';

  @override
  String get restoReservationsVideAide => 'Les demandes des clients apparaissent ici, à confirmer ou refuser.';

  @override
  String get restoLivreursTitre => 'Livreurs';

  @override
  String get restoAjouterLivreur => 'Ajouter un livreur';

  @override
  String get restoAjouterLivreurAide => 'Un livreur salarié du restaurant, qui livre seulement vos commandes.';

  @override
  String get restoChampNomLivreur => 'Nom du livreur';

  @override
  String get restoDemandesCollaboration => 'Demandes de collaboration';

  @override
  String get restoMesLivreurs => 'Mes livreurs';

  @override
  String get restoLivreursVide => 'Aucun livreur pour le moment.';

  @override
  String get restoLivreursVideAide => 'Ajoutez un livreur du restaurant ou acceptez une demande.';

  @override
  String get restoVentesTitre => 'Ventes';

  @override
  String get livreurEspace => 'Espace livreur';

  @override
  String livreurBonjour(String prenom) {
    return 'Bonjour $prenom';
  }

  @override
  String get livreurOngletCourses => 'Courses';

  @override
  String get livreurHorsLigne => 'Vous êtes hors ligne. Passez en disponible pour recevoir des courses.';

  @override
  String get livreurCourseEnCours => 'Course en cours';

  @override
  String get livreurCoursesProposees => 'Courses proposées';

  @override
  String get livreurOuvrir => 'Ouvrir';

  @override
  String get livreurAucuneCourse => 'Aucune course proposée.';

  @override
  String get livreurAucuneCourseAide => 'Les restaurants partenaires vous proposent leurs livraisons ici.';

  @override
  String get livreurAucuneCourseHorsLigne => 'Passez en disponible pour en recevoir.';

  @override
  String livreurRetrait(String resto) {
    return 'Retrait : $resto';
  }

  @override
  String livreurLivraisonA(String lieu) {
    return 'Livraison : $lieu';
  }

  @override
  String livreurAEncaisser(String montant) {
    return 'À encaisser : $montant';
  }

  @override
  String get livreurStatutAAttribuer => 'À attribuer';

  @override
  String get livreurStatutProposee => 'Proposée';

  @override
  String get livreurStatutAcceptee => 'Acceptée';

  @override
  String get livreurStatutRecuperee => 'Récupérée';

  @override
  String livreurDirectionResto(String resto) {
    return 'Retrait chez $resto';
  }

  @override
  String livreurDirectionClient(String quartier) {
    return 'Livraison à $quartier';
  }

  @override
  String livreurRecupererCommande(String numero) {
    return 'Commande $numero à récupérer';
  }

  @override
  String get livreurAppelerClient => 'Appeler le client';

  @override
  String get livreurCopierNumero => 'Copier le numéro';

  @override
  String get livreurJaiRecupere => 'J\'ai récupéré le plat';

  @override
  String get livreurCodeRemise => 'Code de remise donné par le client';

  @override
  String livreurCodeIncorrect(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Code incorrect, $n essais restants.',
      one: 'Code incorrect, 1 essai restant.',
      zero: 'Code incorrect. Plus aucun essai : appelez le restaurant.',
    );
    return '$_temp0';
  }

  @override
  String get livreurConfirmerLivraison => 'Confirmer la livraison';

  @override
  String livreurCourseTerminee(String gain) {
    return 'Course terminée · + $gain';
  }

  @override
  String get livreurHistorique => 'Historique';

  @override
  String get livreurGains => 'Gains';

  @override
  String livreurEspecesEncaissees(String montant) {
    return 'Espèces reçues des clients : $montant';
  }

  @override
  String get livreurParRestaurant => 'Par restaurant';

  @override
  String livreurNombreCourses(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n courses', one: '1 course');
    return '$_temp0';
  }

  @override
  String get livreurCoursesTerminees => 'Courses terminées';

  @override
  String get livreurHistoriqueVide => 'Aucune course terminée sur cette période.';

  @override
  String get livreurHistoriqueVideAide => 'Vos livraisons apparaissent ici une fois remises.';

  @override
  String get livreurMoyen => 'Moyen de transport';

  @override
  String get livreurRestaurantsPartenaires => 'Restaurants partenaires';

  @override
  String get livreurAucunPartenaire => 'Aucun pour le moment.';

  @override
  String get adminEspace => 'Administration';

  @override
  String get adminTableauTitre => 'Tableau de bord';

  @override
  String get adminOngletTableau => 'Tableau';

  @override
  String get adminOngletRestaurants => 'Restaurants';

  @override
  String get adminOngletComptes => 'Comptes';

  @override
  String get adminOngletRapports => 'Rapports';

  @override
  String get adminTuileCommandes => 'Commandes';

  @override
  String adminTuileRestaurants(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'restaurants actifs · $n en attente',
      zero: 'restaurants actifs',
    );
    return '$_temp0';
  }

  @override
  String get adminTuileCommissions => 'Commissions';

  @override
  String get adminATraiter => 'À traiter';

  @override
  String adminRestaurantsAValider(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n restaurants à valider',
      one: '1 restaurant à valider',
    );
    return '$_temp0';
  }

  @override
  String adminLivreursAValider(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n livreurs à valider',
      one: '1 livreur à valider',
    );
    return '$_temp0';
  }

  @override
  String get adminCommandesParStatut => 'Commandes par statut';

  @override
  String get adminStatutPrete => 'Prête';

  @override
  String get adminParMode => 'Par mode';

  @override
  String adminNombreCommandes(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n commandes', one: '1 commande');
    return '$_temp0';
  }

  @override
  String get adminVentesParJour => 'Chiffre d\'affaires par jour';

  @override
  String get adminRestaurantsTitre => 'Restaurants';

  @override
  String get adminEnAttente => 'En attente';

  @override
  String get adminValides => 'Validés';

  @override
  String get adminSuspendus => 'Suspendus';

  @override
  String get adminRefuses => 'Refusés';

  @override
  String get adminValider => 'Valider';

  @override
  String get adminValide => 'Validé';

  @override
  String get adminSuspendre => 'Suspendre';

  @override
  String get adminReactiver => 'Réactiver';

  @override
  String get adminVoirAvis => 'Voir les avis';

  @override
  String adminRefuserTitre(String nom) {
    return 'Refuser $nom';
  }

  @override
  String adminSuspendreTitre(String nom) {
    return 'Suspendre $nom';
  }

  @override
  String get adminMotifPieces => 'Pièces manquantes';

  @override
  String get adminMotifAdresse => 'Adresse introuvable';

  @override
  String get adminMotifPlaintes => 'Plaintes répétées';

  @override
  String get adminMotifPieceIllisible => 'Pièce d\'identité illisible';

  @override
  String get adminMotifInjurieux => 'Propos injurieux';

  @override
  String get adminMotifHorsSujet => 'Hors sujet';

  @override
  String get adminDecisionEnregistree => 'Décision enregistrée.';

  @override
  String get adminRestaurantsVide => 'Aucun restaurant dans cette liste.';

  @override
  String get adminRestaurantsVideAide => 'Les nouvelles inscriptions arrivent dans « En attente ».';

  @override
  String get adminComptesTitre => 'Comptes';

  @override
  String get adminLivreurs => 'Livreurs';

  @override
  String get adminAvis => 'Avis';

  @override
  String get adminLivreursVide => 'Aucun livreur dans cette liste.';

  @override
  String get adminLivreursVideAide => 'Les livreurs indépendants inscrits apparaissent ici.';

  @override
  String get adminAvisVide => 'Aucun avis pour le moment.';

  @override
  String get adminRapportsTitre => 'Rapports';

  @override
  String get adminRapportGlobal => 'Rapport global';

  @override
  String get adminAnnonce => 'Annonce';

  @override
  String get adminAnnonceAide => 'Envoyée en notification, en français et en anglais selon la langue de chacun.';

  @override
  String get adminCibleTous => 'Tous';

  @override
  String get adminCibleClients => 'Clients';

  @override
  String get adminCibleRestaurateurs => 'Restaurateurs';

  @override
  String get adminCibleLivreurs => 'Livreurs';

  @override
  String get adminTitreFr => 'Titre (français)';

  @override
  String get adminTitreEn => 'Titre (anglais)';

  @override
  String get adminTexteFr => 'Texte (français)';

  @override
  String get adminTexteEn => 'Texte (anglais)';

  @override
  String get adminPublierAnnonce => 'Publier l\'annonce';

  @override
  String get adminAnnoncePubliee => 'Annonce publiée.';

  @override
  String get proStatutLivree => 'Livrée';

  @override
  String get proStatutAnnulee => 'Annulée';

  @override
  String get adminStatutRecue => 'Reçue';

  @override
  String get adminStatutAcceptee => 'Acceptée';

  @override
  String get adminStatutEnPreparation => 'En préparation';

  @override
  String get adminStatutEnRoute => 'En route';

  @override
  String get adminStatutServie => 'Servie';

  @override
  String get adminStatutRefusee => 'Refusée';

  @override
  String get adminReservations => 'Réservations';

  @override
  String get adminUtilisateurs => 'Utilisateurs';

  @override
  String get adminRechercherCompte => 'Rechercher un compte';

  @override
  String get adminRechercherCompteAide => 'Nom, téléphone ou e-mail';

  @override
  String get adminTousRoles => 'Tous';

  @override
  String adminSuspendreCompte(String nom) {
    return 'Suspendre le compte de $nom';
  }

  @override
  String get adminMotifImpayes => 'Commandes non payées';

  @override
  String get adminMotifComportement => 'Comportement abusif';

  @override
  String get adminMotifFauxCompte => 'Faux compte';

  @override
  String get adminComptesVide => 'Aucun compte trouvé';

  @override
  String get adminComptesVideAide => 'Changez le rôle ou la recherche.';

  @override
  String adminNombreComptes(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n comptes', one: '1 compte');
    return '$_temp0';
  }

  @override
  String get adminVoirPlus => 'Voir plus';

  @override
  String get adminVous => 'vous';

  @override
  String get adminCompteSuspendu => 'Suspendu';

  @override
  String adminInscritLe(String date) {
    return 'Inscrit le $date';
  }

  @override
  String get adminFiltreToutes => 'Toutes';

  @override
  String get adminFiltreEchouees => 'Refusées ou annulées';

  @override
  String get adminCommandesTitre => 'Toutes les commandes';

  @override
  String get adminVoirCommandes => 'Voir tout';

  @override
  String get adminRestaurant => 'Restaurant';

  @override
  String get adminTousRestaurants => 'Tous les restaurants';

  @override
  String get adminCommandesVide => 'Aucune commande sur cette période';

  @override
  String get adminCommandesVideAide => 'Choisissez une autre période, un autre statut ou un autre restaurant.';

  @override
  String get adminHistorique => 'Historique';

  @override
  String get adminPaiementMomo => 'Mobile Money';

  @override
  String get adminPaiementEspeces => 'Espèces';

  @override
  String get adminPaiementEnAttente => 'en attente';

  @override
  String get adminPaiementReussi => 'payé';

  @override
  String get adminPaiementEchoue => 'échoué';

  @override
  String get adminPaiementRembourse => 'remboursé';

  @override
  String get adminPaiementAEncaisser => 'à encaisser';

  @override
  String get livreurToutesCourses => 'Toutes mes courses';

  @override
  String get livreurToutesCoursesVideAide =>
      'Les courses que vous acceptez, livrez ou qui sont annulées apparaissent ici.';

  @override
  String get livreurFiltreLivrees => 'Livrées';

  @override
  String get livreurFiltreAnnulees => 'Annulées';

  @override
  String proRapportEnregistre(String nom) {
    return 'Rapport enregistré : $nom';
  }

  @override
  String get proPartager => 'Partager';

  @override
  String get erreurCompteSuspendu => 'Ce compte est suspendu. Contactez l\'équipe Dschang Saveurs.';

  @override
  String get actionAfficher => 'Afficher le mot de passe';

  @override
  String get actionMasquer => 'Masquer le mot de passe';

  @override
  String get actionChangerNumero => 'Changer de numéro';

  @override
  String get actionCreerMonCompte => 'Créer mon compte';

  @override
  String get actionCreerUnCompte => 'Créer un compte';

  @override
  String get actionRecevoirCode => 'Recevoir le code par SMS';

  @override
  String get adminModifierRoles => 'Rôles';

  @override
  String get adminRoleAdminSoiMeme => 'Vous ne pouvez pas retirer votre propre rôle administrateur.';

  @override
  String get adminRoleAideAdmin => 'Gère les comptes, les restaurants et les rapports.';

  @override
  String get adminRoleAideClient => 'Toujours actif : chaque compte peut commander et réserver.';

  @override
  String get adminRoleAideLivreur => 'Livre les commandes (profil livreur à compléter).';

  @override
  String get adminRoleAideRestaurateur => 'Gère un restaurant (à inscrire puis valider).';

  @override
  String adminRolesDe(String nom) {
    return 'Rôles de $nom';
  }

  @override
  String get adminRolesEffet => 'Le compte voit ses nouveaux rôles dans les 15 minutes, ou à sa prochaine connexion.';

  @override
  String get adminRolesEnregistres => 'Rôles mis à jour.';

  @override
  String get aideMotDePasse => '8 caractères minimum';

  @override
  String get authAccroche => 'Les saveurs de Dschang, à portée de main.';

  @override
  String get authAtoutCommander => 'Commandez dans les restaurants de votre quartier, livrés ou à emporter.';

  @override
  String get authAtoutReserver => 'Réservez votre table en quelques secondes.';

  @override
  String get authAtoutPayer => 'Payez par MTN MoMo ou Orange Money.';

  @override
  String get champCodeSms => 'Code reçu par SMS (6 chiffres)';

  @override
  String get champNom => 'Nom complet';

  @override
  String get champRequis => 'Champ requis';

  @override
  String get champTelephoneFacultatif => 'Téléphone (facultatif)';

  @override
  String get compteActionInscrireRestaurant => 'Inscrire mon restaurant';

  @override
  String get compteDevenirRestaurateur => 'Devenir restaurateur';

  @override
  String get compteDevenirRestaurateurTexte =>
      'Vous gardez votre compte client et ouvrez un espace restaurateur. Votre restaurant sera visible des clients une fois validé par l\'équipe.';

  @override
  String get compteModifierNom => 'Modifier mon nom';

  @override
  String get compteRejoindre => 'Rejoindre Dschang Saveurs';

  @override
  String get connexionAide => 'Avec Google ou un code reçu par e-mail.';

  @override
  String connexionCodeEnvoye(String telephone) {
    return 'Code envoyé au $telephone. Il est valable 5 minutes.';
  }

  @override
  String get connexionParSms => 'Par SMS';

  @override
  String get connexionPasDeCompte => 'Pas encore de compte ?';

  @override
  String get connexionPremiereFois =>
      'Première connexion avec ce numéro : indiquez votre nom pour créer votre compte client.';

  @override
  String get erreurEmailFormat => 'Saisissez une adresse e-mail valide, par exemple nom@exemple.cm.';

  @override
  String get erreurIdentifiantsVides => 'Saisissez votre e-mail et votre mot de passe.';

  @override
  String get erreurMotDePasseCourt => 'Le mot de passe doit faire au moins 8 caractères.';

  @override
  String get erreurTelephoneFormat => 'Saisissez les 9 chiffres du numéro, par exemple 690 12 34 56.';

  @override
  String get erreurTelephoneRequis => 'Le téléphone est requis pour les livreurs.';

  @override
  String espaceAller(String espace) {
    return 'Aller à l\'espace $espace';
  }

  @override
  String get espaceRetourClient => 'Retour à l\'espace client';

  @override
  String get espacesAide => 'Un seul compte : commandez comme client et gérez votre activité.';

  @override
  String get espacesTitre => 'Mes espaces';

  @override
  String get inscriptionClientAide => 'Commander et réserver';

  @override
  String get inscriptionClientSuite =>
      'Vous pourrez aussi devenir restaurateur ou livreur plus tard, depuis votre profil.';

  @override
  String get inscriptionDejaUnCompte => 'Déjà un compte ?';

  @override
  String get inscriptionJeSuis => 'Choisissez le type de compte.';

  @override
  String get inscriptionLivreurAide => 'Livrer les commandes';

  @override
  String get inscriptionLivreurSuite => 'Votre profil livreur sera vérifié par l\'équipe avant vos premières courses.';

  @override
  String get inscriptionRestaurateurAide => 'Gérer mon restaurant';

  @override
  String get inscriptionRestaurateurSuite =>
      'Juste après, vous inscrirez votre restaurant. Il apparaîtra aux clients une fois validé par l\'équipe.';

  @override
  String get inscriptionTitre => 'Créer un compte';

  @override
  String get livreurActionEnvoyer => 'Envoyer ma demande';

  @override
  String get livreurBandeauEnAttente =>
      'Votre profil livreur est en attente de validation par l\'équipe. Vous recevrez des courses dès qu\'il sera validé.';

  @override
  String get livreurBandeauRefuse =>
      'Votre demande de livreur a été refusée. Contactez l\'équipe Dschang Saveurs pour en savoir plus.';

  @override
  String get livreurBandeauSuspendu => 'Votre profil livreur est suspendu. Contactez l\'équipe Dschang Saveurs.';

  @override
  String get livreurDevenirAide =>
      'Livrez les commandes des restaurants de Dschang. L\'équipe vérifie chaque profil avant les premières courses.';

  @override
  String get livreurDevenirTitre => 'Devenir livreur';

  @override
  String get restoActionSoumettre => 'Envoyer pour validation';

  @override
  String restoBandeauEnAttente(String nom) {
    return '$nom est en attente de validation par l\'équipe. Préparez déjà votre carte : elle sera visible dès la validation.';
  }

  @override
  String restoBandeauRefuse(String nom) {
    return '$nom n\'a pas été validé. Corrigez sa fiche depuis le profil puis contactez l\'équipe.';
  }

  @override
  String restoBandeauSuspendu(String nom) {
    return '$nom est suspendu et n\'apparaît plus aux clients. Contactez l\'équipe Dschang Saveurs.';
  }

  @override
  String get restoChampAdresse => 'Adresse';

  @override
  String get restoChampAdresseExemple => 'Ex. : Marché A, face à la pharmacie';

  @override
  String get restoChampCuisines => 'Cuisines';

  @override
  String get restoChampFraisLivraison => 'Frais de livraison';

  @override
  String get restoChampHoraires => 'Jours et horaires d\'ouverture';

  @override
  String get restoChampNom => 'Nom du restaurant';

  @override
  String get restoChampQuartier => 'Quartier';

  @override
  String get restoChampServices => 'Services proposés';

  @override
  String get restoEnregistre => 'Fiche du restaurant enregistrée.';

  @override
  String get restoFermeture => 'Fermeture';

  @override
  String restoFormulaireIncomplet(String champs) {
    return 'Il manque encore : $champs.';
  }

  @override
  String get restoInscrireAide =>
      'Présentez votre restaurant. L\'équipe le vérifie puis le rend visible aux clients de Dschang.';

  @override
  String get restoInscrireTitre => 'Inscrire mon restaurant';

  @override
  String get restoMonRestaurant => 'Mon restaurant';

  @override
  String get restoMonRestaurantAide => 'Photos, vidéo, cuisines, horaires et services';

  @override
  String get restoOuverture => 'Ouverture';

  @override
  String get actionChangerEmail => 'Changer d\'e-mail';

  @override
  String get actionContinuerGoogle => 'Continuer avec Google';

  @override
  String get actionModifierInformations => 'Modifier mes informations';

  @override
  String get actionRecevoirMonCode => 'Recevoir mon code';

  @override
  String get actionRenvoyerCode => 'Renvoyer le code';

  @override
  String get champCodeEmail => 'Code reçu par e-mail';

  @override
  String get champNumeroMobileMoney => 'Numéro Mobile Money';

  @override
  String get connexionMotDePasseAide => 'Réservé aux comptes qui ont un mot de passe, comme l\'administrateur.';

  @override
  String get connexionParEmail => 'Code par e-mail';

  @override
  String get connexionParMotDePasse => 'Mot de passe';

  @override
  String get connexionPremiereFoisEmail =>
      'Pas encore de compte avec cet e-mail ? Indiquez votre nom pour créer votre compte client.';

  @override
  String get erreurGoogle => 'La connexion Google a échoué. Réessayez ou utilisez un code par e-mail.';

  @override
  String get motDePasseChanger => 'Changer mon mot de passe';

  @override
  String get motDePasseActuel => 'Mot de passe actuel';

  @override
  String get motDePasseNouveau => 'Nouveau mot de passe';

  @override
  String get motDePasseConfirmation => 'Répéter le nouveau mot de passe';

  @override
  String get motDePasseAfficher => 'Afficher les mots de passe';

  @override
  String get motDePasseActuelRequis => 'Saisissez votre mot de passe actuel.';

  @override
  String get motDePasseDifferents => 'Les deux nouveaux mots de passe sont différents.';

  @override
  String get motDePasseChange => 'Mot de passe changé. Vos autres appareils sont déconnectés.';

  @override
  String get erreurMotDePasseIncorrect => 'Le mot de passe actuel est incorrect.';

  @override
  String motDePasseLongueur(int min) {
    return '$min caractères minimum';
  }

  @override
  String motDePasseTropCourt(int min) {
    return 'Le nouveau mot de passe doit avoir au moins $min caractères.';
  }

  @override
  String get erreurMotDePasseRequis => 'Ce compte se connecte uniquement avec son mot de passe.';

  @override
  String get googleNonConfigure =>
      'La connexion Google n\'est pas encore configurée sur cette version de l\'application.';

  @override
  String get inscriptionAdresseFacultative => 'Adresse ou repère (facultatif)';

  @override
  String get inscriptionEmailAide => 'Nous vous enverrons un code à 6 chiffres pour confirmer.';

  @override
  String get inscriptionFormulaireIncomplet => 'Complétez les champs obligatoires avant de continuer.';

  @override
  String get inscriptionGoogleCompleter => 'Complétez d\'abord les champs de votre rôle, puis continuez avec Google.';

  @override
  String get inscriptionQuartierFacultatif => 'Quartier (facultatif)';

  @override
  String get livreurChampCni => 'N° de carte d\'identité (CNI)';

  @override
  String get livreurChampImmatriculation => 'Immatriculation de la moto (facultatif)';

  @override
  String get livreurChampPermis => 'N° de permis de conduire (facultatif)';

  @override
  String get livreurChampUrgenceNom => 'Nom d\'un proche à prévenir';

  @override
  String get livreurChampUrgenceTel => 'Téléphone du proche';

  @override
  String get livreurChampZones => 'Quartiers où vous livrez';

  @override
  String get livreurErreurCni => 'Indiquez le numéro de votre carte d\'identité.';

  @override
  String get livreurErreurZones => 'Choisissez au moins un quartier.';

  @override
  String get livreurMomoAide => 'La plateforme y envoie vos gains.';

  @override
  String get livreurPaiementAide => 'Le numéro sur lequel vous voulez être payé.';

  @override
  String get livreurPhotoCni => 'Photo de la CNI';

  @override
  String get livreurPhotoProfil => 'Photo de vous';

  @override
  String get livreurPhotosAide =>
      'Votre photo aide les clients à vous reconnaître. La photo de la CNI n\'est visible que par l\'administrateur.';

  @override
  String get livreurSectionIdentite => 'Identité et véhicule';

  @override
  String get livreurSectionPaiement => 'Paiement';

  @override
  String get livreurSectionUrgence => 'En cas d\'urgence';

  @override
  String get operateurMtn => 'MTN Mobile Money';

  @override
  String get operateurOrange => 'Orange Money';

  @override
  String get ou => 'ou';

  @override
  String get photoAppareil => 'Prendre une photo';

  @override
  String get photoGalerie => 'Choisir dans la galerie';

  @override
  String get photoRetirer => 'Retirer la photo';

  @override
  String get restoFormulaireFormats => 'Vérifiez le format du WhatsApp, de l\'e-mail ou du numéro Mobile Money.';

  @override
  String get restoSectionPhotos => 'Photos';

  @override
  String get restoPhotosAide =>
      'Ajoutez votre logo et quelques photos de la salle ou des plats. La première photo sert de couverture.';

  @override
  String get restoLogo => 'Logo';

  @override
  String get restoPhotoCouverture => 'Couverture';

  @override
  String get restoAjouterPhoto => 'Ajouter une photo';

  @override
  String get restoSectionContact => 'Contact';

  @override
  String get restoChampWhatsapp => 'WhatsApp (facultatif)';

  @override
  String get restoChampEmail => 'E-mail du restaurant (facultatif)';

  @override
  String get restoSectionResponsable => 'Responsable';

  @override
  String get restoPriveAide => 'Visible seulement par vous et l\'administrateur.';

  @override
  String get restoChampResponsable => 'Nom du responsable';

  @override
  String get restoFonctionProprietaire => 'Propriétaire';

  @override
  String get restoFonctionGerant => 'Gérant';

  @override
  String get restoSectionPapiers => 'Papiers de l\'entreprise';

  @override
  String get restoPapiersAide =>
      'Facultatif, mais accélère la validation. Visible seulement par vous et l\'administrateur.';

  @override
  String get restoChampCni => 'N° de CNI (facultatif)';

  @override
  String get restoAideCni => 'Information sensible : écrivez NA si vous ne souhaitez pas la donner.';

  @override
  String get restoChampNiu => 'NIU, numéro d\'identifiant unique (facultatif)';

  @override
  String get restoAideNiu => 'Pas de NIU ? Écrivez NA ou laissez vide.';

  @override
  String adminNiu(String valeur) {
    return 'NIU : $valeur';
  }

  @override
  String get adminCniFournie => 'CNI : fournie';

  @override
  String get adminCniNa => 'CNI : NA';

  @override
  String get restoChampRccm => 'N° RCCM (registre du commerce)';

  @override
  String get restoAideRccm => 'Pas de registre du commerce ? Écrivez NA, l\'administrateur examinera votre dossier.';

  @override
  String adminRccm(String valeur) {
    return 'RCCM : $valeur';
  }

  @override
  String get adminRccmNa => 'RCCM : NA (pas de registre du commerce, à examiner)';

  @override
  String get adminRccmVide => 'RCCM : non renseigné';

  @override
  String get restoSectionEncaissement => 'Encaissement Mobile Money';

  @override
  String get restoEncaissementAide => 'Le compte sur lequel vous recevez l\'argent des commandes.';

  @override
  String get restoChampTitulaire => 'Nom du titulaire du compte';

  @override
  String get restoPhotoPlat => 'Photo du plat';

  @override
  String connexionCodeEmailEnvoye(String email) {
    return 'Code envoyé à $email. Il est valable 10 minutes.';
  }

  @override
  String photoAjouter(String libelle) {
    return 'Ajouter : $libelle';
  }

  @override
  String photoChanger(String libelle) {
    return 'Changer : $libelle';
  }

  @override
  String restoPhotoNumero(int numero) {
    return 'Photo $numero';
  }

  @override
  String get travaillerTitre => 'Demander à travailler avec un restaurant';

  @override
  String get travaillerAide =>
      'Choisissez un restaurant : le restaurateur reçoit votre demande et peut l\'accepter. Vous verrez alors ses courses.';

  @override
  String get travaillerAttenteValidation =>
      'Vous pourrez envoyer des demandes dès que votre profil sera validé par l\'équipe.';

  @override
  String get travaillerMessageFacultatif => 'Message au restaurateur (facultatif)';

  @override
  String get travaillerActionEnvoyer => 'Envoyer la demande';

  @override
  String get travaillerActionDemander => 'Demander';

  @override
  String get travaillerDemandeEnvoyee => 'Demande envoyée au restaurant.';

  @override
  String get travaillerStatutDemandee => 'Demande envoyée';

  @override
  String get travaillerStatutAcceptee => 'Partenaire';

  @override
  String get travaillerStatutRefusee => 'Refusée';

  @override
  String get travaillerStatutTerminee => 'Terminée';

  @override
  String travaillerDemandeTitre(String nom) {
    return 'Travailler avec $nom';
  }

  @override
  String get cuisineAjouter => 'Ajouter un type';

  @override
  String get cuisineAjouterTitre => 'Ajouter un type de cuisine';

  @override
  String get cuisineChampNom => 'Type de cuisine';

  @override
  String get cuisineChampExemple => 'Ex. : Sénégalaise';

  @override
  String get cuisineErreurNom => 'Écrivez un nom de 2 à 40 lettres, par exemple « Sénégalaise ».';

  @override
  String get erreurFichierTropLourd =>
      'Cette vidéo dépasse 20 Mo. Choisissez-en une plus courte, ou envoyez-la-vous sur WhatsApp pour l\'alléger.';

  @override
  String get erreurVideoInvalide =>
      'Ce format de vidéo n\'est pas pris en charge. Choisissez une vidéo MP4, MOV ou WebM.';

  @override
  String get erreurTropDeCuisines => 'Vous avez déjà ajouté 20 types de cuisine. Choisissez parmi ceux de la liste.';

  @override
  String get galerieFermer => 'Fermer';

  @override
  String get galeriePrecedent => 'Précédent';

  @override
  String get galerieSuivant => 'Suivant';

  @override
  String get photoMettreEnCouverture => 'Mettre en couverture';

  @override
  String get restoMaFiche => 'Ma fiche';

  @override
  String get restoMaFicheAide => 'Photos, vidéo et types de cuisine';

  @override
  String get videoSection => 'Vidéo (facultatif)';

  @override
  String get videoAide => 'Montrez la salle, la cuisine ou un plat. Les clients la lancent depuis votre fiche.';

  @override
  String get videoAjouter => 'Ajouter une vidéo';

  @override
  String get videoChanger => 'Changer la vidéo';

  @override
  String get videoRetirer => 'Retirer la vidéo';

  @override
  String get videoRegarder => 'Regarder la vidéo';

  @override
  String get videoFilmer => 'Filmer';

  @override
  String get videoLimite => '20 Mo au maximum, environ 10 secondes en HD';

  @override
  String get videoLecture => 'Lire';

  @override
  String get videoPause => 'Mettre en pause';

  @override
  String get videoIllisible => 'Impossible de lire la vidéo.';

  @override
  String videoEnvoi(int pourcent) {
    return 'Envoi de la vidéo : $pourcent %';
  }

  @override
  String galerieOuvrir(int numero, int total) {
    return 'Ouvrir la photo $numero sur $total';
  }

  @override
  String get notificationsToutLire => 'Tout marquer comme lu';

  @override
  String get notificationsAujourdhui => 'Aujourd\'hui';

  @override
  String get notificationsHier => 'Hier';

  @override
  String get notificationsPlusTot => 'Plus tôt';

  @override
  String get notificationsInstant => 'À l\'instant';

  @override
  String get notificationsVide => 'Aucune notification';

  @override
  String get notificationsVideAide => 'Vos commandes, réservations et annonces apparaîtront ici.';

  @override
  String get notificationsNonLue => 'Non lue';

  @override
  String get notificationsAlertesTitre => 'Être prévenu dans le navigateur';

  @override
  String get notificationsAlertesAide => 'Recevez une alerte même quand vous regardez un autre onglet.';

  @override
  String get notificationsAlertesActiver => 'Activer les alertes';

  @override
  String get notificationsAlertesActivees => 'Alertes activées sur ce navigateur.';

  @override
  String get notificationsAlertesRefusees =>
      'Les alertes sont bloquées pour ce site. Vous pouvez les autoriser dans les réglages du navigateur.';

  @override
  String notificationsNombre(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n notifications non lues',
      one: '1 notification non lue',
    );
    return '$_temp0';
  }

  @override
  String notificationsIlYA(int n) {
    return 'Il y a $n min';
  }

  @override
  String notificationsNouvelles(int n) {
    return '$n nouvelles notifications';
  }

  @override
  String get carteTitre => 'Restaurants proches';

  @override
  String get carteVoirCarte => 'Voir sur la carte';

  @override
  String get carteMaPosition => 'Ma position';

  @override
  String get carteAucunRestaurant => 'Aucun restaurant n\'a encore indiqué sa position sur la carte.';

  @override
  String get carteAideDistances => 'Touchez « Ma position » pour voir les distances.';

  @override
  String get carteHorsZone => 'Vous êtes loin de Dschang : la carte reste centrée sur la ville.';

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
  String get localisationDesactivee => 'La localisation est coupée. Activez-la dans les réglages du téléphone.';

  @override
  String get localisationRefusee => 'Sans votre autorisation, l\'app ne peut pas vous situer.';

  @override
  String get localisationBloquee => 'La localisation est bloquée pour l\'app. Autorisez-la dans les réglages.';

  @override
  String get localisationIndisponible =>
      'Position introuvable. Réessayez à l\'extérieur ou placez le repère à la main.';

  @override
  String get actionOuvrirReglages => 'Réglages';

  @override
  String get positionLivraison => 'Position sur la carte (facultatif)';

  @override
  String get positionLivraisonAide => 'Aide le livreur à vous trouver.';

  @override
  String get positionResto => 'Position sur la carte';

  @override
  String get positionRestoAide =>
      'Obligatoire. Placez le repère sur votre restaurant : les clients et les livreurs vous trouveront.';

  @override
  String get positionChoisie => 'Position enregistrée';

  @override
  String get positionPlacer => 'Placer';

  @override
  String get positionChoisirTitre => 'Placer le repère';

  @override
  String get positionChoisirAide => 'Déplacez la carte pour mettre le repère au bon endroit.';

  @override
  String get positionConfirmer => 'Confirmer cette position';

  @override
  String get horairesTitre => 'Horaires d\'ouverture';

  @override
  String get horairesAide => 'Obligatoire. Activez chaque jour où vous êtes ouvert, puis choisissez les heures.';

  @override
  String horairesToutPareil(String jour) {
    return 'Tous les jours comme $jour';
  }

  @override
  String get horairesLendemain => 'Le lendemain';

  @override
  String get horaires24h => 'Ouvert 24 h';

  @override
  String get horairesAjouterPause => 'Ajouter une pause';

  @override
  String get horairesRetirerPause => 'Retirer la pause';

  @override
  String get horairesConflit => 'Deux plages horaires du même jour se chevauchent.';

  @override
  String get positionHorsVille => 'Ce point est trop loin de Dschang. Placez le repère sur votre restaurant.';

  @override
  String restoBandeauIncomplet(String nom, String champs) {
    return 'La fiche de $nom est incomplète. À ajouter : $champs.';
  }

  @override
  String get actionRetirer => 'Retirer';

  @override
  String suiviLivreurSurCarte(String heure) {
    return 'Position du livreur à $heure';
  }

  @override
  String get suiviCodeRemise => 'Votre code de remise';

  @override
  String get suiviCodeRemiseAide => 'Donnez-le au livreur seulement quand vous avez reçu votre commande.';

  @override
  String get suiviCodeRemiseAttente => 'Chargement du code. Vérifiez votre connexion s\'il ne s\'affiche pas.';

  @override
  String get suiviLivreurAttente => 'La position du livreur s\'affichera ici dès qu\'il la partage.';

  @override
  String get repereVous => 'Vous';

  @override
  String get repereLivreur => 'Livreur';

  @override
  String get repereClient => 'Client';

  @override
  String get partageActif => 'Le client voit votre position pendant cette course, tant que l\'app reste ouverte.';

  @override
  String get partageInactif => 'Votre position n\'est pas partagée avec le client.';

  @override
  String get partageActiver => 'Partager';

  @override
  String get aideTitre => 'Aide';

  @override
  String get aideCompte => 'Compte et confidentialité';

  @override
  String get aideContact => 'Nous contacter';

  @override
  String get aideCommanderQ => 'Comment commander ?';

  @override
  String get aideCommanderR =>
      'Ouvrez un restaurant, ajoutez des plats au panier, puis choisissez la livraison, le retrait ou le service sur place, selon ce que le restaurant propose.';

  @override
  String get aidePayerQ => 'Comment payer ?';

  @override
  String get aidePayerR =>
      'Par MTN Mobile Money ou Orange Money : confirmez le paiement sur votre téléphone avec votre code secret. Ne donnez jamais ce code secret à personne. Vous pouvez aussi payer en espèces, une fois tous les 2 achats payés en ligne et reçus.';

  @override
  String get aideSuivreQ => 'Où en est ma commande ?';

  @override
  String get aideSuivreR =>
      'Ouvrez l\'onglet Commandes puis votre commande. Le suivi montre chaque étape et, quand le livreur la partage, sa position sur la carte.';

  @override
  String get aideCodeQ => 'À quoi sert le code de remise ?';

  @override
  String get aideCodeR =>
      'Ce code à 4 chiffres s\'affiche dans le suivi d\'une livraison. Donnez-le au livreur seulement quand vous avez votre commande : il confirme qu\'elle vous a bien été remise.';

  @override
  String get aideReserverQ => 'Comment réserver ou annuler une table ?';

  @override
  String get aideReserverR =>
      'Ouvrez la fiche d\'un restaurant qui accepte les réservations, puis choisissez la date, l\'heure, le nombre de personnes et le type de table. Vous payez la réservation par Mobile Money, puis le restaurant confirme. Pour annuler, ouvrez l\'onglet Réservations : la somme payée n\'est pas remboursée, sauf si c\'est le restaurant qui refuse ou annule.';

  @override
  String get aideProchesQ => 'Comment trouver un restaurant proche ?';

  @override
  String get aideProchesR =>
      'Touchez l\'icône de carte sur l\'accueil, puis « Ma position ». Les restaurants sont triés du plus proche au plus éloigné.';

  @override
  String get aideRestoValidationQ => 'Quand mon restaurant sera-t-il visible ?';

  @override
  String get aideRestoValidationR =>
      'Dès qu\'un administrateur l\'a validé. En attendant, vous pouvez déjà préparer votre carte et vos photos.';

  @override
  String get aideRestoCarteQ => 'Comment modifier ma carte ?';

  @override
  String get aideRestoCarteR =>
      'Dans l\'onglet Carte, ajoutez, modifiez ou supprimez un plat, avec son prix et sa photo.';

  @override
  String get aideRestoPositionQ => 'Comment apparaître sur la carte de la ville ?';

  @override
  String get aideRestoPositionR =>
      'Ouvrez la fiche de votre restaurant depuis votre profil et placez son repère à son emplacement exact.';

  @override
  String get aideRestoLivreurQ => 'Comment travailler avec un livreur ?';

  @override
  String get aideRestoLivreurR =>
      'Les demandes des livreurs arrivent dans l\'onglet Livreurs. Acceptez-les, puis confiez-leur vos commandes en livraison.';

  @override
  String get aideLivreurValidationQ => 'Quand puis-je commencer ?';

  @override
  String get aideLivreurValidationR =>
      'Dès qu\'un administrateur a validé votre dossier. Passez ensuite en ligne pour recevoir des courses.';

  @override
  String get aideLivreurRestaurantQ => 'Comment travailler avec un restaurant ?';

  @override
  String get aideLivreurRestaurantR =>
      'Depuis votre profil, envoyez une demande au restaurant de votre choix. Il l\'accepte ou la refuse.';

  @override
  String get aideLivreurPositionQ => 'Le client voit-il ma position ?';

  @override
  String get aideLivreurPositionR =>
      'Seulement si vous touchez « Partager » pendant une course, et tant que l\'app reste ouverte. La position est effacée à la fin de la course.';

  @override
  String get aideLivreurCodeQ => 'Comment confirmer une livraison ?';

  @override
  String get aideLivreurCodeR =>
      'Remettez la commande, demandez au client son code à 4 chiffres, puis saisissez-le dans la course. Le client le trouve dans le suivi de sa commande.';

  @override
  String get aideAdminValiderQ => 'Comment valider un restaurant ou un livreur ?';

  @override
  String get aideAdminValiderR =>
      'Ouvrez Restaurants, ou Comptes puis Livreurs, vérifiez le dossier, puis validez-le ou refusez-le avec un motif.';

  @override
  String get aideAdminRolesQ => 'Comment changer les rôles d\'un compte ?';

  @override
  String get aideAdminRolesR => 'Dans Comptes, cherchez la personne, puis touchez Rôles.';

  @override
  String get aideConnexionQ => 'Je n\'ai pas reçu mon code de connexion';

  @override
  String get aideConnexionR =>
      'Vérifiez l\'adresse saisie et le dossier des courriers indésirables, puis demandez un nouveau code. Un code reçu par e-mail est valable 10 minutes.';

  @override
  String get aideLangueQ => 'Comment changer la langue ?';

  @override
  String get aideLangueR => 'Dans votre profil, touchez FR ou EN.';

  @override
  String get aidePositionQ => 'Que faites-vous de ma position ?';

  @override
  String get aidePositionR =>
      'Elle sert à calculer les distances sur votre appareil. Elle n\'est envoyée que si vous l\'ajoutez à une adresse de livraison, si vous la partagez pendant une course ou si vous signalez un problème de remise.';

  @override
  String get aProposTitre => 'À propos de l\'application';

  @override
  String get aProposTexte =>
      'Dschang Saveurs réunit les restaurants de Dschang dans une seule application : commander, se faire livrer, retirer sur place ou réserver une table.';

  @override
  String get aProposRoles => 'Les restaurateurs y gèrent leur carte et leurs commandes, et les livreurs leurs courses.';

  @override
  String get aProposCarte => 'Carte : © contributeurs OpenStreetMap';

  @override
  String get aProposLicences => 'Licences des logiciels utilisés';

  @override
  String get creditsPhotosTitre => 'Photos d\'exemple : crédits';

  @override
  String get creditsPhotosTexte =>
      'Ces photos de Wikimedia Commons servent d\'exemples pour des restaurants et des plats. Elles montrent des plats ressemblants et ont été recadrées et réduites. Touchez une photo pour voir son auteur.';

  @override
  String get connexionCodeRempli => 'Le code a été rempli pour vous. Touchez le bouton pour continuer.';

  @override
  String get accesRapide => 'Accès rapide';

  @override
  String get accesRapideAide => 'Choisissez un espace à découvrir.';

  @override
  String aProposVersion(String version) {
    return 'Version $version';
  }

  @override
  String get reglesConditions => 'Conditions d\'utilisation';

  @override
  String get reglesConfidentialite => 'Politique de confidentialité';

  @override
  String reglesVersion(String date) {
    return 'Version du $date';
  }

  @override
  String get accordConditions =>
      'J\'accepte les conditions d\'utilisation et j\'ai lu la politique de confidentialité.';

  @override
  String get accordAge => 'J\'ai 18 ans ou plus, ou l\'accord de mon parent ou tuteur.';

  @override
  String get accordManquant => 'Cochez les deux cases pour créer votre compte.';

  @override
  String get accordTitreCreation => 'Avant de créer votre compte';

  @override
  String get accordTitre => 'Nos conditions d\'utilisation';

  @override
  String get accordTexte =>
      'Pour continuer, lisez et acceptez les conditions et la politique de confidentialité en vigueur.';

  @override
  String get accordAction => 'Accepter et continuer';

  @override
  String get erreurConditions => 'Acceptez les conditions d\'utilisation en vigueur pour continuer.';

  @override
  String get suppressionTitre => 'Supprimer mon compte';

  @override
  String get suppressionTexte =>
      'La suppression est définitive. Vous pourrez créer un nouveau compte plus tard, mais rien ne sera récupéré.';

  @override
  String get suppressionEfface => 'Ce qui est effacé';

  @override
  String get suppressionEffaceTexte =>
      'Votre nom, votre e-mail, votre téléphone, vos adresses, vos photos et papiers, vos notifications, vos commentaires et le texte de vos avis. Vos réservations à venir sont annulées. Si vous avez un restaurant, il disparaît de l\'application avec ses photos et ses papiers.';

  @override
  String get suppressionGarde => 'Ce qui est gardé, sans votre nom';

  @override
  String get suppressionGardeTexte =>
      'Le montant, la date et le quartier des commandes et des livraisons, la date et le nombre de personnes des réservations, les notes données, et le numéro de paiement masqué. Ces lignes servent à la comptabilité des restaurants.';

  @override
  String get suppressionConnexion =>
      'Connectez-vous, puis revenez sur cette page depuis votre profil pour supprimer votre compte.';

  @override
  String get suppressionAdmin =>
      'Un compte administrateur ne se supprime pas ici. Un autre administrateur doit d\'abord lui retirer ce rôle.';

  @override
  String get suppressionConfirmer => 'Supprimer définitivement votre compte ?';

  @override
  String get suppressionAction => 'Supprimer définitivement';

  @override
  String get suppressionFaite => 'Votre compte est supprimé.';

  @override
  String get erreurSuppressionEnCours =>
      'Une commande ou une livraison est encore en cours. Réessayez quand elle sera terminée.';

  @override
  String get reservationAutreDate => 'Autre date';

  @override
  String get reservationVosInfos => 'Vos coordonnées';

  @override
  String get reservationVosInfosAide =>
      'Le restaurant les utilise pour vous accueillir et vous appeler en cas de besoin.';

  @override
  String get reservationNom => 'Réservation au nom de';

  @override
  String get reservationCompleterInfos => 'Indiquez un nom et un numéro de téléphone valide.';

  @override
  String get reservationRapideAnniversaire => 'Anniversaire';

  @override
  String get reservationRapideBebe => 'Chaise bébé';

  @override
  String get reservationRapideTerrasse => 'En terrasse';

  @override
  String get reservationRapideAcces => 'Accès fauteuil roulant';

  @override
  String reservationTable(String table) {
    return 'Table : $table';
  }

  @override
  String reservationMessageResto(String message) {
    return 'Message du restaurant : $message';
  }

  @override
  String reservationAuNom(String nom) {
    return 'Au nom de $nom';
  }

  @override
  String get reservationVoirResto => 'Voir le restaurant';

  @override
  String restoReservationsBilan(int n, int personnes) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n réservations',
      one: '1 réservation',
      zero: 'Aucune réservation active',
    );
    String _temp1 = intl.Intl.pluralLogic(
      personnes,
      locale: localeName,
      other: '$personnes personnes',
      one: '1 personne',
      zero: '0 personne',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String restoReservationsAConfirmer(int n) {
    return '$n à confirmer';
  }

  @override
  String get restoPlacesPrises => 'Places prises par heure';

  @override
  String restoAppelerClient(String telephone) {
    return 'Appeler $telephone';
  }

  @override
  String get restoConfirmerReservation => 'Confirmer la réservation';

  @override
  String get restoRefuserReservation => 'Refuser la réservation';

  @override
  String get restoTableFacultatif => 'Table (facultatif)';

  @override
  String get restoTableExemple => 'ex. Table 4, terrasse';

  @override
  String get restoMessageFacultatif => 'Message au client (facultatif)';

  @override
  String get restoRefusComplet => 'Nous sommes complets à cette heure.';

  @override
  String get restoRefusFerme => 'Le restaurant est fermé ce jour-là.';

  @override
  String get restoRefusAutreHeure => 'Choisissez une autre heure, s\'il vous plaît.';

  @override
  String get restoPlacesErreur => 'Indiquez un nombre de places d\'au moins 1.';

  @override
  String get adminCreerCompte => 'Créer un compte';

  @override
  String get adminModifierCompte => 'Modifier le compte';

  @override
  String get adminSupprimerCompte => 'Supprimer le compte';

  @override
  String adminCompteCree(String nom) {
    return 'Compte de $nom créé.';
  }

  @override
  String get adminCompteModifie => 'Compte mis à jour.';

  @override
  String get adminCompteSupprime => 'Compte supprimé.';

  @override
  String get adminCompteNomRequis => 'Indiquez le nom de la personne.';

  @override
  String get adminCompteContactRequis => 'Indiquez un téléphone ou un e-mail : il sert à se connecter.';

  @override
  String get adminCompteAdminEmail => 'Un administrateur a besoin d\'un e-mail pour se connecter.';

  @override
  String get adminCompteAide =>
      'La personne se connecte avec un code reçu sur ce téléphone ou cet e-mail, puis accepte elle-même les conditions.';

  @override
  String get adminCompteAideAdmin => 'Un administrateur se connecte avec son e-mail et ce mot de passe.';

  @override
  String get adminCompteModifierAide =>
      'Changer le téléphone ou l\'e-mail déconnecte la personne : elle se reconnecte avec le nouveau contact.';

  @override
  String adminSupprimerTitre(String nom) {
    return 'Supprimer le compte de $nom ?';
  }

  @override
  String get adminSupprimerTexte =>
      'C\'est définitif. Le nom, les contacts, les adresses, les photos, les papiers, les commentaires et le texte des avis sont effacés, et les réservations à venir sont annulées. Les montants et les dates restent, sans nom, pour la comptabilité. Pour bloquer un compte sans rien effacer, suspendez-le.';

  @override
  String get adminSupprimerResto => 'Son restaurant disparaît aussi de l\'application, avec ses photos et ses papiers.';

  @override
  String get adminSupprimerAdmin => 'Retirez d\'abord le rôle administrateur de ce compte, puis supprimez-le.';

  @override
  String adminRembourseLigne(String montant, String commission) {
    return 'Remboursé aux clients : $montant. Commissions gardées sur ces commandes : $commission.';
  }

  @override
  String get ventesNet => 'Net pour le restaurant';

  @override
  String get ventesCommissions => 'Commissions de la plateforme';

  @override
  String get ventesDontRemboursees => 'dont commandes remboursées';

  @override
  String get ventesRembourse => 'Remboursé aux clients';

  @override
  String get ventesNetAide =>
      'Ventes terminées moins commissions : 7,5 % du prix des plats payés en ligne, rien sur les espèces. Si vous refusez ou annulez une commande payée, le client est remboursé en entier et la commission reste à votre charge. S\'il annule, vous ne payez rien.';

  @override
  String restoRefusPayee(String montant) {
    return 'Cette commande est déjà payée. Le client sera remboursé de $montant et la commission de la plateforme restera à votre charge.';
  }

  @override
  String suiviRemboursementEnCours(String montant) {
    return 'Remboursement de $montant en cours sur votre Mobile Money.';
  }

  @override
  String get suiviAnnuler => 'Annuler la commande';

  @override
  String get suiviAnnulerTitre => 'Annuler cette commande ?';

  @override
  String get suiviAnnulerTexte =>
      'C\'est gratuit tant que le restaurant ne l\'a pas acceptée. Si vous avez payé par Mobile Money, vous êtes remboursé en entier.';

  @override
  String get suiviGarder => 'Garder la commande';

  @override
  String get suiviAnnuleeMotif => 'Annulée par le client';

  @override
  String get erreurReservationNonPayable => 'Cette réservation ne peut plus être payée. Faites une nouvelle demande.';

  @override
  String get erreurTypeTable => 'Ce type de table n\'est plus proposé. Choisissez-en un autre.';

  @override
  String get reservationTypeTable => 'Type de table';

  @override
  String get reservationTypeTableAide => 'Le prix est le même quel que soit le nombre de personnes.';

  @override
  String reservationTypePlaces(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n places restantes',
      one: '1 place restante',
      zero: 'Complet',
    );
    return '$_temp0';
  }

  @override
  String reservationTypeCapacite(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n places', one: '1 place');
    return '$_temp0';
  }

  @override
  String reservationHeureFin(String heure) {
    return 'à $heure';
  }

  @override
  String get reservationChoisirType => 'Choisissez un type de table';

  @override
  String actionReserverPayer(String montant) {
    return 'Réserver et payer $montant';
  }

  @override
  String get reservationNonRemboursee =>
      'Si vous annulez, la réservation n\'est pas remboursée. Si le restaurant refuse ou annule, vous êtes remboursé en entier.';

  @override
  String get reservationPayerTitre => 'Payer la réservation';

  @override
  String reservationPayerAvant(String heure) {
    return 'À payer avant $heure, sinon la demande est annulée.';
  }

  @override
  String get reservationValiderTelephone => 'Validez le paiement sur votre téléphone';

  @override
  String get reservationValiderTelephoneAide => 'Entrez votre code Mobile Money quand l\'opérateur vous le demande.';

  @override
  String reservationResteAPayer(String heure) {
    return 'Votre table est gardée jusqu\'à $heure. Payez avant pour envoyer la demande au restaurant.';
  }

  @override
  String get reservationStatutAPayer => 'À payer';

  @override
  String reservationPayee(String montant) {
    return 'Payée : $montant';
  }

  @override
  String reservationRemboursee(String montant) {
    return 'Remboursée : $montant';
  }

  @override
  String reservationRemboursementEnCours(String montant) {
    return 'Remboursement en cours : $montant';
  }

  @override
  String reservationAnnulerSansRemboursement(String montant) {
    return 'Vous avez payé $montant. Cette somme ne sera pas remboursée si vous annulez.';
  }

  @override
  String get typesTableTitre => 'Vos types de table';

  @override
  String typesTableAide(int commission) {
    return 'Le client choisit un type et paie son prix une seule fois, quel que soit le nombre de personnes. La plateforme prend $commission FCFA par réservation, le reste est pour vous.';
  }

  @override
  String get typeTableNom => 'Nom';

  @override
  String get typeTableNomExemple => 'VIP, Terrasse…';

  @override
  String get typeTablePrix => 'Prix';

  @override
  String get typeTablePlaces => 'Places';

  @override
  String get typeTableAjouter => 'Ajouter un type de table';

  @override
  String get typeTableRetirer => 'Retirer ce type de table';

  @override
  String typeTableRecevez(String montant, String commission) {
    return 'Vous recevez $montant, la plateforme $commission.';
  }

  @override
  String typeTablePrixMin(int min) {
    return 'Le prix d\'une réservation est d\'au moins $min FCFA.';
  }

  @override
  String typeTablePrixMinCourt(int min) {
    return 'Au moins $min';
  }

  @override
  String get typeTableNomRequis => 'Donnez un nom à chaque type de table.';

  @override
  String get typeTableDoublon => 'Deux types de table portent le même nom.';

  @override
  String get tranchesTitre => 'Vos tranches horaires';

  @override
  String get tranchesAide => 'Les clients réservent seulement sur ces tranches.';

  @override
  String get tranchesVide => 'Sans tranche, les clients réservent pendant vos horaires d\'ouverture.';

  @override
  String get trancheAjouter => 'Ajouter une tranche';

  @override
  String get trancheRetirer => 'Retirer cette tranche';

  @override
  String get trancheDebut => 'De';

  @override
  String get trancheFin => 'À';

  @override
  String get trancheJourRequis => 'Choisissez au moins un jour pour chaque tranche.';

  @override
  String get trancheHeures => 'Une tranche doit finir à une autre heure que son début.';

  @override
  String trancheDoublon(String heure) {
    return 'Deux tranches du même jour commencent à $heure.';
  }

  @override
  String restoReservationPart(String montant, String net) {
    return '$montant, dont $net pour vous';
  }

  @override
  String restoRefusRembourse(String montant, String commission) {
    return 'Le client sera remboursé en entier ($montant). Les $commission de la plateforme restent à votre charge.';
  }

  @override
  String get restoAnnulerReservation => 'Annuler cette réservation';

  @override
  String get ventesReservations => 'Réservations payées';

  @override
  String get ventesReservationsPart => 'Part de la plateforme sur les réservations';

  @override
  String get ventesReservationsRembourse => 'Réservations remboursées aux clients';

  @override
  String get ventesReservationsNet => 'Net des réservations';

  @override
  String get ventesReservationsAide =>
      '200 FCFA reviennent à la plateforme sur chaque réservation payée, même si vous la refusez ou l\'annulez ensuite.';

  @override
  String get adminPartReservations => 'Part sur les réservations';

  @override
  String get bienvenuePlatsTitre => 'Une petite faim ?';

  @override
  String get bienvenuePlatsTexte => 'Achu sauce jaune, ndolé, grillades : commandez dans les restaurants de Dschang.';

  @override
  String get bienvenueLivraisonTitre => 'Suivez votre livreur';

  @override
  String get bienvenueLivraisonTexte => 'Regardez sa position sur la carte, du restaurant jusqu\'à votre porte.';

  @override
  String get bienvenueTableTitre => 'Réservez votre table';

  @override
  String get bienvenueTableTexte =>
      'Choisissez la date, l\'heure et le nombre de places. Le restaurant vous répond dans l\'app.';

  @override
  String get bienvenuePaiementTitre => 'Payez comme vous voulez';

  @override
  String get bienvenuePaiementTexte =>
      'Par MTN MoMo ou Orange Money. En espèces aussi, une fois tous les 2 achats en ligne.';

  @override
  String bienvenueEtape(int numero, int total) {
    return 'Écran $numero sur $total';
  }

  @override
  String get actionSuivant => 'Suivant';

  @override
  String get actionPasser => 'Passer';

  @override
  String get actionJaiUnCompte => 'J\'ai déjà un compte';

  @override
  String get erreurEspecesRefusees =>
      'Le paiement en espèces n\'est plus possible sur ce compte après 2 livraisons non remises. Choisissez Mobile Money.';

  @override
  String get erreurClientBloque =>
      'Ce compte ne peut plus commander après 3 livraisons non remises. Si c\'est une erreur, contestez depuis le suivi d\'une de ces commandes.';

  @override
  String get erreurTropLoinDuClient =>
      'Vous êtes trop loin de l\'adresse du client. Rapprochez-vous à moins de 200 m, puis réessayez.';

  @override
  String get erreurProblemeDejaSignale => 'Vous avez déjà signalé ce problème. Attendez la fin du délai.';

  @override
  String get erreurReclamationExistante => 'Vous avez déjà envoyé une réclamation pour cette commande.';

  @override
  String get erreurReclamationImpossible =>
      'Cette commande ne peut pas faire l\'objet d\'une réclamation. Le délai est de 7 jours après la livraison.';

  @override
  String get problemeSignaler => 'Le client ne donne pas le code';

  @override
  String get problemeTitre => 'Quel est le problème ?';

  @override
  String get problemeAbsent => 'Le client est absent';

  @override
  String get problemeAbsentAide => 'Le client est prévenu et a 10 minutes pour se montrer.';

  @override
  String get problemeCodeRefuse => 'Il refuse de donner le code';

  @override
  String get problemeCodeRefuseAide => 'Gardez le repas. Le client est prévenu et a 10 minutes pour donner son code.';

  @override
  String get problemeRepasPris => 'Il a pris le repas sans donner le code';

  @override
  String get problemeRepasPrisAide => 'La course se termine tout de suite.';

  @override
  String get problemePhoto => 'Photo du lieu';

  @override
  String get problemePreuves =>
      'Prenez une photo du lieu. Votre position est vérifiée au moment de l\'envoi. Seuls vous et l\'administrateur voyez la photo.';

  @override
  String problemeEspecesRecues(String montant) {
    return 'Le client m\'a payé $montant en espèces';
  }

  @override
  String get problemeEnvoyer => 'Envoyer le signalement';

  @override
  String problemeAttente(String temps) {
    return 'Attendez encore $temps';
  }

  @override
  String get problemeAttenteAide =>
      'Le client a été prévenu. S\'il donne son code, saisissez-le ci-dessous. Sinon la course se ferme seule et votre gain est compté.';

  @override
  String get problemeCloture => 'Fermeture de la course…';

  @override
  String get problemeCodeBloque =>
      'Code bloqué après 5 essais. Demandez au restaurant de le débloquer, ou signalez un problème.';

  @override
  String get nonRemiseTitre => 'Livraison non remise';

  @override
  String nonRemiseGain(String montant) {
    return 'Votre gain de $montant est compté.';
  }

  @override
  String get nonRemiseRapporter => 'Rapportez le repas au restaurant.';

  @override
  String get nonRemiseContestee => 'L\'administrateur a donné raison au client pour cette course.';

  @override
  String get nonRemiseCourt => 'Non remise';

  @override
  String get suiviNonRemise => 'Commande non remise';

  @override
  String get suiviNonRemiseAbsent => 'Le livreur est venu, mais ne vous a pas trouvé.';

  @override
  String get suiviNonRemiseCode => 'Le livreur est venu, mais n\'a pas reçu votre code de remise.';

  @override
  String get suiviNonRemisePris => 'Le livreur indique que vous avez gardé le repas sans donner votre code.';

  @override
  String get suiviNonRemiseRegle =>
      'Après 2 livraisons non remises, vous ne pouvez plus payer en espèces. Après 3, vous ne pouvez plus commander.';

  @override
  String get suiviNonRemiseAnnulee =>
      'L\'administrateur vous a donné raison : cette livraison ne compte pas contre vous.';

  @override
  String get suiviAttenteTitre => 'Votre livreur vous attend';

  @override
  String suiviAttenteAbsent(String heure) {
    return 'Il ne vous trouve pas. Rejoignez-le et donnez-lui votre code avant $heure, sinon la commande sera notée non remise.';
  }

  @override
  String suiviAttenteCode(String heure) {
    return 'Donnez-lui votre code quand vous recevez le repas, avant $heure. Sinon la commande sera notée non remise.';
  }

  @override
  String get reclamationOuvrir => 'Signaler un problème';

  @override
  String get reclamationContester => 'Contester';

  @override
  String get reclamationTitre => 'Que s\'est-il passé ?';

  @override
  String get reclamationAide =>
      'Un administrateur lira votre message et vous répondra ici. Une seule réclamation est possible par commande.';

  @override
  String get reclamationNonRecue => 'Je n\'ai rien reçu';

  @override
  String get reclamationIncomplete => 'Il manque des plats';

  @override
  String get reclamationMauvaisEtat => 'Repas abîmé ou mauvais';

  @override
  String get reclamationInjuste => 'Le signalement est faux';

  @override
  String get reclamationAutre => 'Autre';

  @override
  String get reclamationDescription => 'Expliquez en quelques mots';

  @override
  String get reclamationDescriptionRequise => 'Expliquez le problème pour l\'envoyer.';

  @override
  String get reclamationPhoto => 'Photo (facultatif)';

  @override
  String get reclamationEnvoyer => 'Envoyer la réclamation';

  @override
  String get reclamationOuverte => 'Réclamation envoyée';

  @override
  String get reclamationOuverteAide => 'Un administrateur va l\'examiner. Sa réponse s\'affichera ici.';

  @override
  String get reclamationAcceptee => 'Réclamation acceptée';

  @override
  String get reclamationRefusee => 'Réclamation refusée';

  @override
  String get reclamationRemboursee => 'Votre paiement Mobile Money est remboursé.';

  @override
  String get codeBloqueTitre => 'Code de remise bloqué';

  @override
  String get codeBloqueAide => 'Le livreur a saisi 5 codes faux. Appelez-le avant de débloquer.';

  @override
  String get codeDebloquer => 'Débloquer le code';

  @override
  String get codeDebloque => 'Code débloqué : le livreur a de nouveau 5 essais.';

  @override
  String restoCourseAttente(String heure) {
    return 'attend le client jusqu\'à $heure';
  }

  @override
  String get paieTitre => 'Gains des livreurs';

  @override
  String get paieAVerser => 'Gains de vos livreurs';

  @override
  String get paieAide => 'La plateforme les paie, vous n\'avez rien à verser.';

  @override
  String get paieSemaineEnCours => 'Semaine en cours';

  @override
  String get paieSemainePrecedente => 'Semaine précédente';

  @override
  String get paieSemaineSuivante => 'Semaine suivante';

  @override
  String get paieVide => 'Aucune course cette semaine';

  @override
  String get paieVideAide => 'Les courses terminées par vos livreurs apparaîtront ici.';

  @override
  String paieDontNonRemises(String nombre) {
    return 'dont $nombre non remise(s)';
  }

  @override
  String livreurASurveiller(String nombre) {
    return 'À surveiller : $nombre courses non remises en 30 jours';
  }

  @override
  String get adminReclamations => 'Réclamations';

  @override
  String adminReclamationsATraiter(int nombre) {
    String _temp0 = intl.Intl.pluralLogic(
      nombre,
      locale: localeName,
      other: '$nombre réclamations à trancher',
      one: '1 réclamation à trancher',
    );
    return '$_temp0';
  }

  @override
  String get adminReclamationsOuvertes => 'À trancher';

  @override
  String get adminReclamationsVide => 'Aucune réclamation';

  @override
  String get adminReclamationsVideAide => 'Les problèmes signalés par les clients apparaîtront ici.';

  @override
  String get adminReclamationLivreur => 'Version du livreur';

  @override
  String get adminReclamationRemise => 'Code du client saisi : remise confirmée';

  @override
  String adminReclamationDistance(String metres) {
    return 'à $metres m de l\'adresse';
  }

  @override
  String get adminReclamationSansDistance => 'adresse non placée sur la carte';

  @override
  String adminReclamationClient(String nombre) {
    return 'Client : $nombre livraison(s) non remise(s)';
  }

  @override
  String adminReclamationAntecedents(String nom, String nombre) {
    return '$nom : $nombre non remise(s) en 30 jours';
  }

  @override
  String get adminReclamationAccepter => 'Donner raison';

  @override
  String get adminReclamationRefuser => 'Refuser';

  @override
  String get adminReclamationReponse => 'Réponse au client (facultatif)';

  @override
  String adminReclamationRembourser(String montant) {
    return 'Rembourser $montant par Mobile Money';
  }

  @override
  String get adminReclamationEspeces => 'Commande en espèces : l\'application ne peut pas rembourser.';

  @override
  String get adminReclamationRetirerGain => 'Retirer le gain du livreur, s\'il n\'est pas encore versé';

  @override
  String get adminReclamationEnCours =>
      'La livraison est encore en cours. Vous pourrez trancher quand elle sera terminée.';

  @override
  String get photoIndisponible => 'Photo indisponible';

  @override
  String get photoLivreur => 'Photo du livreur';

  @override
  String get photoClient => 'Photo du client';

  @override
  String get aideNonRemiseQ => 'Que se passe-t-il si je ne donne pas le code ?';

  @override
  String get aideNonRemiseR =>
      'Le livreur peut signaler le problème avec une photo et sa position. Vous avez alors 10 minutes pour donner le code. Sinon la commande est notée non remise. Après 2 cas, plus de paiement en espèces ; après 3, plus de commande. En cas d\'erreur, contestez depuis le suivi.';

  @override
  String get aideLivreurProblemeQ => 'Et si le client est absent ou refuse le code ?';

  @override
  String get aideLivreurProblemeR =>
      'Dans la course, touchez « Le client ne donne pas le code », près de son adresse, et prenez une photo. Après 10 minutes sans code, la course se ferme seule et votre gain est compté. Rapportez le repas au restaurant.';

  @override
  String get aideRestoPaieQ => 'Qui paie mes livreurs ?';

  @override
  String get aideRestoPaieR =>
      'La plateforme. Vous choisissez le montant de la livraison dans votre fiche, et le livreur le reçoit en entier. Si le client paie en espèces, le livreur garde ce montant et vous remet le reste. Dans Livreurs, « Gains des livreurs » montre les sommes semaine par semaine.';

  @override
  String get aideAdminReclamationQ => 'Comment trancher une réclamation ?';

  @override
  String get aideAdminReclamationR =>
      'Depuis le tableau de bord, ouvrez Réclamations. Comparez les deux versions, puis donnez raison au client ou refusez. Rien n\'est bloqué en attendant votre décision.';

  @override
  String get offreGain => 'Vous gagnez';

  @override
  String get offreGainMomo => 'Envoyé sur votre compte Mobile Money dès que la livraison est confirmée.';

  @override
  String offreGainEspeces(String total, String gain, String reste) {
    return 'Le client paie $total en espèces. Vous gardez $gain et remettez $reste au restaurant.';
  }

  @override
  String get offreContenu => 'La commande';

  @override
  String get offreItineraire => 'Voir l\'itinéraire';

  @override
  String offreDistance(String distance) {
    return '$distance à vol d\'oiseau';
  }

  @override
  String get offreSansPosition => 'Le client n\'a pas placé son adresse sur la carte.';

  @override
  String get offreItineraireErreur => 'Impossible d\'ouvrir l\'itinéraire.';

  @override
  String gainEspeces(String montant) {
    return '$montant gardés sur les espèces';
  }

  @override
  String gainVerse(String montant) {
    return '$montant envoyés sur votre compte Mobile Money';
  }

  @override
  String gainEnCours(String montant) {
    return 'Envoi de $montant en cours vers votre compte Mobile Money';
  }

  @override
  String gainBloque(String montant) {
    return '$montant en attente : vérifiez votre numéro Mobile Money dans votre profil';
  }

  @override
  String gainRetenu(String montant) {
    return '$montant envoyés 7 jours après la course, si le client ne réclame pas';
  }

  @override
  String get gainAnnule => 'Gain retiré par l\'administrateur';

  @override
  String get gainsVerse => 'Reçu par Mobile Money';

  @override
  String get gainsEnAttente => 'Encore à recevoir';

  @override
  String get gainsARemettre => 'Espèces à remettre aux restaurants';

  @override
  String get momoManquant => 'Ajoutez votre numéro Mobile Money pour recevoir vos gains.';

  @override
  String get momoAjouter => 'Ajouter mon numéro';

  @override
  String get momoTitre => 'Compte où recevoir vos gains';

  @override
  String get momoEnregistre => 'Numéro enregistré.';

  @override
  String paieARemettre(String montant) {
    return 'Espèces à vous remettre : $montant';
  }

  @override
  String get restoFraisAide =>
      'Ce montant est payé en entier au livreur. Plus il est attractif, plus vite vous trouvez un livreur.';

  @override
  String restoCourseGain(String montant) {
    return 'Le livreur gagne $montant, payé par la plateforme.';
  }

  @override
  String get aideLivreurGainQ => 'Comment suis-je payé ?';

  @override
  String get aideLivreurGainR =>
      'Vous voyez le montant avant d\'accepter. Si le client a payé par Mobile Money, la plateforme l\'envoie sur votre compte dès que vous saisissez son code. S\'il paie en espèces, vous gardez votre gain et remettez le reste au restaurant.';

  @override
  String especesManquants(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Encore $n achats payés en ligne et reçus pour pouvoir payer en espèces.',
      one: 'Encore 1 achat payé en ligne et reçu pour pouvoir payer en espèces.',
    );
    return '$_temp0';
  }

  @override
  String especesRegle(int n) {
    return 'Possible une fois tous les $n achats en ligne.';
  }

  @override
  String get especesUnRestaurant => 'En espèces, commandez dans un seul restaurant à la fois.';

  @override
  String bonTitre(String montant) {
    return 'Bon de $montant';
  }

  @override
  String bonAide(String restaurant, String date) {
    return 'Offert après le retard de $restaurant. Il est déduit de votre prochaine commande payée par Mobile Money, jusqu\'au $date.';
  }

  @override
  String get panierBon => 'Bon de retard';

  @override
  String panierBonMomo(String montant) {
    return 'Payez par Mobile Money pour utiliser votre bon de $montant.';
  }

  @override
  String get ponctualiteTitre => 'Ma ponctualité';

  @override
  String ponctualiteAvancement(int fait, int objectif) {
    return '$fait livraisons à l\'heure sur $objectif';
  }

  @override
  String ponctualitePrime(String montant) {
    return 'Prime de $montant à la fin, versée sur votre Mobile Money.';
  }

  @override
  String get ponctualiteRegle =>
      'L\'attente au restaurant ne compte jamais contre vous. Un retard ne retire rien de vos gains. Un grand retard de votre fait donne un avertissement.';

  @override
  String get avertissementsTitre => 'Avertissements';

  @override
  String get avertissementsVide => 'Aucun avertissement. Continuez comme ça !';

  @override
  String avertissementsEnCours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n avertissements en cours.',
      one: '1 avertissement en cours.',
    );
    return '$_temp0';
  }

  @override
  String avertissementLimite(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Vous êtes limité à $n courses par jour.',
      one: 'Vous êtes limité à 1 course par jour.',
    );
    return '$_temp0';
  }

  @override
  String avertissementSeuil(int n) {
    return 'À $n, votre profil est suspendu.';
  }

  @override
  String avertissementRetard(int minutes) {
    return '$minutes min de retard';
  }

  @override
  String get avertissementActif => 'En cours';

  @override
  String get avertissementConteste => 'Raison envoyée';

  @override
  String get avertissementAnnule => 'Annulé';

  @override
  String get avertissementSolde => 'Terminé';

  @override
  String get avertissementExpliquer => 'Donner une raison';

  @override
  String get excuseTitre => 'Que s\'est-il passé ?';

  @override
  String get excuseAide =>
      'L\'avertissement ne compte plus en attendant la réponse de l\'administrateur. Vous pouvez répondre une seule fois.';

  @override
  String get excusePluie => 'Pluie';

  @override
  String get excusePanne => 'Panne';

  @override
  String get excuseAccident => 'Accident';

  @override
  String get excuseClient => 'Client difficile à joindre';

  @override
  String get excuseAutre => 'Autre raison';

  @override
  String get excuseDescription => 'Détails';

  @override
  String get excuseDescriptionRequise => 'Expliquez la raison en quelques mots.';

  @override
  String get excuseEnvoyer => 'Envoyer la raison';

  @override
  String get excuseEnvoyee => 'Raison envoyée à l\'administrateur.';

  @override
  String get primesTitre => 'Mes primes';

  @override
  String get primeEnCours => 'Envoi en cours';

  @override
  String get primeBloquee => 'Vérifiez votre numéro Mobile Money';

  @override
  String get primeVersee => 'Payée';

  @override
  String livreurAvertissements(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n grands retards récents',
      one: '1 grand retard récent',
    );
    return '$_temp0';
  }

  @override
  String livreurCoursesLimitees(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n courses par jour au plus',
      one: '1 course par jour au plus',
    );
    return '$_temp0';
  }

  @override
  String get adminAvertissements => 'Retards des livreurs';

  @override
  String get adminAvertissementsAExaminer => 'À examiner';

  @override
  String get adminAvertissementsTous => 'Tous';

  @override
  String get adminAvertissementsVide => 'Rien à examiner';

  @override
  String get adminAvertissementsVideAide =>
      'Les raisons données par les livreurs après un grand retard apparaîtront ici.';

  @override
  String adminAvertissementsATraiter(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n retards à examiner',
      one: '1 retard à examiner',
    );
    return '$_temp0';
  }

  @override
  String get adminAvertissementMaintenir => 'Refuser';

  @override
  String get adminAvertissementAnnuler => 'Accepter';

  @override
  String get ventesBons => 'Bons de retard à votre charge';

  @override
  String get ventesBonsAide =>
      'Un bon est offert au client après un grand retard dû surtout à la préparation. Il est déduit ici quand le client l\'utilise.';

  @override
  String get adminBonsPlateforme => 'Bons de retard payés par la plateforme';

  @override
  String get adminBonsRestaurants => 'Bons de retard payés par les restaurants';

  @override
  String get erreurBonInvalide => 'Ce bon ne peut plus être utilisé. Validez à nouveau la commande.';

  @override
  String get erreurAvertissementFerme => 'Cet avertissement a déjà été traité.';

  @override
  String get erreurLivreurLimite =>
      'Ce livreur a atteint son nombre de courses du jour, à cause de retards répétés. Choisissez-en un autre.';

  @override
  String get erreurPropreRestaurant => 'Vous ne pouvez pas noter ni commenter votre propre restaurant.';

  @override
  String get erreurCourseNonTerminee => 'Vous pourrez noter le livreur une fois la livraison terminée.';

  @override
  String get avisTitre => 'Avis et commentaires';

  @override
  String get avisNotes => 'Notes';

  @override
  String get avisCommentaires => 'Commentaires';

  @override
  String get avisNoter => 'Noter ce restaurant';

  @override
  String get avisModifierNote => 'Modifier ma note';

  @override
  String avisNoterTitre(String nom) {
    return 'Votre note pour $nom';
  }

  @override
  String get avisNoterAide => 'Votre prénom et votre note sont visibles par tous.';

  @override
  String get avisCommentaireFacultatif => 'Votre avis (facultatif)';

  @override
  String get avisEnvoyer => 'Publier';

  @override
  String get avisMerci => 'Merci, votre note est publiée.';

  @override
  String get avisVide => 'Aucune note pour le moment';

  @override
  String get avisVideAide => 'Les clients peuvent noter après une commande.';

  @override
  String get avisVotreNote => 'Votre note';

  @override
  String get avisRetire => 'Votre avis a été retiré par un administrateur.';

  @override
  String get avisReponseDe => 'Réponse du restaurant';

  @override
  String get avisEtoile1 => 'Très mauvais';

  @override
  String get avisEtoile2 => 'Mauvais';

  @override
  String get avisEtoile3 => 'Correct';

  @override
  String get avisEtoile4 => 'Bien';

  @override
  String get avisEtoile5 => 'Excellent';

  @override
  String avisEtoiles(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n étoiles sur 5', one: '1 étoile sur 5');
    return '$_temp0';
  }

  @override
  String get avisSuiviTitre => 'Comment était votre commande ?';

  @override
  String avisSuiviAide(String nom) {
    return 'Donnez une note à $nom.';
  }

  @override
  String get avisSuiviCommenter => 'Laisser un commentaire sur';

  @override
  String get avisLaLivraison => 'La livraison';

  @override
  String get commentaireTous => 'Tous';

  @override
  String get commentairePlats => 'Plats';

  @override
  String get commentaireLivraison => 'Livraison';

  @override
  String get commentaireEcrire => 'Écrire un commentaire…';

  @override
  String commentaireSur(String sujet) {
    return 'Commenter : $sujet';
  }

  @override
  String get commentaireTexte => 'Votre commentaire';

  @override
  String get commentaireAide =>
      'Restez poli et parlez de ce que vous avez vécu. N\'écrivez pas de numéro de téléphone.';

  @override
  String get commentairePublie => 'Commentaire publié.';

  @override
  String get commentaireCommanderPlat => 'Vous pourrez commenter ce plat après l\'avoir commandé.';

  @override
  String get commentaireRecevoirLivraison =>
      'Vous pourrez commenter la livraison après en avoir reçu une de ce restaurant.';

  @override
  String get commentaireOuvrirPlat => 'Pour commenter un plat, ouvrez-le depuis la carte du restaurant.';

  @override
  String get commentaireVide => 'Aucun commentaire pour le moment.';

  @override
  String get commentaireRestaurant => 'Restaurant';

  @override
  String get commentaireModifie => 'modifié';

  @override
  String get commentaireJaime => 'J\'aime';

  @override
  String commentaireNombreJaime(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n personnes aiment', one: '1 personne aime');
    return '$_temp0';
  }

  @override
  String get commentaireRepondre => 'Répondre';

  @override
  String commentaireRepondreA(String nom) {
    return 'Répondre à $nom';
  }

  @override
  String commentaireVoirReponses(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Voir $n autres réponses',
      one: 'Voir 1 autre réponse',
    );
    return '$_temp0';
  }

  @override
  String get commentaireModifier => 'Modifier le commentaire';

  @override
  String get commentaireSupprimer => 'Supprimer';

  @override
  String get commentaireSupprimerTitre => 'Supprimer ce commentaire ?';

  @override
  String get commentaireSupprimerAide => 'Ses réponses disparaissent aussi.';

  @override
  String get commentaireOptions => 'Options du commentaire';

  @override
  String get commentaireAnonyme => 'Utilisateur';

  @override
  String get signalerAction => 'Signaler';

  @override
  String get signalerTitre => 'Pourquoi signaler ce contenu ?';

  @override
  String get signalerAide =>
      'Un administrateur l\'examine et peut le supprimer. L\'auteur ne sait pas qui l\'a signalé.';

  @override
  String get signalerInsulte => 'Insulte ou menace';

  @override
  String get signalerMensonge => 'C\'est faux';

  @override
  String get signalerPublicite => 'Publicité ou arnaque';

  @override
  String get signalerDonnee => 'Donnée personnelle';

  @override
  String get signalerAutre => 'Autre';

  @override
  String get signalerMerci => 'Merci. Un administrateur va l\'examiner.';

  @override
  String get noteLivreurANoter => 'Livraisons à noter';

  @override
  String get noteLivreurNoter => 'Noter';

  @override
  String noteLivreurTitre(String nom) {
    return 'Votre note pour $nom';
  }

  @override
  String get noteLivreurAide =>
      'Le livreur voit votre note et votre explication. Les autres restaurants voient seulement sa moyenne.';

  @override
  String get noteLivreurExplication => 'Explication';

  @override
  String get noteLivreurExplicationRequise => 'Expliquez pourquoi vous donnez moins de 3 étoiles.';

  @override
  String get noteLivreurEnregistree => 'Note enregistrée.';

  @override
  String get noteLivreurPonctuel => 'Ponctuel';

  @override
  String get noteLivreurSoigneux => 'Soigneux';

  @override
  String get noteLivreurPoli => 'Poli';

  @override
  String get noteLivreurRetard => 'En retard';

  @override
  String get noteLivreurAbime => 'Repas abîmé';

  @override
  String get noteLivreurImpoli => 'Impoli';

  @override
  String get mesNotesTitre => 'Mes notes';

  @override
  String mesNotesAide(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n notes reçues',
      one: '1 note reçue',
      zero: 'Aucune note pour le moment',
    );
    return '$_temp0';
  }

  @override
  String get mesNotesVide => 'Aucune note pour le moment';

  @override
  String get mesNotesVideAide => 'Les restaurants peuvent vous noter après chaque livraison.';

  @override
  String get mesNotesContester => 'Contester';

  @override
  String get mesNotesContesterTitre => 'Pourquoi contester cette note ?';

  @override
  String get mesNotesContesterAide =>
      'Un administrateur l\'examine. S\'il vous donne raison, elle ne compte plus dans votre moyenne.';

  @override
  String get moderationSignales => 'Signalés';

  @override
  String get moderationLivreurs => 'Livreurs';

  @override
  String get moderationSupprimer => 'Supprimer';

  @override
  String get moderationSupprimerTitre => 'Supprimer ce contenu ?';

  @override
  String get moderationSupprimerAide =>
      'Il disparaît de l\'application et son auteur reçoit le motif. Vous pourrez le remettre en ligne.';

  @override
  String get moderationGarder => 'Garder';

  @override
  String get moderationRemettre => 'Remettre en ligne';

  @override
  String get moderationSupprime => 'Supprimé';

  @override
  String moderationSignalePar(int n, String motifs) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Signalé $n fois', one: 'Signalé 1 fois');
    return '$_temp0 : $motifs';
  }

  @override
  String get moderationVide => 'Rien à examiner';

  @override
  String get moderationVideAide => 'Les avis, commentaires et notes signalés arrivent ici.';

  @override
  String get moderationListeVide => 'Rien dans cette liste.';

  @override
  String moderationASupprimer(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n contenus signalés',
      one: '1 contenu signalé',
    );
    return '$_temp0';
  }

  @override
  String moderationNoteDe(String restaurant, String livreur) {
    return '$restaurant note $livreur';
  }

  @override
  String get aideClientAvisQ => 'Comment noter un restaurant ou commenter un plat ?';

  @override
  String get aideClientAvisR =>
      'Après une commande livrée ou servie, ouvrez son suivi : donnez de 1 à 5 étoiles et commentez un plat ou la livraison. Un contenu choquant ? Touchez les trois points, puis Signaler.';
}
