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
    this.nonRemises = 0,
    this.aSurveiller = false,
    this.avertissements = 0,
    this.coursesParJour,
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

  /// Courses non remises sur 30 jours (restaurateur et admin seulement).
  final int nonRemises;

  /// Signale trop de livraisons non remises : à vérifier par le restaurant ou l'admin.
  final bool aSurveiller;

  /// Grands retards qui comptent encore, et courses par jour permises s'ils les limitent (mêmes lecteurs).
  final int avertissements;
  final int? coursesParJour;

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
    nonRemises: j['nonRemises'] as int? ?? 0,
    aSurveiller: j['aSurveiller'] as bool? ?? false,
    avertissements: j['avertissements'] as int? ?? 0,
    coursesParJour: j['coursesParJour'] as int?,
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
    nonRemises: nonRemises,
    aSurveiller: aSurveiller,
    avertissements: avertissements,
    coursesParJour: coursesParJour,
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
  annulee('annulee'),
  nonRemise('non_remise');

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

/// Pourquoi le livreur ne peut pas saisir le code du client.
enum TypeProbleme with ValeurApi {
  clientAbsent('client_absent'),
  codeRefuse('code_refuse'),
  repasPris('repas_pris');

  const TypeProbleme(this.valeur);
  @override
  final String valeur;
  static TypeProbleme depuis(Object? v) => _enum(values, v);
}

enum StatutProbleme with ValeurApi {
  /// Le client peut encore donner son code, jusqu'à l'échéance.
  attente('attente'),

  /// Le client a donné son code.
  resolu('resolu'),

  /// Course close, non remise.
  clos('clos'),

  /// L'admin a donné raison au client.
  annule('annule');

  const StatutProbleme(this.valeur);
  @override
  final String valeur;
  static StatutProbleme depuis(Object? v) => _enum(values, v);
}

class Probleme {
  const Probleme({
    required this.type,
    required this.statut,
    required this.signaleLe,
    required this.echeance,
    this.distanceMetres,
    this.photoUrl,
  });
  final TypeProbleme type;
  final StatutProbleme statut;
  final DateTime signaleLe;
  final DateTime echeance;

  /// Distance entre le livreur et l'adresse ; `null` si le client ne l'a pas placée sur la carte.
  final int? distanceMetres;

  /// Visible du livreur et de l'admin seulement.
  final String? photoUrl;

  factory Probleme.fromJson(Json j) => Probleme(
    type: TypeProbleme.depuis(j['type']),
    statut: StatutProbleme.depuis(j['statut']),
    signaleLe: DateTime.parse(j['signaleLe'] as String),
    echeance: DateTime.parse(j['echeance'] as String),
    distanceMetres: j['distanceMetres'] as int?,
    photoUrl: j['photoUrl'] as String?,
  );

  Probleme avec({required StatutProbleme statut}) => Probleme(
    type: type,
    statut: statut,
    signaleLe: signaleLe,
    echeance: echeance,
    distanceMetres: distanceMetres,
    photoUrl: photoUrl,
  );
}

enum MotifReclamation with ValeurApi {
  nonRecue('non_recue'),
  incomplete('incomplete'),
  mauvaisEtat('mauvais_etat'),
  signalementInjuste('signalement_injuste'),
  autre('autre');

  const MotifReclamation(this.valeur);
  @override
  final String valeur;
  static MotifReclamation depuis(Object? v) => _enum(values, v);
}

enum StatutReclamation with ValeurApi {
  ouverte('ouverte'),
  acceptee('acceptee'),
  refusee('refusee');

  const StatutReclamation(this.valeur);
  @override
  final String valeur;
  static StatutReclamation depuis(Object? v) => _enum(values, v);
}

/// Réclamation d'un client sur sa livraison, tranchée par un admin.
class Reclamation {
  const Reclamation({
    required this.id,
    required this.courseId,
    required this.motif,
    required this.statut,
    required this.creeLe,
    this.description,
    this.photoUrl,
    this.reponse,
    this.remboursee = false,
    this.gainRetire = false,
    this.trancheeLe,
  });
  final String id;
  final String courseId;
  final MotifReclamation motif;
  final StatutReclamation statut;
  final DateTime creeLe;
  final String? description;
  final String? photoUrl;
  final String? reponse;
  final bool remboursee;
  final bool gainRetire;
  final DateTime? trancheeLe;

  factory Reclamation.fromJson(Json j) => Reclamation(
    id: j['id'] as String,
    courseId: j['courseId'] as String,
    motif: MotifReclamation.depuis(j['motif']),
    statut: StatutReclamation.depuis(j['statut']),
    creeLe: DateTime.parse(j['creeLe'] as String),
    description: j['description'] as String?,
    photoUrl: j['photoUrl'] as String?,
    reponse: j['reponse'] as String?,
    remboursee: j['remboursee'] as bool? ?? false,
    gainRetire: j['gainRetire'] as bool? ?? false,
    trancheeLe: j['trancheeLe'] == null ? null : DateTime.parse(j['trancheeLe'] as String),
  );
}

/// Réclamation avec ce qu'il faut à l'admin pour trancher.
class ReclamationAdmin {
  const ReclamationAdmin({
    required this.reclamation,
    required this.course,
    required this.modePaiement,
    this.signalementsClient = 0,
    this.nonRemisesLivreur = 0,
  });
  final Reclamation reclamation;
  final Course course;
  final ModePaiement modePaiement;

  /// Livraisons non remises retenues contre le client.
  final int signalementsClient;

  /// Courses non remises du livreur sur 30 jours.
  final int nonRemisesLivreur;

  factory ReclamationAdmin.fromJson(Json j) => ReclamationAdmin(
    reclamation: Reclamation.fromJson(j),
    course: Course.fromJson(j['course'] as Json),
    modePaiement: ModePaiement.depuis(j['modePaiement']),
    signalementsClient: j['signalementsClient'] as int? ?? 0,
    nonRemisesLivreur: j['nonRemisesLivreur'] as int? ?? 0,
  );
}

/// Où en est le gain d'une course que la plateforme envoie au livreur.
enum StatutVersement with ValeurApi {
  /// Rien à envoyer : gain gardé sur les espèces, ou nul.
  aucun('aucun'),

  /// Course non remise : attend la fin du délai de réclamation.
  retenu('retenu'),
  enCours('en_cours'),

  /// Numéro Mobile Money manquant ou refusé.
  bloque('bloque'),
  verse('verse'),
  annule('annule');

  const StatutVersement(this.valeur);
  @override
  final String valeur;

  static StatutVersement depuis(Object? v) => values.firstWhere((s) => s.valeur == v, orElse: () => enCours);
}

/// Gain d'une course finie : [especes] gardées sur l'argent du client, [aVerser] sur le compte du livreur.
class GainCourse {
  const GainCourse({this.especes = 0, this.aVerser = 0, this.versement = StatutVersement.aucun});
  final int especes;
  final int aVerser;
  final StatutVersement versement;

  factory GainCourse.fromJson(Json j) => GainCourse(
    especes: j['especes'] as int? ?? 0,
    aVerser: j['aVerser'] as int? ?? 0,
    versement: StatutVersement.depuis(j['versement']),
  );
}

class ArticleCourse {
  const ArticleCourse({required this.nom, required this.quantite});
  final String nom;
  final int quantite;
  factory ArticleCourse.fromJson(Json j) => ArticleCourse(nom: j['nom'] as String, quantite: j['quantite'] as int);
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
    this.preteVers,
    this.platPret,
    this.platRemisLe,
    this.aEncaisser,
    this.fraisLivraison,
    this.articles = const [],
    this.gain,
    this.codeRemise,
    this.essaisCodeRestants,
    this.probleme,
    this.reclamation,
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

  /// Caché au livreur tant qu'il n'a pas accepté la course.
  final String? telephoneClient;
  final Position? position;

  /// Présente pendant la course seulement (acceptée ou récupérée).
  final PositionLivreur? positionLivreur;

  /// Heure où le plat doit être prêt, et s'il l'est ; `null` sur une course d'avant les estimations.
  final DateTime? preteVers;
  final bool? platPret;

  /// Le restaurant dit avoir remis le plat ; le livreur confirme en passant la course à `recuperee`.
  final DateTime? platRemisLe;
  final int? aEncaisser;

  /// Fixés par le restaurant ; c'est aussi le gain du livreur, en entier.
  final int? fraisLivraison;
  final List<ArticleCourse> articles;

  /// Présent pour le livreur, une fois la course finie.
  final GainCourse? gain;

  /// Présent uniquement pour le client de la commande.
  final String? codeRemise;
  final int? essaisCodeRestants;
  final Probleme? probleme;

  /// Présente uniquement pour le client de la commande.
  final Reclamation? reclamation;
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
    preteVers: j['preteVers'] == null ? null : DateTime.parse(j['preteVers'] as String),
    platPret: j['platPret'] as bool?,
    platRemisLe: j['platRemisLe'] == null ? null : DateTime.parse(j['platRemisLe'] as String),
    aEncaisser: j['aEncaisser'] as int?,
    fraisLivraison: j['fraisLivraison'] as int?,
    articles: _liste(j['articles'], ArticleCourse.fromJson),
    gain: j['gain'] == null ? null : GainCourse.fromJson(j['gain'] as Json),
    codeRemise: j['codeRemise'] as String?,
    essaisCodeRestants: j['essaisCodeRestants'] as int?,
    probleme: j['probleme'] == null ? null : Probleme.fromJson(j['probleme'] as Json),
    reclamation: j['reclamation'] == null ? null : Reclamation.fromJson(j['reclamation'] as Json),
    historique: _liste(j['historique'], EtapeCourse.fromJson),
  );

  Course avec({
    StatutCourse? statut,
    Livreur? livreur,
    Position? position,
    PositionLivreur? positionLivreur,
    bool sansPositionLivreur = false,
    DateTime? preteVers,
    bool? platPret,
    DateTime? platRemisLe,
    bool sansTelephoneClient = false,
    GainCourse? gain,
    int? essaisCodeRestants,
    Probleme? probleme,
    Reclamation? reclamation,
    List<EtapeCourse>? historique,
  }) => Course(
    id: id,
    commandeId: commandeId,
    restaurantId: restaurantId,
    statut: statut ?? this.statut,
    numeroCommande: numeroCommande,
    restaurantNom: restaurantNom,
    livreurId: livreur?.id ?? livreurId,
    livreurNom: livreur?.nom ?? livreurNom,
    livreurTelephone: livreur?.telephone ?? livreurTelephone,
    adresse: adresse,
    quartier: quartier,
    indications: indications,
    telephoneClient: sansTelephoneClient ? null : telephoneClient,
    position: position ?? this.position,
    positionLivreur: sansPositionLivreur ? null : positionLivreur ?? this.positionLivreur,
    preteVers: preteVers ?? this.preteVers,
    platPret: platPret ?? this.platPret,
    platRemisLe: platRemisLe ?? this.platRemisLe,
    aEncaisser: aEncaisser,
    fraisLivraison: fraisLivraison,
    articles: articles,
    gain: gain ?? this.gain,
    codeRemise: codeRemise,
    essaisCodeRestants: essaisCodeRestants ?? this.essaisCodeRestants,
    probleme: probleme ?? this.probleme,
    reclamation: reclamation ?? this.reclamation,
    historique: historique ?? this.historique,
  );
}

class GainsRestaurant {
  const GainsRestaurant({
    required this.restaurantId,
    this.restaurantNom,
    this.courses = 0,
    this.gains = 0,
    this.especesARemettre = 0,
  });
  final String restaurantId;
  final String? restaurantNom;
  final int courses;
  final int gains;
  final int especesARemettre;
  factory GainsRestaurant.fromJson(Json j) => GainsRestaurant(
    restaurantId: j['restaurantId'] as String,
    restaurantNom: j['restaurantNom'] as String?,
    courses: j['courses'] as int? ?? 0,
    gains: j['gains'] as int? ?? 0,
    especesARemettre: j['especesARemettre'] as int? ?? 0,
  );
}

class Gains {
  const Gains({
    this.total = 0,
    this.especesEncaissees = 0,
    this.especesARemettre = 0,
    this.verse = 0,
    this.enAttente = 0,
    this.parRestaurant = const [],
  });
  final int total;
  final int especesEncaissees;

  /// Part des espèces due aux restaurants, une fois le gain gardé.
  final int especesARemettre;

  /// Reçu sur le compte Mobile Money, et encore à recevoir.
  final int verse;
  final int enAttente;
  final List<GainsRestaurant> parRestaurant;
  factory Gains.fromJson(Json j) => Gains(
    total: j['total'] as int? ?? 0,
    especesEncaissees: j['especesEncaissees'] as int? ?? 0,
    especesARemettre: j['especesARemettre'] as int? ?? 0,
    verse: j['verse'] as int? ?? 0,
    enAttente: j['enAttente'] as int? ?? 0,
    parRestaurant: _liste(j['parRestaurant'], GainsRestaurant.fromJson),
  );
}

/// Gains d'un livreur du restaurant sur une période, payés par la plateforme.
class GainsLivreur {
  const GainsLivreur({
    required this.livreurId,
    this.livreurNom,
    this.livreurTelephone,
    this.courses = 0,
    this.nonRemises = 0,
    this.gains = 0,
    this.especesEncaissees = 0,
    this.especesARemettre = 0,
  });
  final String livreurId;
  final String? livreurNom;
  final String? livreurTelephone;

  /// Courses payées au livreur, dont [nonRemises].
  final int courses;
  final int nonRemises;
  final int gains;

  /// Espèces reçues des clients, dont [especesARemettre] dues au restaurant.
  final int especesEncaissees;
  final int especesARemettre;
  factory GainsLivreur.fromJson(Json j) => GainsLivreur(
    livreurId: j['livreurId'] as String,
    livreurNom: j['livreurNom'] as String?,
    livreurTelephone: j['livreurTelephone'] as String?,
    courses: j['courses'] as int? ?? 0,
    nonRemises: j['nonRemises'] as int? ?? 0,
    gains: j['gains'] as int? ?? 0,
    especesEncaissees: j['especesEncaissees'] as int? ?? 0,
    especesARemettre: j['especesARemettre'] as int? ?? 0,
  );
}

class GainsLivreurs {
  const GainsLivreurs({this.total = 0, this.parLivreur = const []});
  final int total;
  final List<GainsLivreur> parLivreur;
  factory GainsLivreurs.fromJson(Json j) =>
      GainsLivreurs(total: j['total'] as int? ?? 0, parLivreur: _liste(j['parLivreur'], GainsLivreur.fromJson));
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
    this.signalements = const [],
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

  /// Motifs des signalements à examiner (vue admin seulement).
  final List<MotifSignalement> signalements;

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
      signalements: _motifs(j['signalements']),
    );
  }
}

class PageAvis {
  const PageAvis({
    required this.page,
    this.noteMoyenne,
    this.repartition = const {},
    this.monAvis,
    this.peutNoter = false,
  });
  final PageResultat<Avis> page;
  final double? noteMoyenne;

  /// Nombre d'avis par note (1 à 5).
  final Map<int, int> repartition;
  final Avis? monAvis;

  /// Vrai si la personne connectée a une commande terminée dans ce restaurant.
  final bool peutNoter;

  factory PageAvis.fromJson(Json j) => PageAvis(
    page: PageResultat.fromJson(j, Avis.fromJson),
    noteMoyenne: (j['noteMoyenne'] as num?)?.toDouble(),
    repartition: {
      for (final e in ((j['repartition'] as Json?) ?? const {}).entries) int.parse(e.key): (e.value as num).toInt(),
    },
    monAvis: j['monAvis'] == null ? null : Avis.fromJson(j['monAvis'] as Json),
    peutNoter: j['peutNoter'] as bool? ?? false,
  );
}

enum CibleCommentaire with ValeurApi {
  plat('plat'),
  livraison('livraison');

  const CibleCommentaire(this.valeur);
  @override
  final String valeur;
  static CibleCommentaire depuis(Object? v) => _enum(values, v);
}

enum MotifSignalement with ValeurApi {
  insulte('insulte'),
  mensonge('mensonge'),
  publicite('publicite'),
  donneePersonnelle('donnee_personnelle'),
  autre('autre');

  const MotifSignalement(this.valeur);
  @override
  final String valeur;
  static MotifSignalement depuis(Object? v) => _enum(values, v);
}

List<MotifSignalement> _motifs(Object? v) => (v as List? ?? const []).map(MotifSignalement.depuis).toList();

/// Ce qu'on peut signaler ; un livreur conteste sa note de la même façon.
enum TypeContenuAvis with ValeurApi {
  avis('avis'),
  commentaire('commentaire'),
  noteLivreur('note_livreur');

  const TypeContenuAvis(this.valeur);
  @override
  final String valeur;
}

/// Commentaire d'un plat ou de la livraison, avec ses réponses (un seul niveau).
class Commentaire {
  const Commentaire({
    required this.id,
    required this.restaurantId,
    required this.cible,
    required this.auteurId,
    required this.texte,
    required this.creeLe,
    this.statut = StatutAvis.publie,
    this.platId,
    this.platNom,
    this.parentId,
    this.auteurNom,
    this.parRestaurant = false,
    this.modifie = false,
    this.nombreJaime = 0,
    this.jaime = false,
    this.reponses = const [],
    this.signalements = const [],
  });

  final String id;
  final String restaurantId;
  final CibleCommentaire cible;
  final String auteurId;
  final String texte;
  final DateTime creeLe;
  final StatutAvis statut;
  final String? platId;
  final String? platNom;
  final String? parentId;
  final String? auteurNom;

  /// Écrit par le restaurant lui-même : son nom et un badge remplacent celui de la personne.
  final bool parRestaurant;
  final bool modifie;
  final int nombreJaime;
  final bool jaime;
  final List<Commentaire> reponses;
  final List<MotifSignalement> signalements;

  factory Commentaire.fromJson(Json j) => Commentaire(
    id: j['id'] as String,
    restaurantId: j['restaurantId'] as String,
    cible: CibleCommentaire.depuis(j['cible']),
    auteurId: j['auteurId'] as String,
    texte: j['texte'] as String,
    creeLe: DateTime.parse(j['creeLe'] as String),
    statut: StatutAvis.depuis(j['statut']),
    platId: j['platId'] as String?,
    platNom: j['platNom'] as String?,
    parentId: j['parentId'] as String?,
    auteurNom: j['auteurNom'] as String?,
    parRestaurant: j['auteurType'] == 'restaurant',
    modifie: j['modifie'] as bool? ?? false,
    nombreJaime: j['nombreJaime'] as int? ?? 0,
    jaime: j['jaime'] as bool? ?? false,
    reponses: _liste(j['reponses'], Commentaire.fromJson),
    signalements: _motifs(j['signalements']),
  );

  Commentaire avec({
    String? texte,
    StatutAvis? statut,
    bool? modifie,
    int? nombreJaime,
    bool? jaime,
    List<Commentaire>? reponses,
    List<MotifSignalement>? signalements,
  }) => Commentaire(
    id: id,
    restaurantId: restaurantId,
    cible: cible,
    auteurId: auteurId,
    texte: texte ?? this.texte,
    creeLe: creeLe,
    statut: statut ?? this.statut,
    platId: platId,
    platNom: platNom,
    parentId: parentId,
    auteurNom: auteurNom,
    parRestaurant: parRestaurant,
    modifie: modifie ?? this.modifie,
    nombreJaime: nombreJaime ?? this.nombreJaime,
    jaime: jaime ?? this.jaime,
    reponses: reponses ?? this.reponses,
    signalements: signalements ?? this.signalements,
  );
}

class PageCommentaires {
  const PageCommentaires({required this.page, this.peutCommenter = false});
  final PageResultat<Commentaire> page;

  /// Vrai si la personne connectée a commandé ce plat, ou reçu une livraison du restaurant.
  final bool peutCommenter;

  factory PageCommentaires.fromJson(Json j) => PageCommentaires(
    page: PageResultat.fromJson(j, Commentaire.fromJson),
    peutCommenter: j['peutCommenter'] as bool? ?? false,
  );
}

/// Note donnée par un restaurant au livreur d'une course terminée.
class NoteLivreur {
  const NoteLivreur({
    required this.id,
    required this.courseId,
    required this.commandeId,
    required this.restaurantId,
    required this.livreurId,
    required this.note,
    required this.creeLe,
    this.statut = StatutAvis.publie,
    this.restaurantNom,
    this.livreurNom,
    this.commentaire,
    this.signalements = const [],
  });

  final String id;
  final String courseId;
  final String commandeId;
  final String restaurantId;
  final String livreurId;
  final int note;
  final DateTime creeLe;
  final StatutAvis statut;
  final String? restaurantNom;
  final String? livreurNom;
  final String? commentaire;
  final List<MotifSignalement> signalements;

  factory NoteLivreur.fromJson(Json j) => NoteLivreur(
    id: j['id'] as String,
    courseId: j['courseId'] as String,
    commandeId: j['commandeId'] as String,
    restaurantId: j['restaurantId'] as String,
    livreurId: j['livreurId'] as String,
    note: j['note'] as int,
    creeLe: DateTime.parse(j['creeLe'] as String),
    statut: StatutAvis.depuis(j['statut']),
    restaurantNom: j['restaurantNom'] as String?,
    livreurNom: j['livreurNom'] as String?,
    commentaire: j['commentaire'] as String?,
    signalements: _motifs(j['signalements']),
  );
}

/// Notes reçues par le livreur connecté.
class MesNotes {
  const MesNotes({this.noteMoyenne, this.nombreNotes = 0, this.elements = const []});
  final double? noteMoyenne;
  final int nombreNotes;
  final List<NoteLivreur> elements;

  factory MesNotes.fromJson(Json j) => MesNotes(
    noteMoyenne: (j['noteMoyenne'] as num?)?.toDouble(),
    nombreNotes: j['nombreNotes'] as int? ?? 0,
    elements: _liste(j['elements'], NoteLivreur.fromJson),
  );
}

class MoyenneLivreur {
  const MoyenneLivreur({required this.livreurId, required this.noteMoyenne, required this.nombreNotes});
  final String livreurId;
  final double noteMoyenne;
  final int nombreNotes;

  factory MoyenneLivreur.fromJson(Json j) => MoyenneLivreur(
    livreurId: j['livreurId'] as String,
    noteMoyenne: (j['noteMoyenne'] as num).toDouble(),
    nombreNotes: j['nombreNotes'] as int,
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
    this.bonsRestaurants = 0,
    this.bonsPlateforme = 0,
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

  /// Bons de retard utilisés, payés par le restaurant en faute ou par la plateforme (admin seulement).
  final int bonsRestaurants;
  final int bonsPlateforme;

  /// Chiffre d'affaires moins [commissions] et [bonsRestaurants].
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
    bonsRestaurants: j['bonsRestaurants'] as int? ?? 0,
    bonsPlateforme: j['bonsPlateforme'] as int? ?? 0,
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
