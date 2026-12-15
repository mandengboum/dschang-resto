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
  return switch (code) {
    ErreurApi.reseau => l.erreurReseau,
    'NON_AUTHENTIFIE' || 'JETON_INVALIDE' || 'SIGNATURE_INVALIDE' => l.erreurSessionExpiree,
    'IDENTIFIANTS_INVALIDES' => l.erreurIdentifiants,
    'CODE_INVALIDE' || 'CODE_EXPIRE' => l.erreurCodeInvalide,
    'NOM_REQUIS' => l.erreurNomRequis,
    'EMAIL_DEJA_UTILISE' => l.erreurEmailDejaUtilise,
    'TELEPHONE_DEJA_UTILISE' => l.erreurTelephoneDejaUtilise,
    'ROLE_REQUIS' || 'NON_PROPRIETAIRE' => l.erreurAccesRefuse,
    'RESTAURANT_INTROUVABLE' ||
    'PLAT_INTROUVABLE' ||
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
    'PAIEMENT_ECHOUE' => l.erreurPaiementEchoue,
    'CRENEAU_COMPLET' => l.erreurCreneauComplet,
    'RESERVATIONS_FERMEES' => l.erreurReservationsFermees,
    'DATE_PASSEE' => l.erreurDatePassee,
    'CRENEAU_INVALIDE' => l.erreurCreneauInvalide,
    'MOTIF_REQUIS' => l.erreurMotifRequis,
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
