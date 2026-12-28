// Modèles du sprint 2 : livraisons (livreurs, collaborations, courses), notifications, annonces,
// avis et statistiques (packages/contracts/openapi/api-v1.yaml).
import 'modeles.dart';

List<T> _liste<T>(Object? v, T Function(Json) f) => (v as List? ?? const []).map((e) => f(e as Json)).toList();
DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);
Json _sansNuls(Json m) => m..removeWhere((_, v) => v == null);

E _enum<E extends ValeurApi>(List<E> valeurs, Object? v) =>
    valeurs.firstWhere((e) => e.valeur == v, orElse: () => throw FormatException('Valeur inconnue : $v'));

// ------------------------------------------------------------------ livreurs

enum StatutLivreur with ValeurApi {
  enAttente('en_attente'),
  valide('valide'),
  suspendu('suspendu'),
  refuse('refuse');

  const StatutLivreur(this.valeur);
  @override
  final String valeur;
  static StatutLivreur depuis(Object? v) => _enum(values, v);
}

enum TypeLivreur with ValeurApi {
  restaurant('restaurant'),
  independant('independant');

  const TypeLivreur(this.valeur);
  @override
  final String valeur;
  static TypeLivreur depuis(Object? v) => _enum(values, v);
}

enum MoyenLivreur with ValeurApi {
  moto('moto'),
  velo('velo'),
  pied('pied'),
  voiture('voiture');

  const MoyenLivreur(this.valeur);
  @override
  final String valeur;
}

class RestaurantDuLivreur {
  const RestaurantDuLivreur({required this.restaurantId, this.restaurantNom});
  final String restaurantId;
  final String? restaurantNom;
  factory RestaurantDuLivreur.fromJson(Json j) =>
      RestaurantDuLivreur(restaurantId: j['restaurantId'] as String, restaurantNom: j['restaurantNom'] as String?);
}

class Livreur {
  const Livreur({
    required this.id,
    required this.nom,
    required this.type,
    required this.statut,
    required this.disponible,
    this.telephone,
    this.moyen,
    this.restaurants = const [],
    this.photoUrl,
    this.zones = const [],
    this.pieceIdentiteUrl,
    this.dossier = const DossierLivreur(),
  });

  final String id;
  final String nom;
  final TypeLivreur type;
  final StatutLivreur statut;
  final bool disponible;
  final String? telephone;
  final String? moyen;
  final List<RestaurantDuLivreur> restaurants;
  final String? photoUrl;

  /// Quartiers où le livreur accepte des courses.
  final List<String> zones;

  /// Visibles du livreur lui-même et de l'admin seulement.
  final String? pieceIdentiteUrl;
  final DossierLivreur dossier;

  factory Livreur.fromJson(Json j) => Livreur(
    id: j['id'] as String,
    nom: j['nom'] as String,
    type: TypeLivreur.depuis(j['type']),
    statut: StatutLivreur.depuis(j['statut']),
    disponible: j['disponible'] as bool,
    telephone: j['telephone'] as String?,
    moyen: j['moyen'] as String?,
    restaurants: _liste(j['restaurants'], RestaurantDuLivreur.fromJson),
    photoUrl: j['photoUrl'] as String?,
    zones: (j['zones'] as List? ?? const []).cast<String>(),
    pieceIdentiteUrl: j['pieceIdentiteUrl'] as String?,
    dossier: DossierLivreur.fromJson(j['dossier'] as Json? ?? const {}),
  );

  Livreur avec({bool? disponible, StatutLivreur? statut}) => Livreur(
    id: id,
    nom: nom,
    type: type,
    statut: statut ?? this.statut,
    disponible: disponible ?? this.disponible,
    telephone: telephone,
    moyen: moyen,
    restaurants: restaurants,
    photoUrl: photoUrl,
    zones: zones,
    pieceIdentiteUrl: pieceIdentiteUrl,
    dossier: dossier,
  );
}

enum StatutCollaboration with ValeurApi {
  demandee('demandee'),
  acceptee('acceptee'),
  refusee('refusee'),
  terminee('terminee');

  const StatutCollaboration(this.valeur);
  @override
  final String valeur;
  static StatutCollaboration depuis(Object? v) => _enum(values, v);
}

class Collaboration {
  const Collaboration({
    required this.id,
    required this.livreurId,
    required this.restaurantId,
    required this.statut,
    this.livreurNom,
    this.restaurantNom,
    this.message,
    this.creeLe,
  });

  final String id;
  final String livreurId;
  final String restaurantId;
  final StatutCollaboration statut;
  final String? livreurNom;
  final String? restaurantNom;
  final String? message;
  final DateTime? creeLe;

  factory Collaboration.fromJson(Json j) => Collaboration(
    id: j['id'] as String,
    livreurId: j['livreurId'] as String,
    restaurantId: j['restaurantId'] as String,
    statut: StatutCollaboration.depuis(j['statut']),
    livreurNom: j['livreurNom'] as String?,
    restaurantNom: j['restaurantNom'] as String?,
    message: j['message'] as String?,
    creeLe: _date(j['creeLe']),
  );
}

// -------------------------------------------------------------------- courses

enum StatutCourse with ValeurApi {
  aAttribuer('a_attribuer'),
  proposee('proposee'),
  acceptee('acceptee'),
  recuperee('recuperee'),
  livree('livree'),
  annulee('annulee');

  const StatutCourse(this.valeur);
  @override
  final String valeur;
  static StatutCourse depuis(Object? v) => _enum(values, v);
}

class EtapeCourse {
  const EtapeCourse({required this.statut, required this.le});
  final StatutCourse statut;
  final DateTime le;
  factory EtapeCourse.fromJson(Json j) =>
      EtapeCourse(statut: StatutCourse.depuis(j['statut']), le: DateTime.parse(j['le'] as String));
}

/// Dernière position envoyée par le livreur, avec son heure.
class PositionLivreur extends Position {
  const PositionLivreur(super.lat, super.lng, this.le);
  final DateTime le;
  factory PositionLivreur.fromJson(Json j) =>
      PositionLivreur((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble(), DateTime.parse(j['le'] as String));
}

class Course {
  const Course({
    required this.id,
    required this.commandeId,
    required this.restaurantId,
    required this.statut,
    this.numeroCommande,
    this.restaurantNom,
    this.livreurId,
    this.livreurNom,
    this.livreurTelephone,
    this.adresse,
    this.quartier,
    this.indications,
    this.telephoneClient,
    this.position,
    this.positionLivreur,
    this.aEncaisser,
    this.fraisLivraison,
    this.codeRemise,
    this.essaisCodeRestants,
    this.historique = const [],
  });

  final String id;
  final String commandeId;
  final String restaurantId;
  final StatutCourse statut;
  final String? numeroCommande;
  final String? restaurantNom;
  final String? livreurId;
  final String? livreurNom;
  final String? livreurTelephone;
  final String? adresse;
  final String? quartier;
  final String? indications;
  final String? telephoneClient;
  final Position? position;

  /// Présente pendant la course seulement (acceptée ou récupérée).
  final PositionLivreur? positionLivreur;
  final int? aEncaisser;
  final int? fraisLivraison;

  /// Présent uniquement pour le client de la commande.
  final String? codeRemise;
  final int? essaisCodeRestants;
  final List<EtapeCourse> historique;

  factory Course.fromJson(Json j) => Course(
    id: j['id'] as String,
    commandeId: j['commandeId'] as String,
    restaurantId: j['restaurantId'] as String,
    statut: StatutCourse.depuis(j['statut']),
    numeroCommande: j['numeroCommande'] as String?,
    restaurantNom: j['restaurantNom'] as String?,
    livreurId: j['livreurId'] as String?,
    livreurNom: j['livreurNom'] as String?,
    livreurTelephone: j['livreurTelephone'] as String?,
    adresse: j['adresse'] as String?,
    quartier: j['quartier'] as String?,
    indications: j['indications'] as String?,
    telephoneClient: j['telephoneClient'] as String?,
    position: j['position'] == null ? null : Position.fromJson(j['position'] as Json),
    positionLivreur: j['positionLivreur'] == null ? null : PositionLivreur.fromJson(j['positionLivreur'] as Json),
    aEncaisser: j['aEncaisser'] as int?,
    fraisLivraison: j['fraisLivraison'] as int?,
    codeRemise: j['codeRemise'] as String?,
    essaisCodeRestants: j['essaisCodeRestants'] as int?,
    historique: _liste(j['historique'], EtapeCourse.fromJson),
  );
}

class GainsRestaurant {
  const GainsRestaurant({required this.restaurantId, this.restaurantNom, this.courses = 0, this.gains = 0});
  final String restaurantId;
  final String? restaurantNom;
  final int courses;
  final int gains;
  factory GainsRestaurant.fromJson(Json j) => GainsRestaurant(
    restaurantId: j['restaurantId'] as String,
    restaurantNom: j['restaurantNom'] as String?,
    courses: j['courses'] as int? ?? 0,
    gains: j['gains'] as int? ?? 0,
  );
}

class Gains {
  const Gains({this.total = 0, this.especesEncaissees = 0, this.parRestaurant = const []});
  final int total;
  final int especesEncaissees;
  final List<GainsRestaurant> parRestaurant;
  factory Gains.fromJson(Json j) => Gains(
    total: j['total'] as int? ?? 0,
    especesEncaissees: j['especesEncaissees'] as int? ?? 0,
    parRestaurant: _liste(j['parRestaurant'], GainsRestaurant.fromJson),
  );
}

// -------------------------------------------------------------- notifications

enum Plateforme with ValeurApi {
  android,
  ios,
  web;

  @override
  String get valeur => name;
}

class NotificationApp {
  const NotificationApp({
    required this.id,
    required this.type,
    required this.titre,
    required this.texte,
    required this.lue,
    required this.creeLe,
    this.lien,
  });

  final String id;
  final String type;
  final String titre;
  final String texte;
  final bool lue;
  final DateTime creeLe;

  /// Route de l'app, ex. `/commandes/{id}`.
  final String? lien;

  NotificationApp marqueeLue() => lue
      ? this
      : NotificationApp(id: id, type: type, titre: titre, texte: texte, lue: true, creeLe: creeLe, lien: lien);

  factory NotificationApp.fromJson(Json j) => NotificationApp(
    id: j['id'] as String,
    type: j['type'] as String,
    titre: j['titre'] as String,
    texte: j['texte'] as String,
    lue: j['lue'] as bool,
    creeLe: DateTime.parse(j['creeLe'] as String),
    lien: j['lien'] as String?,
  );
}

class BoiteNotifications {
  const BoiteNotifications({required this.page, required this.nonLues});
  final PageResultat<NotificationApp> page;
  final int nonLues;
  factory BoiteNotifications.fromJson(Json j) =>
      BoiteNotifications(page: PageResultat.fromJson(j, NotificationApp.fromJson), nonLues: j['nonLues'] as int? ?? 0);
}

enum CibleAnnonce with ValeurApi {
  tous('tous'),
  client('client'),
  restaurateur('restaurateur'),
  livreur('livreur');

  const CibleAnnonce(this.valeur);
  @override
  final String valeur;
}

class TexteBilingue {
  const TexteBilingue({required this.fr, required this.en});
  final String fr;
  final String en;
  Json toJson() => {'fr': fr, 'en': en};
}

// ----------------------------------------------------------------------- avis

enum StatutAvis with ValeurApi {
  publie('publie'),
  masque('masque');

  const StatutAvis(this.valeur);
  @override
  final String valeur;
  static StatutAvis depuis(Object? v) => _enum(values, v);
}

class ReponseAvis {
  const ReponseAvis({required this.texte, this.le});
  final String texte;
  final DateTime? le;
}

class Avis {
  const Avis({
    required this.id,
    required this.restaurantId,
    required this.clientId,
    required this.note,
    required this.statut,
    required this.creeLe,
    this.clientNom,
    this.commentaire,
    this.reponse,
  });

  final String id;
  final String restaurantId;
  final String clientId;
  final int note;
  final StatutAvis statut;
  final DateTime creeLe;
  final String? clientNom;
  final String? commentaire;
  final ReponseAvis? reponse;

  factory Avis.fromJson(Json j) {
    final r = j['reponse'] as Json?;
    return Avis(
      id: j['id'] as String,
      restaurantId: j['restaurantId'] as String,
      clientId: j['clientId'] as String,
      note: j['note'] as int,
      statut: StatutAvis.depuis(j['statut']),
      creeLe: DateTime.parse(j['creeLe'] as String),
      clientNom: j['clientNom'] as String?,
      commentaire: j['commentaire'] as String?,
      reponse: r == null || r['texte'] == null ? null : ReponseAvis(texte: r['texte'] as String, le: _date(r['le'])),
    );
  }
}

class PageAvis {
  const PageAvis({required this.page, this.noteMoyenne, this.repartition = const {}});
  final PageResultat<Avis> page;
  final double? noteMoyenne;

  /// Nombre d'avis par note (1 à 5).
  final Map<int, int> repartition;

  factory PageAvis.fromJson(Json j) => PageAvis(
    page: PageResultat.fromJson(j, Avis.fromJson),
    noteMoyenne: (j['noteMoyenne'] as num?)?.toDouble(),
    repartition: {
      for (final e in ((j['repartition'] as Json?) ?? const {}).entries) int.parse(e.key): (e.value as num).toInt(),
    },
  );
}

// -------------------------------------------------------------- statistiques

class VentesJour {
  const VentesJour({required this.date, this.commandes = 0, this.chiffreAffaires = 0});
  final String date;
  final int commandes;
  final int chiffreAffaires;
  factory VentesJour.fromJson(Json j) => VentesJour(
    date: j['date'] as String,
    commandes: j['commandes'] as int? ?? 0,
    chiffreAffaires: j['chiffreAffaires'] as int? ?? 0,
  );
}

class PlatVendu {
  const PlatVendu({required this.nom, this.platId, this.quantite = 0, this.chiffreAffaires = 0});
  final String? platId;
  final String nom;
  final int quantite;
  final int chiffreAffaires;
  factory PlatVendu.fromJson(Json j) => PlatVendu(
    platId: j['platId'] as String?,
    nom: j['nom'] as String? ?? '',
    quantite: j['quantite'] as int? ?? 0,
    chiffreAffaires: j['chiffreAffaires'] as int? ?? 0,
  );
}

class Statistiques {
  const Statistiques({
    this.du,
    this.au,
    this.commandes = 0,
    this.commandesParStatut = const {},
    this.chiffreAffaires = 0,
    this.panierMoyen = 0,
    this.parMode = const {},
    this.parJour = const [],
    this.platsLesPlusVendus = const [],
    this.reservations = 0,
    this.noteMoyenne,
    this.restaurantsActifs,
    this.commissions = 0,
    this.commissionsRemboursements = 0,
    this.remboursements = 0,
    this.net = 0,
    this.reservationsMontant = 0,
    this.reservationsCommissions = 0,
    this.reservationsRemboursements = 0,
    this.reservationsNet = 0,
  });

  final String? du;
  final String? au;
  final int commandes;
  final Map<String, dynamic> commandesParStatut;
  final int chiffreAffaires;
  final int panierMoyen;

  /// sur_place, emporter, livraison : nombre et montant.
  final Map<String, dynamic> parMode;
  final List<VentesJour> parJour;
  final List<PlatVendu> platsLesPlusVendus;
  final int reservations;
  final double? noteMoyenne;

  /// Tableau de bord global (admin) seulement.
  final int? restaurantsActifs;

  /// Commissions de la plateforme, y compris celles des commandes remboursées au client, qui restent
  /// à la charge du restaurant ([commissionsRemboursements]).
  final int commissions;
  final int commissionsRemboursements;

  /// Sommes rendues ou à rendre aux clients.
  final int remboursements;

  /// Chiffre d'affaires moins [commissions].
  final int net;

  /// Réservations payées et gardées, à part des ventes de plats.
  final int reservationsMontant;

  /// 200 FCFA par réservation payée, y compris celles que le restaurant a refusées ou annulées.
  final int reservationsCommissions;
  final int reservationsRemboursements;

  /// [reservationsMontant] moins [reservationsCommissions].
  final int reservationsNet;

  factory Statistiques.fromJson(Json j) => Statistiques(
    du: j['du'] as String?,
    au: j['au'] as String?,
    commandes: j['commandes'] as int? ?? 0,
    commandesParStatut: (j['commandesParStatut'] as Json?) ?? const {},
    chiffreAffaires: j['chiffreAffaires'] as int? ?? 0,
    panierMoyen: j['panierMoyen'] as int? ?? 0,
    parMode: (j['parMode'] as Json?) ?? const {},
    parJour: _liste(j['parJour'], VentesJour.fromJson),
    platsLesPlusVendus: _liste(j['platsLesPlusVendus'], PlatVendu.fromJson),
    reservations: j['reservations'] as int? ?? 0,
    noteMoyenne: (j['noteMoyenne'] as num?)?.toDouble(),
    restaurantsActifs: j['restaurantsActifs'] as int?,
    commissions: j['commissions'] as int? ?? 0,
    commissionsRemboursements: j['commissionsRemboursements'] as int? ?? 0,
    remboursements: j['remboursements'] as int? ?? 0,
    net: j['net'] as int? ?? 0,
    reservationsMontant: j['reservationsMontant'] as int? ?? 0,
    reservationsCommissions: j['reservationsCommissions'] as int? ?? 0,
    reservationsRemboursements: j['reservationsRemboursements'] as int? ?? 0,
    reservationsNet: j['reservationsNet'] as int? ?? 0,
  );
}

/// Saisies simples, pour garder les signatures lisibles.
/// Informations privées du livreur (CNI, permis, carte grise, Mobile Money, contact d'urgence).
class DossierLivreur {
  const DossierLivreur({
    this.numeroCni,
    this.numeroPermis,
    this.immatriculation,
    this.mobileMoney,
    this.contactUrgenceNom,
    this.contactUrgenceTelephone,
  });
  final String? numeroCni;
  final String? numeroPermis;
  final String? immatriculation;
  final CompteMobileMoney? mobileMoney;
  final String? contactUrgenceNom;
  final String? contactUrgenceTelephone;

  factory DossierLivreur.fromJson(Json j) {
    final u = j['contactUrgence'] as Json?;
    return DossierLivreur(
      numeroCni: j['numeroCni'] as String?,
      numeroPermis: j['numeroPermis'] as String?,
      immatriculation: j['immatriculation'] as String?,
      mobileMoney: j['mobileMoney'] == null ? null : CompteMobileMoney.fromJson(j['mobileMoney'] as Json),
      contactUrgenceNom: u?['nom'] as String?,
      contactUrgenceTelephone: u?['telephone'] as String?,
    );
  }

  /// Champs à plat, comme les attend POST /livreurs et PATCH /livreurs/moi.
  Json toJson() => _sansNuls({
    'numeroCni': numeroCni,
    'numeroPermis': numeroPermis,
    'immatriculation': immatriculation,
    'mobileMoney': mobileMoney == null
        ? null
        : {'operateur': mobileMoney!.operateur.valeur, 'numero': mobileMoney!.numero},
    'contactUrgence': contactUrgenceNom == null || contactUrgenceTelephone == null
        ? null
        : {'nom': contactUrgenceNom, 'telephone': contactUrgenceTelephone},
  });
}

class InscriptionLivreur {
  const InscriptionLivreur({
    required this.nom,
    required this.telephone,
    this.pieceIdentiteUrl,
    this.moyen,
    this.photoUrl,
    this.zones = const [],
    this.dossier = const DossierLivreur(),
  });
  final String nom;
  final String telephone;
  final String? pieceIdentiteUrl;
  final MoyenLivreur? moyen;
  final String? photoUrl;
  final List<String> zones;
  final DossierLivreur dossier;

  InscriptionLivreur avecPhotos({String? photoUrl, String? pieceIdentiteUrl}) => InscriptionLivreur(
    nom: nom,
    telephone: telephone,
    pieceIdentiteUrl: pieceIdentiteUrl ?? this.pieceIdentiteUrl,
    moyen: moyen,
    photoUrl: photoUrl ?? this.photoUrl,
    zones: zones,
    dossier: dossier,
  );

  Json toJson() => _sansNuls({
    'nom': nom,
    'telephone': telephone,
    'pieceIdentiteUrl': pieceIdentiteUrl,
    'moyen': moyen?.valeur,
    'photoUrl': photoUrl,
    if (zones.isNotEmpty) 'zones': zones,
    ...dossier.toJson(),
  });
}
