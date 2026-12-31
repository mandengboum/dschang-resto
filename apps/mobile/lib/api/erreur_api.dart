import '../l10n/gen/app_localizations.dart';

/// Erreur renvoyée par la passerelle au format `{code, message}`.
/// L'app n'affiche jamais `message` brut : le texte est choisi à partir de [code].
class ErreurApi implements Exception {
  const ErreurApi(this.code, {this.statutHttp, this.message, this.details});

  /// Code renvoyé par le serveur, ou `RESEAU` / `INCONNUE` côté app.
  final String code;
  final int? statutHttp;
  final String? message;
  final Map<String, dynamic>? details;

  static const reseau = 'RESEAU';
  static const inconnue = 'INCONNUE';

  /// Vrai quand une nouvelle tentative peut réussir (coupure réseau, service indisponible).
  bool get reessayable => code == reseau || code == 'SERVICE_INDISPONIBLE' || (statutHttp ?? 0) >= 500;

  @override
  String toString() => 'ErreurApi($code, $statutHttp)';
}

/// Texte affiché à l'utilisateur pour un code d'erreur, dans sa langue.
String messageErreur(AppLocalizations l, Object erreur) {
  final code = erreur is ErreurApi ? erreur.code : ErreurApi.inconnue;
  final details = erreur is ErreurApi ? erreur.details : null;
  return switch (code) {
    ErreurApi.reseau => l.erreurReseau,
    'NON_AUTHENTIFIE' || 'JETON_INVALIDE' || 'SIGNATURE_INVALIDE' => l.erreurSessionExpiree,
    'IDENTIFIANTS_INVALIDES' => l.erreurIdentifiants,
    'COMPTE_SUSPENDU' => l.erreurCompteSuspendu,
    'CODE_INVALIDE' || 'CODE_EXPIRE' => l.erreurCodeInvalide,
    'NOM_REQUIS' => l.erreurNomRequis,
    'CONDITIONS_REQUISES' => l.erreurConditions,
    'SUPPRESSION_IMPOSSIBLE' =>
      details?['raison'] == 'administrateur' ? l.suppressionAdmin : l.erreurSuppressionEnCours,
    'MOT_DE_PASSE_REQUIS' => l.erreurMotDePasseRequis,
    'MOT_DE_PASSE_INCORRECT' => l.erreurMotDePasseIncorrect,
    'GOOGLE_JETON_INVALIDE' => l.erreurGoogle,
    'EMAIL_DEJA_UTILISE' => l.erreurEmailDejaUtilise,
    'TELEPHONE_DEJA_UTILISE' => l.erreurTelephoneDejaUtilise,
    'ROLE_REQUIS' || 'NON_PROPRIETAIRE' || 'NON_AUTEUR' => l.erreurAccesRefuse,
    'UTILISATEUR_INTROUVABLE' ||
    'LIVREUR_INTROUVABLE' ||
    'COURSE_INTROUVABLE' ||
    'RECLAMATION_INTROUVABLE' ||
    'COLLABORATION_INTROUVABLE' ||
    'AVIS_INTROUVABLE' ||
    'COMMENTAIRE_INTROUVABLE' ||
    'NOTE_INTROUVABLE' ||
    'RESTAURANT_INTROUVABLE' ||
    'PLAT_INTROUVABLE' ||
    'IMAGE_INTROUVABLE' ||
    'VIDEO_INTROUVABLE' ||
    'COMMANDE_INTROUVABLE' ||
    'RESERVATION_INTROUVABLE' ||
    'PAIEMENT_INTROUVABLE' => l.erreurIntrouvable,
    'TROP_DE_DEMANDES' || 'TROP_D_ESSAIS' => l.erreurTropDeTentatives,
    'TRANSITION_INTERDITE' => l.erreurTransitionInterdite,
    'PLAT_INDISPONIBLE' => l.erreurPlatIndisponible,
    'RESTAURANT_FERME' => l.erreurRestaurantFerme,
    'HORS_ZONE_LIVRAISON' => l.erreurHorsZone,
    'MODE_NON_PROPOSE' => l.erreurModeNonPropose,
    'PAIEMENT_EN_ATTENTE' || 'PAIEMENT_EN_COURS' => l.erreurPaiementEnAttente,
    'PAIEMENT_DEJA_REUSSI' => l.erreurPaiementDejaReussi,
    'MODE_PAIEMENT_ESPECES' || 'COMMANDE_NON_PAYABLE' => l.erreurCommandeNonPayable,
    'RESERVATION_NON_PAYABLE' => l.erreurReservationNonPayable,
    'TYPE_TABLE_INVALIDE' => l.erreurTypeTable,
    'PAIEMENT_ECHOUE' => l.erreurPaiementEchoue,
    'CRENEAU_COMPLET' => l.erreurCreneauComplet,
    'RESERVATIONS_FERMEES' => l.erreurReservationsFermees,
    'DATE_PASSEE' => l.erreurDatePassee,
    'CRENEAU_INVALIDE' => l.erreurCreneauInvalide,
    'FICHIER_TROP_LOURD' => l.erreurFichierTropLourd,
    'VIDEO_INVALIDE' => l.erreurVideoInvalide,
    'TROP_DE_CUISINES' => l.erreurTropDeCuisines,
    'MOTIF_REQUIS' => l.erreurMotifRequis,
    'MODE_NON_LIVRAISON' => l.erreurModeNonLivraison,
    'CRENEAU_NON_COMMENCE' => l.erreurCreneauNonCommence,
    'LIVREUR_DEJA_INSCRIT' => l.erreurLivreurDejaInscrit,
    'LIVREUR_NON_VALIDE' => l.erreurLivreurNonValide,
    'LIVREUR_INDISPONIBLE' => l.erreurLivreurIndisponible,
    'LIVREUR_LIMITE' => l.erreurLivreurLimite,
    'BON_INVALIDE' => l.erreurBonInvalide,
    'AVERTISSEMENT_FERME' => l.erreurAvertissementFerme,
    'AVERTISSEMENT_INTROUVABLE' => l.erreurIntrouvable,
    'LIVREUR_NON_RATTACHE' => l.erreurLivreurNonRattache,
    'COLLABORATION_EXISTANTE' => l.erreurCollaborationExistante,
    'CODE_REMISE_INVALIDE' => l.erreurCodeRemiseInvalide,
    'TROP_D_ESSAIS_CODE' => l.erreurTropDEssaisCode,
    'ESPECES_APRES_ACHATS' => l.especesManquants((details?['achatsManquants'] as num?)?.toInt() ?? 2),
    'ESPECES_REFUSEES' => l.erreurEspecesRefusees,
    'CLIENT_BLOQUE' => l.erreurClientBloque,
    'TROP_LOIN_DU_CLIENT' => l.erreurTropLoinDuClient,
    'PROBLEME_DEJA_SIGNALE' => l.erreurProblemeDejaSignale,
    'RECLAMATION_EXISTANTE' => l.erreurReclamationExistante,
    'RECLAMATION_IMPOSSIBLE' => l.erreurReclamationImpossible,
    'COMMANDE_REQUISE' => l.erreurCommandeRequise,
    'PROPRE_RESTAURANT' => l.erreurPropreRestaurant,
    'COURSE_NON_TERMINEE' => l.erreurCourseNonTerminee,
    'PERIODE_INVALIDE' => l.erreurPeriodeInvalide,
    'PERIODE_TROP_LONGUE' => l.erreurPeriodeTropLongue,
    'VALIDATION' || 'IDEMPOTENCY_KEY_REQUISE' => l.erreurDonneesInvalides,
    'IDEMPOTENCE_CONFLIT' => l.erreurIdempotenceConflit,
    'SERVICE_INDISPONIBLE' => l.erreurServiceIndisponible,
    _ => switch (erreur is ErreurApi ? erreur.statutHttp : null) {
      401 => l.erreurSessionExpiree,
      403 => l.erreurAccesRefuse,
      404 => l.erreurIntrouvable,
      429 => l.erreurTropDeTentatives,
      _ => l.erreurInconnue,
    },
  };
}
