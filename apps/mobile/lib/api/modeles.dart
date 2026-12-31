// Modèles de l'API v1 (packages/contracts/openapi/api-v1.yaml).
// Montants en XAF entiers, dates ISO 8601 UTC, téléphones E.164.

typedef Json = Map<String, dynamic>;

T? _opt<T>(Object? v, T Function(Object) f) => v == null ? null : f(v);
List<T> _liste<T>(Object? v, T Function(Json) f) => (v as List? ?? const []).map((e) => f(e as Json)).toList();
List<String> _chaines(Object? v) => (v as List? ?? const []).cast<String>();
Json _sansNuls(Json m) => m..removeWhere((_, v) => v == null);

/// Enum dont la valeur transmise diffère du nom Dart.
mixin ValeurApi on Enum {
  String get valeur;
}

E _enum<E extends ValeurApi>(List<E> valeurs, Object? v) =>
    valeurs.firstWhere((e) => e.valeur == v, orElse: () => throw FormatException('Valeur inconnue : $v'));

enum Role with ValeurApi {
  client,
  restaurateur,
  livreur,
  admin;

  @override
  String get valeur => name;
  static Role depuis(Object? v) => _enum(values, v);

  /// Tout compte est d'abord client (même règle que le serveur), puis a ses rôles en plus.
  static List<Role> avecClient(Iterable<Role> roles) => values.where((r) => r == client || roles.contains(r)).toList();
}

enum Langue with ValeurApi {
  fr,
  en;

  @override
  String get valeur => name;
  static Langue depuis(Object? v) => _enum(values, v);
}

/// Version en vigueur des conditions et de la politique de confidentialité (textes dans `ecrans/regles.dart`).
/// Même valeur que `VERSION_CONDITIONS` côté serveur : la changer redemande l'accord de tout le monde.
const versionConditions = '2027-01-01';

class Utilisateur {
  const Utilisateur({
    required this.id,
    required this.nom,
    required this.roles,
    required this.langue,
    this.telephone,
    this.email,
    this.photoUrl,
    this.quartier,
    this.adresse,
    this.conditionsVersion,
  });

  final String id;
  final String nom;
  final List<Role> roles;
  final Langue langue;
  final String? telephone;
  final String? email;

  /// Photo de profil (URL https ou image envoyée sur la plateforme).
  final String? photoUrl;

  /// Quartier habituel (code) et point de repère, pour préremplir les livraisons.
  final String? quartier;
  final String? adresse;

  /// Dernière version des conditions acceptée ; `null` si l'accord n'a pas été donné.
  final String? conditionsVersion;

  factory Utilisateur.fromJson(Json j) => Utilisateur(
    id: j['id'] as String,
    nom: j['nom'] as String,
    roles: Role.avecClient((j['roles'] as List).map(Role.depuis)),
    langue: Langue.depuis(j['langue']),
    telephone: j['telephone'] as String?,
    email: j['email'] as String?,
    photoUrl: j['photoUrl'] as String?,
    quartier: j['quartier'] as String?,
    adresse: j['adresse'] as String?,
    conditionsVersion: j['conditionsVersion'] as String?,
  );

  Json toJson() => _sansNuls({
    'id': id,
    'nom': nom,
    'roles': roles.map((r) => r.valeur).toList(),
    'langue': langue.valeur,
    'telephone': telephone,
    'email': email,
    'photoUrl': photoUrl,
    'quartier': quartier,
    'adresse': adresse,
    'conditionsVersion': conditionsVersion,
  });

  /// Copie modifiée (mode démo) ; les champs absents restent inchangés.
  Utilisateur avec({
    String? nom,
    List<Role>? roles,
    Langue? langue,
    String? telephone,
    String? photoUrl,
    String? quartier,
    String? adresse,
    String? conditionsVersion,
  }) => Utilisateur(
    id: id,
    nom: nom ?? this.nom,
    roles: roles ?? this.roles,
    langue: langue ?? this.langue,
    telephone: telephone ?? this.telephone,
    email: email,
    photoUrl: photoUrl ?? this.photoUrl,
    quartier: quartier ?? this.quartier,
    adresse: adresse ?? this.adresse,
    conditionsVersion: conditionsVersion ?? this.conditionsVersion,
  );

  /// Rôle qui détermine l'espace ouvert à la connexion (admin > restaurateur > livreur > client).
  Role get rolePrincipal {
    for (final r in const [Role.admin, Role.restaurateur, Role.livreur]) {
      if (roles.contains(r)) return r;
    }
    return Role.client;
  }
}

class Session {
  const Session({
    required this.jetonAcces,
    required this.jetonRafraichissement,
    required this.expireDans,
    required this.utilisateur,
  });

  final String jetonAcces;
  final String jetonRafraichissement;
  final int expireDans;
  final Utilisateur utilisateur;

  factory Session.fromJson(Json j) => Session(
    jetonAcces: j['jetonAcces'] as String,
    jetonRafraichissement: j['jetonRafraichissement'] as String,
    expireDans: j['expireDans'] as int,
    utilisateur: Utilisateur.fromJson(j['utilisateur'] as Json),
  );

  Json toJson() => {
    'jetonAcces': jetonAcces,
    'jetonRafraichissement': jetonRafraichissement,
    'expireDans': expireDans,
    'utilisateur': utilisateur.toJson(),
  };
}

class PageResultat<T> {
  const PageResultat({required this.elements, required this.page, required this.taillePage, required this.total});

  final List<T> elements;
  final int page;
  final int taillePage;
  final int total;

  bool get aSuite => page * taillePage < total;

  factory PageResultat.fromJson(Json j, T Function(Json) f) => PageResultat(
    elements: _liste(j['elements'], f),
    page: j['page'] as int,
    taillePage: j['taillePage'] as int,
    total: j['total'] as int,
  );
}

class Categorie {
  const Categorie({required this.code, required this.libelleFr, required this.libelleEn});

  final String code;
  final String libelleFr;
  final String libelleEn;

  String libelle(String langue) => langue == 'en' ? libelleEn : libelleFr;

  factory Categorie.fromJson(Json j) {
    final l = j['libelle'] as Json? ?? const {};
    return Categorie(
      code: j['code'] as String,
      libelleFr: l['fr'] as String? ?? j['code'] as String,
      libelleEn: l['en'] as String? ?? l['fr'] as String? ?? j['code'] as String,
    );
  }
}

class Categories {
  const Categories({required this.quartiers, required this.cuisines});
  final List<Categorie> quartiers;
  final List<Categorie> cuisines;

  factory Categories.fromJson(Json j) => Categories(
    quartiers: _liste(j['quartiers'], Categorie.fromJson),
    cuisines: _liste(j['cuisines'], Categorie.fromJson),
  );
}

/// Prix minimum d'une réservation, et part de la plateforme sur chacune (FCFA). Mêmes valeurs que
/// `PRIX_RESERVATION_MIN` et `COMMISSION_RESERVATION` côté serveur.
const prixReservationMin = 500;
const commissionReservation = 200;

/// Type de table créé par le restaurant : le prix vaut pour toute la réservation, quel que soit le
/// nombre de personnes.
class TypeTable {
  const TypeTable({this.id, required this.nom, required this.prix, required this.places, this.placesRestantes});

  /// Absent tant que le serveur ne l'a pas enregistré.
  final String? id;
  final String nom;
  final int prix;

  /// Personnes accueillies à la même heure à ce type de table.
  final int places;

  /// Dans un créneau seulement.
  final int? placesRestantes;

  factory TypeTable.fromJson(Json j) => TypeTable(
    id: j['id'] as String?,
    nom: j['nom'] as String,
    prix: j['prix'] as int,
    places: j['places'] as int,
    placesRestantes: j['placesRestantes'] as int?,
  );

  Json toJson() => _sansNuls({'id': id, 'nom': nom, 'prix': prix, 'places': places});
}

/// Tranche horaire réservable, certains jours de la semaine (1 = lundi).
class TrancheReservation {
  const TrancheReservation({required this.jours, required this.debut, required this.fin});
  final List<int> jours;
  final String debut; // HH:mm
  final String fin;

  factory TrancheReservation.fromJson(Json j) =>
      TrancheReservation(jours: (j['jours'] as List).cast<int>(), debut: j['debut'] as String, fin: j['fin'] as String);

  Json toJson() => {'jours': jours, 'debut': debut, 'fin': fin};
}

class Services {
  const Services({
    this.livraison = false,
    this.emporter = false,
    this.reservation = false,
    this.fraisLivraison = 0,
    this.zoneLivraison = const [],
    this.placesParCreneau,
    this.dureeCreneauMinutes,
    this.delaiPreparationMinutes = 20,
    this.typesTable = const [],
    this.tranchesReservation = const [],
  });

  final bool livraison;
  final bool emporter;
  final bool reservation;
  final int fraisLivraison;
  final List<String> zoneLivraison;
  final int? placesParCreneau;
  final int? dureeCreneauMinutes;

  /// Délai de préparation annoncé par le restaurant (20 min par défaut).
  final int delaiPreparationMinutes;

  /// Vide : une seule table « Standard » au prix minimum.
  final List<TypeTable> typesTable;

  /// Vide : créneaux calculés depuis les horaires d'ouverture.
  final List<TrancheReservation> tranchesReservation;

  factory Services.fromJson(Json? j) {
    j ??= const {};
    return Services(
      livraison: j['livraison'] as bool? ?? false,
      emporter: j['emporter'] as bool? ?? false,
      reservation: j['reservation'] as bool? ?? false,
      fraisLivraison: j['fraisLivraison'] as int? ?? 0,
      zoneLivraison: _chaines(j['zoneLivraison']),
      placesParCreneau: j['placesParCreneau'] as int?,
      dureeCreneauMinutes: j['dureeCreneauMinutes'] as int?,
      delaiPreparationMinutes: j['delaiPreparationMinutes'] as int? ?? 20,
      typesTable: _liste(j['typesTable'], TypeTable.fromJson),
      tranchesReservation: _liste(j['tranchesReservation'], TrancheReservation.fromJson),
    );
  }

  Json toJson() => _sansNuls({
    'livraison': livraison,
    'emporter': emporter,
    'reservation': reservation,
    'fraisLivraison': fraisLivraison,
    'zoneLivraison': zoneLivraison,
    'placesParCreneau': placesParCreneau,
    'dureeCreneauMinutes': dureeCreneauMinutes,
    'delaiPreparationMinutes': delaiPreparationMinutes,
    'typesTable': [for (final t in typesTable) t.toJson()],
    'tranchesReservation': [for (final t in tranchesReservation) t.toJson()],
  });
}

class Horaire {
  const Horaire({required this.jour, required this.ouverture, required this.fermeture});
  final int jour; // 1 = lundi
  final String ouverture;
  final String fermeture;

  factory Horaire.fromJson(Json j) =>
      Horaire(jour: j['jour'] as int, ouverture: j['ouverture'] as String, fermeture: j['fermeture'] as String);
}

enum StatutRestaurant with ValeurApi {
  enAttente('en_attente'),
  valide('valide'),
  suspendu('suspendu'),
  refuse('refuse');

  const StatutRestaurant(this.valeur);
  @override
  final String valeur;
  static StatutRestaurant depuis(Object? v) => _enum(values, v);
}

/// Coordonnées GPS (WGS 84).
class Position {
  const Position(this.lat, this.lng);
  final double lat;
  final double lng;
  factory Position.fromJson(Json j) => Position((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble());
  Json toJson() => {'lat': lat, 'lng': lng};

  @override
  bool operator ==(Object other) => other is Position && other.lat == lat && other.lng == lng;
  @override
  int get hashCode => Object.hash(lat, lng);
}

class RestaurantResume {
  const RestaurantResume({
    required this.id,
    required this.nom,
    required this.quartier,
    required this.cuisines,
    required this.services,
    required this.ouvertMaintenant,
    this.photoUrl,
    this.prixMoyen,
    this.noteMoyenne,
    this.nombreAvis,
    this.position,
  });

  final String id;
  final String nom;
  final String quartier;
  final List<String> cuisines;
  final Services services;
  final bool ouvertMaintenant;
  final String? photoUrl;
  final int? prixMoyen;
  final double? noteMoyenne;
  final int? nombreAvis;

  /// Place du restaurant sur la carte ; absente tant que le restaurateur ne l'a pas indiquée.
  final Position? position;

  factory RestaurantResume.fromJson(Json j) => RestaurantResume(
    id: j['id'] as String,
    nom: j['nom'] as String,
    quartier: j['quartier'] as String,
    cuisines: _chaines(j['cuisines']),
    services: Services.fromJson(j['services'] as Json?),
    ouvertMaintenant: j['ouvertMaintenant'] as bool,
    photoUrl: j['photoUrl'] as String?,
    prixMoyen: j['prixMoyen'] as int?,
    noteMoyenne: _opt(j['noteMoyenne'], (v) => (v as num).toDouble()),
    nombreAvis: j['nombreAvis'] as int?,
    position: _opt(j['position'], (v) => Position.fromJson(v as Json)),
  );

  /// Champs du résumé seulement (pour garder le panier sur l'appareil).
  Json toJsonResume() => _sansNuls({
    'id': id,
    'nom': nom,
    'quartier': quartier,
    'cuisines': cuisines,
    'services': services.toJson(),
    'ouvertMaintenant': ouvertMaintenant,
    'photoUrl': photoUrl,
    'prixMoyen': prixMoyen,
    'noteMoyenne': noteMoyenne,
    'nombreAvis': nombreAvis,
    'position': position?.toJson(),
  });
}

/// Fiche complète ; [carte] est rempli par `lireRestaurant`.
class Restaurant extends RestaurantResume {
  const Restaurant({
    required super.id,
    required super.nom,
    required super.quartier,
    required super.cuisines,
    required super.services,
    required super.ouvertMaintenant,
    super.photoUrl,
    super.prixMoyen,
    super.noteMoyenne,
    super.nombreAvis,
    super.position,
    this.description,
    this.adresse,
    this.telephone,
    this.photos = const [],
    this.videoUrl,
    this.horaires = const [],
    this.statut,
    this.proprietaireId,
    this.carte = const [],
    this.logoUrl,
    this.whatsapp,
    this.email,
    this.responsable = const ResponsableRestaurant(),
    this.niu,
    this.rccm,
    this.encaissement,
  });

  final String? description;
  final String? adresse;
  final String? telephone;
  final List<String> photos;

  /// Vidéo de présentation, facultative.
  final String? videoUrl;
  final List<Horaire> horaires;
  final StatutRestaurant? statut;
  final String? proprietaireId;
  final List<Plat> carte;
  final String? logoUrl;
  final String? whatsapp;
  final String? email;

  /// Réservés au propriétaire et à l'admin (le serveur ne les envoie pas aux clients).
  final ResponsableRestaurant responsable;
  final String? niu;
  final String? rccm;
  final CompteMobileMoney? encaissement;

  factory Restaurant.fromJson(Json j) {
    final r = RestaurantResume.fromJson(j);
    return Restaurant(
      id: r.id,
      nom: r.nom,
      quartier: r.quartier,
      cuisines: r.cuisines,
      services: r.services,
      ouvertMaintenant: r.ouvertMaintenant,
      photoUrl: r.photoUrl,
      prixMoyen: r.prixMoyen,
      noteMoyenne: r.noteMoyenne,
      nombreAvis: r.nombreAvis,
      position: r.position,
      description: j['description'] as String?,
      adresse: j['adresse'] as String?,
      telephone: j['telephone'] as String?,
      photos: _chaines(j['photos']),
      videoUrl: j['videoUrl'] as String?,
      horaires: _liste(j['horaires'], Horaire.fromJson),
      statut: _opt(j['statut'], StatutRestaurant.depuis),
      proprietaireId: j['proprietaireId'] as String?,
      carte: _liste(j['carte'], Plat.fromJson),
      logoUrl: j['logoUrl'] as String?,
      whatsapp: j['whatsapp'] as String?,
      email: j['email'] as String?,
      responsable: ResponsableRestaurant.fromJson(j['responsable'] as Json? ?? const {}),
      niu: (j['infosLegales'] as Json?)?['niu'] as String?,
      rccm: (j['infosLegales'] as Json?)?['rccm'] as String?,
      encaissement: _opt(j['encaissement'], (v) => CompteMobileMoney.fromJson(v as Json)),
    );
  }
}

/// Personne qui gère le restaurant.
class ResponsableRestaurant {
  const ResponsableRestaurant({this.nom, this.fonction, this.numeroCni});
  final String? nom;

  /// `proprietaire` ou `gerant`.
  final String? fonction;
  final String? numeroCni;

  factory ResponsableRestaurant.fromJson(Json j) => ResponsableRestaurant(
    nom: j['nom'] as String?,
    fonction: j['fonction'] as String?,
    numeroCni: j['numeroCni'] as String?,
  );

  Json toJson() => {'nom': nom, 'fonction': fonction, 'numeroCni': numeroCni};
}

/// Opérateurs Mobile Money du Cameroun.
enum OperateurMobileMoney with ValeurApi {
  mtn('mtn'),
  orange('orange');

  const OperateurMobileMoney(this.valeur);
  @override
  final String valeur;
  static OperateurMobileMoney depuis(Object? v) => values.firstWhere((o) => o.valeur == v, orElse: () => mtn);
}

/// Compte Mobile Money : encaissement d'un restaurant ou gains d'un livreur.
class CompteMobileMoney {
  const CompteMobileMoney({required this.operateur, required this.numero, this.titulaire});
  final OperateurMobileMoney operateur;
  final String numero;
  final String? titulaire;

  factory CompteMobileMoney.fromJson(Json j) => CompteMobileMoney(
    operateur: OperateurMobileMoney.depuis(j['operateur']),
    numero: j['numero'] as String,
    titulaire: j['titulaire'] as String?,
  );

  Json toJson() => _sansNuls({'operateur': operateur.valeur, 'numero': numero, 'titulaire': titulaire});
}

class Plat {
  const Plat({
    required this.id,
    required this.restaurantId,
    required this.nom,
    required this.prix,
    required this.disponible,
    this.description,
    this.categorie,
    this.photoUrl,
  });

  final String id;
  final String restaurantId;
  final String nom;
  final int prix;
  final bool disponible;
  final String? description;
  final String? categorie; // entree | plat | boisson | dessert
  final String? photoUrl;

  factory Plat.fromJson(Json j) => Plat(
    id: j['id'] as String,
    restaurantId: j['restaurantId'] as String,
    nom: j['nom'] as String,
    prix: j['prix'] as int,
    disponible: j['disponible'] as bool? ?? true,
    description: j['description'] as String?,
    categorie: j['categorie'] as String?,
    photoUrl: j['photoUrl'] as String?,
  );

  Json toJson() => _sansNuls({
    'id': id,
    'restaurantId': restaurantId,
    'nom': nom,
    'prix': prix,
    'disponible': disponible,
    'description': description,
    'categorie': categorie,
    'photoUrl': photoUrl,
  });
}

class ResultatPlat {
  const ResultatPlat({required this.plat, required this.restaurant});
  final Plat plat;
  final RestaurantResume restaurant;

  factory ResultatPlat.fromJson(Json j) => ResultatPlat(
    plat: Plat.fromJson(j['plat'] as Json),
    restaurant: RestaurantResume.fromJson(j['restaurant'] as Json),
  );
}

enum ModeCommande with ValeurApi {
  surPlace('sur_place'),
  emporter('emporter'),
  livraison('livraison');

  const ModeCommande(this.valeur);
  @override
  final String valeur;
  static ModeCommande depuis(Object? v) => _enum(values, v);
}

enum ModePaiement with ValeurApi {
  especes('especes'),
  mobileMoney('mobile_money');

  const ModePaiement(this.valeur);
  @override
  final String valeur;
  static ModePaiement depuis(Object? v) => _enum(values, v);
}

enum StatutCommande with ValeurApi {
  recue('recue'),
  acceptee('acceptee'),
  refusee('refusee'),
  enPreparation('en_preparation'),
  prete('prete'),
  enRoute('en_route'),
  livree('livree'),
  servie('servie'),
  annulee('annulee'),

  /// Livraison close sans le code du client (absent, refus du code ou repas gardé).
  nonRemise('non_remise');

  const StatutCommande(this.valeur);
  @override
  final String valeur;
  static StatutCommande depuis(Object? v) => _enum(values, v);

  bool get estFinal => const {refusee, livree, servie, annulee, nonRemise}.contains(this);
}

enum StatutPaiementCommande with ValeurApi {
  enAttente('en_attente'),
  reussi('reussi'),
  echoue('echoue'),
  rembourse('rembourse'),
  aEncaisser('a_encaisser');

  const StatutPaiementCommande(this.valeur);
  @override
  final String valeur;
  static StatutPaiementCommande depuis(Object? v) => _enum(values, v);
}

class AdresseLivraison {
  const AdresseLivraison({
    required this.quartier,
    required this.adresse,
    required this.telephone,
    this.indications,
    this.position,
  });
  final String quartier;
  final String adresse;
  final String telephone;
  final String? indications;
  final Position? position;

  factory AdresseLivraison.fromJson(Json j) => AdresseLivraison(
    quartier: j['quartier'] as String,
    adresse: j['adresse'] as String,
    telephone: j['telephone'] as String,
    indications: j['indications'] as String?,
    position: _opt(j['position'], (v) => Position.fromJson(v as Json)),
  );

  Json toJson() => _sansNuls({
    'quartier': quartier,
    'adresse': adresse,
    'telephone': telephone,
    'indications': indications,
    'position': position?.toJson(),
  });
}

class LigneSaisie {
  const LigneSaisie({required this.platId, required this.quantite, this.note});
  final String platId;
  final int quantite;
  final String? note;
  Json toJson() => _sansNuls({'platId': platId, 'quantite': quantite, 'note': note});
}

/// Droit de payer en espèces : une fois tous les [achatsRequis] achats payés en ligne et reçus.
class EtatEspeces {
  const EtatEspeces({
    required this.disponible,
    this.achatsRequis = 0,
    this.achatsManquants = 0,
    this.nonRemises = false,
  });
  final bool disponible;

  /// 0 : espèces toujours permises.
  final int achatsRequis;
  final int achatsManquants;

  /// Refusées à cause de livraisons non remises.
  final bool nonRemises;

  factory EtatEspeces.fromJson(Json j) => EtatEspeces(
    disponible: j['disponible'] as bool,
    achatsRequis: j['achatsRequis'] as int? ?? 0,
    achatsManquants: j['achatsManquants'] as int? ?? 0,
    nonRemises: j['raison'] == 'non_remises',
  );
}

class CommandeSaisie {
  const CommandeSaisie({
    required this.restaurantId,
    required this.mode,
    required this.modePaiement,
    required this.lignes,
    this.livraison,
    this.table,
    this.bonId,
  });

  final String restaurantId;
  final ModeCommande mode;
  final ModePaiement modePaiement;
  final List<LigneSaisie> lignes;
  final AdresseLivraison? livraison;
  final String? table;

  /// Bon de retard à déduire (Mobile Money seulement).
  final String? bonId;

  Json toJson() => _sansNuls({
    'restaurantId': restaurantId,
    'mode': mode.valeur,
    'modePaiement': modePaiement.valeur,
    'lignes': lignes.map((l) => l.toJson()).toList(),
    'livraison': livraison?.toJson(),
    'table': table,
    'bonId': bonId,
  });
}

class LigneCommande {
  const LigneCommande({
    required this.platId,
    required this.nom,
    required this.prixUnitaire,
    required this.quantite,
    this.note,
  });
  final String platId;
  final String nom;
  final int prixUnitaire;
  final int quantite;
  final String? note;

  int get total => prixUnitaire * quantite;

  factory LigneCommande.fromJson(Json j) => LigneCommande(
    platId: j['platId'] as String,
    nom: j['nom'] as String? ?? '',
    prixUnitaire: j['prixUnitaire'] as int? ?? 0,
    quantite: j['quantite'] as int? ?? 1,
    note: j['note'] as String?,
  );
}

class EtapeCommande {
  const EtapeCommande({required this.statut, required this.le, this.motif});
  final StatutCommande statut;
  final DateTime le;
  final String? motif;

  factory EtapeCommande.fromJson(Json j) => EtapeCommande(
    statut: StatutCommande.depuis(j['statut']),
    le: DateTime.parse(j['le'] as String),
    motif: j['motif'] as String?,
  );
}

/// Minutes de retard d'une livraison, réparties entre le restaurant et le livreur.
class RetardCommande {
  const RetardCommande({required this.minutes, required this.restaurant, required this.livreur});
  final int minutes;
  final int restaurant;
  final int livreur;

  factory RetardCommande.fromJson(Json j) => RetardCommande(
    minutes: j['minutes'] as int,
    restaurant: j['restaurantMinutes'] as int,
    livreur: j['livreurMinutes'] as int,
  );
}

class Commande {
  const Commande({
    required this.id,
    required this.numero,
    required this.restaurantId,
    required this.clientId,
    required this.mode,
    required this.modePaiement,
    required this.statut,
    required this.lignes,
    required this.sousTotal,
    required this.fraisLivraison,
    required this.total,
    required this.creeLe,
    this.restaurantNom,
    this.statutPaiement,
    this.livraison,
    this.historique = const [],
    this.trajetMinutes,
    this.preparationMinutes,
    this.preteVers,
    this.promiseLe,
    this.arriveeVers,
    this.annulableLe,
    this.retard,
    this.reduction = 0,
  });

  final String id;
  final String numero;
  final String restaurantId;
  final String clientId;
  final ModeCommande mode;
  final ModePaiement modePaiement;
  final StatutCommande statut;
  final List<LigneCommande> lignes;
  final int sousTotal;
  final int fraisLivraison;
  final int total;

  /// Bon de retard du client, déjà déduit de [total] ; le restaurant touche quand même le prix entier.
  final int reduction;
  final DateTime creeLe;
  final String? restaurantNom;
  final StatutPaiementCommande? statutPaiement;
  final AdresseLivraison? livraison;
  final List<EtapeCommande> historique;

  /// Trajet estimé du restaurant au client (livraison).
  final int? trajetMinutes;

  /// À partir de l'acceptation : temps choisi par le restaurant et heure où le plat doit être prêt.
  final int? preparationMinutes;
  final DateTime? preteVers;

  /// Première heure annoncée au client, puis fin de la fourchette actuelle.
  final DateTime? promiseLe;
  final DateTime? arriveeVers;

  /// Commande acceptée mais pas commencée : le client peut l'annuler à partir de cette heure.
  final DateTime? annulableLe;

  /// Livrée en retard ; reçu par le restaurateur et l'admin seulement.
  final RetardCommande? retard;

  factory Commande.fromJson(Json j) => Commande(
    id: j['id'] as String,
    numero: j['numero'] as String,
    restaurantId: j['restaurantId'] as String,
    clientId: j['clientId'] as String,
    mode: ModeCommande.depuis(j['mode']),
    modePaiement: ModePaiement.depuis(j['modePaiement']),
    statut: StatutCommande.depuis(j['statut']),
    lignes: _liste(j['lignes'], LigneCommande.fromJson),
    sousTotal: j['sousTotal'] as int,
    fraisLivraison: j['fraisLivraison'] as int,
    total: j['total'] as int,
    creeLe: DateTime.parse(j['creeLe'] as String),
    restaurantNom: j['restaurantNom'] as String?,
    statutPaiement: _opt(j['statutPaiement'], StatutPaiementCommande.depuis),
    livraison: _opt(j['livraison'], (v) => AdresseLivraison.fromJson(v as Json)),
    historique: _liste(j['historique'], EtapeCommande.fromJson),
    trajetMinutes: j['trajetMinutes'] as int?,
    preparationMinutes: j['preparationMinutes'] as int?,
    preteVers: _opt(j['preteVers'], (v) => DateTime.parse(v as String)),
    promiseLe: _opt(j['promiseLe'], (v) => DateTime.parse(v as String)),
    arriveeVers: _opt(j['arriveeVers'], (v) => DateTime.parse(v as String)),
    annulableLe: _opt(j['annulableLe'], (v) => DateTime.parse(v as String)),
    retard: _opt(j['retard'], (v) => RetardCommande.fromJson(v as Json)),
    reduction: j['reduction'] as int? ?? 0,
  );
}

class Creneau {
  const Creneau({required this.heure, required this.placesRestantes, this.fin, this.typesTable = const []});
  final String heure; // HH:mm
  final String? fin;

  /// Places du type de table qui en a le plus.
  final int placesRestantes;
  final List<TypeTable> typesTable;
  factory Creneau.fromJson(Json j) => Creneau(
    heure: j['heure'] as String,
    fin: j['fin'] as String?,
    placesRestantes: j['placesRestantes'] as int,
    typesTable: _liste(j['typesTable'], TypeTable.fromJson),
  );
}

enum StatutReservation with ValeurApi {
  demandee('demandee'),
  confirmee('confirmee'),
  refusee('refusee'),
  annulee('annulee'),
  honoree('honoree'),
  absent('absent');

  const StatutReservation(this.valeur);
  @override
  final String valeur;
  static StatutReservation depuis(Object? v) => _enum(values, v);
}

class ReservationSaisie {
  const ReservationSaisie({
    required this.restaurantId,
    required this.date,
    required this.heure,
    required this.personnes,
    required this.clientNom,
    required this.clientTelephone,
    this.typeTableId,
    this.note,
  });
  final String restaurantId;
  final String date; // AAAA-MM-JJ
  final String heure; // HH:mm
  final int personnes;

  /// Au nom de qui, et à quel numéro le restaurant peut joindre le client.
  final String clientNom;
  final String clientTelephone;
  final String? typeTableId;
  final String? note;

  Json toJson() => _sansNuls({
    'restaurantId': restaurantId,
    'date': date,
    'heure': heure,
    'personnes': personnes,
    'clientNom': clientNom,
    'clientTelephone': clientTelephone,
    'typeTableId': typeTableId,
    'note': note,
  });
}

class Reservation {
  const Reservation({
    required this.id,
    required this.restaurantId,
    required this.clientId,
    required this.date,
    required this.heure,
    required this.personnes,
    required this.statut,
    this.restaurantNom,
    this.clientNom,
    this.clientTelephone,
    this.note,
    this.table,
    this.messageRestaurant,
    this.creeLe,
    this.typeTable,
    this.prix = 0,
    this.commission = 0,
    this.statutPaiement,
    this.payerAvant,
  });

  final String id;
  final String restaurantId;
  final String clientId;
  final String date;
  final String heure;
  final int personnes;
  final StatutReservation statut;
  final String? restaurantNom;
  final String? clientNom;
  final String? clientTelephone;
  final String? note;

  /// Table attribuée et message, donnés par le restaurant avec sa réponse.
  final String? table;
  final String? messageRestaurant;
  final DateTime? creeLe;

  /// Nom du type de table choisi ; prix et part de la plateforme figés à la demande.
  final String? typeTable;

  /// 0 pour les réservations gratuites d'avant.
  final int prix;
  final int commission;

  /// `null` pour une réservation gratuite.
  final StatutPaiement? statutPaiement;
  final DateTime? payerAvant;

  /// Demande à payer : le restaurant ne la voit pas encore.
  bool get aPayer =>
      statut == StatutReservation.demandee &&
      (statutPaiement == StatutPaiement.enAttente || statutPaiement == StatutPaiement.echoue);

  bool get payee => statutPaiement == StatutPaiement.reussi;
  bool get remboursee => statutPaiement == StatutPaiement.rembourse;

  /// Places encore occupées sur le créneau.
  bool get active => statut == StatutReservation.demandee || statut == StatutReservation.confirmee;

  /// Copie avec la réponse du restaurant ou l'annulation du client.
  Reservation avecStatut(StatutReservation statut, {String? table, String? message, StatutPaiement? paiement}) =>
      Reservation(
        id: id,
        restaurantId: restaurantId,
        clientId: clientId,
        date: date,
        heure: heure,
        personnes: personnes,
        statut: statut,
        restaurantNom: restaurantNom,
        clientNom: clientNom,
        clientTelephone: clientTelephone,
        note: note,
        table: table ?? this.table,
        messageRestaurant: message ?? messageRestaurant,
        creeLe: creeLe,
        typeTable: typeTable,
        prix: prix,
        commission: commission,
        statutPaiement: paiement ?? statutPaiement,
        payerAvant: payerAvant,
      );

  factory Reservation.fromJson(Json j) => Reservation(
    id: j['id'] as String,
    restaurantId: j['restaurantId'] as String,
    clientId: j['clientId'] as String,
    date: j['date'] as String,
    heure: j['heure'] as String,
    personnes: j['personnes'] as int,
    statut: StatutReservation.depuis(j['statut']),
    restaurantNom: j['restaurantNom'] as String?,
    clientNom: j['clientNom'] as String?,
    clientTelephone: j['clientTelephone'] as String?,
    note: j['note'] as String?,
    table: j['table'] as String?,
    messageRestaurant: j['messageRestaurant'] as String?,
    creeLe: _opt(j['creeLe'], (v) => DateTime.parse(v as String)),
    typeTable: j['typeTable'] as String?,
    prix: j['prix'] as int? ?? 0,
    commission: j['commission'] as int? ?? 0,
    statutPaiement: _opt(j['statutPaiement'], StatutPaiement.depuis),
    payerAvant: _opt(j['payerAvant'], (v) => DateTime.parse(v as String)),
  );
}

enum Operateur with ValeurApi {
  mtn,
  orange;

  @override
  String get valeur => name;
  static Operateur depuis(Object? v) => _enum(values, v);
}

enum StatutPaiement with ValeurApi {
  enAttente('en_attente'),
  reussi('reussi'),
  echoue('echoue'),
  rembourse('rembourse');

  const StatutPaiement(this.valeur);
  @override
  final String valeur;
  static StatutPaiement depuis(Object? v) => _enum(values, v);
}

class Paiement {
  const Paiement({
    required this.id,
    this.commandeId,
    this.reservationId,
    required this.montant,
    required this.operateur,
    required this.statut,
    this.raison,
    this.telephoneMasque,
  });

  final String id;

  /// Ce qui est payé : une commande ou une réservation.
  final String? commandeId;
  final String? reservationId;
  final int montant;
  final Operateur operateur;
  final StatutPaiement statut;
  final String? raison;
  final String? telephoneMasque;

  factory Paiement.fromJson(Json j) => Paiement(
    id: j['id'] as String,
    commandeId: j['commandeId'] as String?,
    reservationId: j['reservationId'] as String?,
    montant: j['montant'] as int,
    operateur: Operateur.depuis(j['operateur']),
    statut: StatutPaiement.depuis(j['statut']),
    raison: j['raison'] as String?,
    telephoneMasque: j['telephoneMasque'] as String?,
  );
}

enum StatutCompte with ValeurApi {
  actif('actif'),
  suspendu('suspendu');

  const StatutCompte(this.valeur);
  @override
  final String valeur;
  static StatutCompte depuis(Object? v) => _enum(values, v);
}

/// Compte vu par l'admin : le profil, plus son statut et sa date de création.
class UtilisateurAdmin {
  const UtilisateurAdmin({required this.utilisateur, required this.statut, required this.creeLe});

  final Utilisateur utilisateur;
  final StatutCompte statut;
  final DateTime creeLe;

  String get id => utilisateur.id;

  factory UtilisateurAdmin.fromJson(Json j) => UtilisateurAdmin(
    utilisateur: Utilisateur.fromJson(j),
    statut: StatutCompte.depuis(j['statut']),
    creeLe: DateTime.parse(j['creeLe'] as String),
  );

  UtilisateurAdmin avec({StatutCompte? statut, List<Role>? roles}) => UtilisateurAdmin(
    utilisateur: roles == null
        ? utilisateur
        : Utilisateur(
            id: utilisateur.id,
            nom: utilisateur.nom,
            roles: roles,
            langue: utilisateur.langue,
            telephone: utilisateur.telephone,
            email: utilisateur.email,
          ),
    statut: statut ?? this.statut,
    creeLe: creeLe,
  );
}
