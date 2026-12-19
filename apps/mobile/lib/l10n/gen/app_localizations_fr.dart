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
  String get modeDemo => 'Mode démo (données simulées)';

  @override
  String get modeDemoAide => 'Choisissez un rôle pour parcourir l\'application sans serveur.';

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
  String espaceEnPreparation(String role) {
    return 'Espace $role';
  }

  @override
  String get espaceEnPreparationAide => 'Ces écrans arrivent dès que leur maquette est validée.';

  @override
  String get actionReessayer => 'Réessayer';

  @override
  String montantXaf(String montant) {
    return '$montant FCFA';
  }

  @override
  String get erreurReseau => 'Pas de connexion. Vérifiez votre réseau puis réessayez.';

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
  String get erreurPaiementEchoue => 'Le paiement a échoué. Réessayez ou payez en espèces.';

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
  String actionReserverPour(String jour, String heure) {
    return 'Réserver pour $jour à $heure';
  }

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
  String get filtreLivraison => 'Livraison';

  @override
  String get filtreQuartier => 'Quartier';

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
  String get panierNouveauTitre => 'Nouveau panier ?';

  @override
  String panierNouveauTexte(String ancien, String nouveau) {
    return 'Votre panier contient des plats de $ancien. Les retirer pour commander chez $nouveau ?';
  }

  @override
  String get panierNouveauConfirmer => 'Nouveau panier';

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
  String suiviArriveeVers(String heure) {
    return 'Arrivée vers $heure';
  }

  @override
  String suiviPreteVers(String heure) {
    return 'Prête vers $heure';
  }

  @override
  String suiviNumero(String numero) {
    return 'Commande $numero';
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
  String get suiviPaiementRembourse => 'Paiement remboursé.';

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
  String reservationPlacesRestantes(int n, String heure) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n places restantes à $heure',
      one: '1 place restante à $heure',
    );
    return '$_temp0';
  }

  @override
  String get reservationChoisirHeure => 'Choisissez une heure';

  @override
  String get reservationGratuit => 'Gratuit · le restaurant confirme votre table';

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
  String get erreurCommandeRequise => 'Vous pourrez noter ce restaurant après une commande livrée ou servie.';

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
  String get profilModeDemoAide =>
      'Les restaurants, les commandes, les réservations et le paiement Mobile Money sont simulés sur ce téléphone. Rien n\'est envoyé à un serveur et aucun argent n\'est débité. Les données s\'effacent quand l\'app est fermée.';

  @override
  String get profilTelephone => 'Téléphone';
}
