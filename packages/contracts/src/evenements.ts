/**
 * Événements NATS JetStream échangés entre services.
 *
 * Sujet : `<domaine>.<entité>.<évènement>` (voir CONTRIBUTING.md).
 * Chaque message est une enveloppe `Evenement<S>` ; `id` sert de clé d'idempotence
 * (en-tête `Nats-Msg-Id`) : un consommateur qui reçoit deux fois le même `id` l'ignore.
 * Un changement incompatible d'une charge utile crée une nouvelle `version`, jamais une modification en place.
 */
import type { IsoDate, IsoDateTime, HeureLocale, MontantXaf, Role, Uuid } from './common.js';
import type {
  CibleCommentaire,
  MotifExcuse,
  MotifReclamation,
  MotifSignalement,
  ResponsableRetard,
  TypeContenuAvis,
  StatutCourse,
  StatutLivreur,
  TypeLivreur,
  TypeProbleme,
  ModeCommande,
  ModePaiement,
  Operateur,
  StatutCommande,
  StatutPaiementCommande,
  StatutReservation,
  TrancheReservation,
  TypeTable,
} from './domaine.js';

/** Flux JetStream, un par domaine émetteur. */
export const FLUX = {
  COMPTES: 'COMPTES',
  RESTAURANTS: 'RESTAURANTS',
  COMMANDES: 'COMMANDES',
  RESERVATIONS: 'RESERVATIONS',
  PAIEMENTS: 'PAIEMENTS',
  LIVRAISONS: 'LIVRAISONS',
  AVIS: 'AVIS',
  NOTIFICATIONS: 'NOTIFICATIONS',
} as const;

export interface ChargesUtiles {
  'comptes.utilisateur.cree': {
    utilisateurId: Uuid;
    roles: Role[];
    langue: 'fr' | 'en';
  };
  /** Sprint 2 : les rôles d'un utilisateur ont changé (ex. rôle `livreur` ajouté via `comptes.utilisateur.ajouter_role`). */
  'comptes.utilisateur.roles_modifies': { utilisateurId: Uuid; roles: Role[] };

  /**
   * Un utilisateur a supprimé son compte. Chaque service efface ou anonymise ce qu'il détient sur lui.
   * `restaurantIds` : restaurants dont il était propriétaire, retirés de la plateforme.
   */
  'comptes.utilisateur.supprime': { utilisateurId: Uuid; restaurantIds: Uuid[] };

  'restaurants.restaurant.soumis': { restaurantId: Uuid; proprietaireId: Uuid; nom: string };
  'restaurants.restaurant.valide': { restaurantId: Uuid; proprietaireId: Uuid; adminId: Uuid };
  'restaurants.restaurant.refuse': {
    restaurantId: Uuid;
    proprietaireId: Uuid;
    adminId: Uuid;
    motif: string;
  };
  'restaurants.restaurant.suspendu': {
    restaurantId: Uuid;
    proprietaireId: Uuid;
    adminId: Uuid;
    motif: string;
  };
  'restaurants.services.modifies': {
    restaurantId: Uuid;
    livraison: boolean;
    emporter: boolean;
    reservation: boolean;
    fraisLivraison: MontantXaf;
  };

  'commandes.commande.creee': {
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    mode: ModeCommande;
    modePaiement: ModePaiement;
    sousTotal: MontantXaf;
    fraisLivraison: MontantXaf;
    total: MontantXaf;
    commission: MontantXaf;
    /**
     * Lignes aux prix figés (sprint 2), pour la vue de lecture d'Avis et rapports.
     * Facultatif : absent des événements publiés avant le sprint 2. Les notes du client n'y sont pas.
     */
    lignes?: { platId: Uuid; nom: string; quantite: number; prixUnitaire: MontantXaf }[];
    /**
     * Bon de retard déjà déduit de `total`. `aChargeRestaurantId` : le restaurant en faute le paie ;
     * absent : la plateforme.
     */
    reduction?: { bonId: Uuid; montant: MontantXaf; aChargeRestaurantId?: Uuid };
  };
  'commandes.commande.statut_change': {
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    mode: ModeCommande;
    ancien: StatutCommande;
    nouveau: StatutCommande;
    parUtilisateurId: Uuid;
    motif?: string;
  };

  /** Le statut de paiement d'une commande a changé (événement de Paiements appliqué). Relayé en SSE. */
  'commandes.commande.paiement_change': {
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    ancien: StatutPaiementCommande;
    nouveau: StatutPaiementCommande;
  };

  /**
   * L'heure prévue a changé : `acceptation` (le restaurant a donné son temps de préparation), `ajout`
   * (il a demandé plus de temps) ou `retard` (l'heure annoncée est passée). Le client est prévenu des deux derniers.
   */
  'commandes.commande.estimation_change': {
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    mode: ModeCommande;
    cause: 'acceptation' | 'ajout' | 'retard';
    /** Heure où le plat doit être prêt. */
    preteVers: IsoDateTime;
    /** Nouvelle heure annoncée au client : livraison, ou plat prêt sans livraison. */
    arriveeVers: IsoDateTime;
  };
  /**
   * Livraison remise au client, avec son retard (0 : à l'heure). `responsable` seulement à partir du retard
   * qui donne un bon (`REGLES_RETARD.minutes`).
   */
  'commandes.livraison.mesuree': {
    commandeId: Uuid;
    courseId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    livreurId: Uuid;
    minutes: number;
    restaurantMinutes: number;
    livreurMinutes: number;
    responsable?: ResponsableRetard;
  };
  /** Bon offert au client après un grand retard ; `aCharge` : qui le paiera quand il servira. */
  'commandes.bon.offert': {
    bonId: Uuid;
    /** Commande livrée en retard. */
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    montant: MontantXaf;
    aCharge: 'restaurant' | 'plateforme';
    minutes: number;
    expireLe: IsoDateTime;
  };

  // ---- Sprint 2 ----

  'livraisons.livreur.inscrit': { livreurId: Uuid; type: TypeLivreur; restaurantId?: Uuid };
  'livraisons.livreur.statut_change': {
    livreurId: Uuid;
    ancien: StatutLivreur;
    nouveau: StatutLivreur;
    /** Absent : suspension automatique après plusieurs grands retards. */
    parUtilisateurId?: Uuid;
  };
  /** Grand retard dû au livreur. `restants` : avertissements avant la suspension (0 : suspendu ; absent : jamais suspendu). */
  'livraisons.avertissement.donne': {
    avertissementId: Uuid;
    commandeId: Uuid;
    livreurId: Uuid;
    minutes: number;
    restants?: number;
    /** Courses par jour désormais permises, si le nombre est limité. */
    coursesParJour?: number;
  };
  /** Le livreur a donné une raison (pluie, panne…) : l'admin décide. */
  'livraisons.avertissement.conteste': {
    avertissementId: Uuid;
    commandeId: Uuid;
    livreurId: Uuid;
    motif: MotifExcuse;
  };
  'livraisons.avertissement.tranche': {
    avertissementId: Uuid;
    commandeId: Uuid;
    livreurId: Uuid;
    annule: boolean;
  };
  /** Prime de ponctualité à envoyer par la plateforme sur le compte Mobile Money du livreur (Paiements). */
  'livraisons.prime.a_verser': {
    primeId: Uuid;
    livreurId: Uuid;
    montant: MontantXaf;
    livraisons: number;
  };
  'livraisons.collaboration.demandee': {
    collaborationId: Uuid;
    livreurId: Uuid;
    restaurantId: Uuid;
  };
  'livraisons.collaboration.acceptee': {
    collaborationId: Uuid;
    livreurId: Uuid;
    restaurantId: Uuid;
  };
  'livraisons.collaboration.refusee': {
    collaborationId: Uuid;
    livreurId: Uuid;
    restaurantId: Uuid;
  };
  'livraisons.collaboration.terminee': {
    collaborationId: Uuid;
    livreurId: Uuid;
    restaurantId: Uuid;
    parUtilisateurId: Uuid;
  };
  'livraisons.course.statut_change': {
    courseId: Uuid;
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    livreurId?: Uuid;
    ancien: StatutCourse | null;
    nouveau: StatutCourse;
    /** Avec `non_remise` : raison, et espèces que le livreur dit avoir encaissées. */
    probleme?: TypeProbleme;
    especesEncaissees?: MontantXaf;
    /** Auteur du changement (absent s'il est automatique) : distingue un refus du livreur d'un retrait par le restaurant. */
    parUtilisateurId?: Uuid;
  };
  /** Double confirmation : le restaurant dit avoir remis le plat ; le livreur confirme avec `recuperee`. */
  'livraisons.course.plat_remis': {
    courseId: Uuid;
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    livreurId: Uuid;
    /** Vrai si le livreur avait déjà confirmé la récupération. */
    dejaRecupere: boolean;
  };
  /** Cinquième code faux : la remise est bloquée jusqu'au déblocage par le restaurant ou l'admin. */
  'livraisons.course.code_bloque': {
    courseId: Uuid;
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    livreurId: Uuid;
  };
  /** Client absent ou refusant le code : il a jusqu'à `echeance` pour le donner. */
  'livraisons.probleme.signale': {
    courseId: Uuid;
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    livreurId: Uuid;
    type: TypeProbleme;
    echeance: IsoDateTime;
  };
  'livraisons.reclamation.ouverte': {
    reclamationId: Uuid;
    courseId: Uuid;
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    motif: MotifReclamation;
  };
  /**
   * Décision de l'admin. `annulerSignalement` : la commande ne compte plus contre le client (Commandes).
   * `rembourser` : le paiement Mobile Money est rendu en entier (Paiements).
   */
  'livraisons.reclamation.tranchee': {
    reclamationId: Uuid;
    courseId: Uuid;
    commandeId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    adminId: Uuid;
    decision: 'acceptee' | 'refusee';
    annulerSignalement: boolean;
    rembourser: boolean;
    reponse?: string;
  };

  /**
   * Gain d'une course à envoyer par la plateforme sur le compte Mobile Money du livreur (Paiements).
   * Un seul par course. Rien pour la part que le livreur a déjà gardée en espèces.
   */
  'livraisons.gain.a_verser': {
    courseId: Uuid;
    commandeId: Uuid;
    restaurantId: Uuid;
    livreurId: Uuid;
    montant: MontantXaf;
  };

  'avis.avis.publie': {
    avisId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    note: number;
    /** Moyenne et nombre d'avis publiés du restaurant après cet avis. */
    noteMoyenne: number;
    nombreAvis: number;
  };
  'avis.avis.masque': {
    avisId: Uuid;
    restaurantId: Uuid;
    adminId: Uuid;
    motif: string;
    noteMoyenne: number;
    nombreAvis: number;
  };
  'avis.reponse.publiee': { avisId: Uuid; restaurantId: Uuid; clientId: Uuid };
  /** Nouveau commentaire sur un plat ou sur la livraison, ou réponse à un commentaire (`parentAuteurId`). */
  'avis.commentaire.publie': {
    commentaireId: Uuid;
    restaurantId: Uuid;
    auteurId: Uuid;
    cible: CibleCommentaire;
    platNom?: string;
    parentAuteurId?: Uuid;
    /** Écrit par le restaurant : inutile de le prévenir. */
    parRestaurant: boolean;
  };
  /** Le restaurant a noté le livreur après une course. */
  'avis.livreur.note': {
    noteId: Uuid;
    courseId: Uuid;
    restaurantId: Uuid;
    livreurId: Uuid;
    note: number;
  };
  /** Un contenu est signalé pour la première fois depuis la dernière décision : à examiner par un admin. */
  'avis.contenu.signale': { type: TypeContenuAvis; contenuId: Uuid; motif: MotifSignalement };
  /** Un admin a retiré un contenu : son auteur est prévenu, avec le motif. */
  'avis.contenu.retire': {
    type: TypeContenuAvis;
    contenuId: Uuid;
    restaurantId: Uuid;
    auteurId: Uuid;
    motif: string;
  };

  'notifications.annonce.publiee': {
    annonceId: Uuid;
    adminId: Uuid;
    cible: 'tous' | 'client' | 'restaurateur' | 'livreur';
    titre: { fr: string; en: string };
  };

  /** Réservation payée, à confirmer par le restaurant (une demande pas encore payée n'est pas publiée). */
  'reservations.reservation.creee': {
    reservationId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    date: IsoDate;
    heure: HeureLocale;
    personnes: number;
    /** Nom du type de table, prix payé et part de la plateforme. Absents des réservations gratuites d'avant. */
    typeTable?: string;
    prix?: MontantXaf;
    commission?: MontantXaf;
  };
  'reservations.reservation.statut_change': {
    reservationId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    ancien: StatutReservation;
    nouveau: StatutReservation;
    /** `UTILISATEUR_SYSTEME` quand la plateforme refuse une demande restée sans réponse. */
    parUtilisateurId: Uuid;
    /** Vrai quand le client est remboursé en entier (refus ou annulation par le restaurant). */
    rembourse?: boolean;
  };
  /** Paiement à rendre en entier au client : consommé par Paiements. */
  'reservations.reservation.a_rembourser': {
    reservationId: Uuid;
    restaurantId: Uuid;
    clientId: Uuid;
    montant: MontantXaf;
  };

  'paiements.paiement.initie': {
    paiementId: Uuid;
    commandeId: Uuid;
    montant: MontantXaf;
    operateur: Operateur;
  };
  'paiements.paiement.reussi': {
    paiementId: Uuid;
    commandeId: Uuid;
    montant: MontantXaf;
    operateur: Operateur;
    referenceAgregateur: string;
  };
  'paiements.paiement.echoue': {
    paiementId: Uuid;
    commandeId: Uuid;
    operateur: Operateur;
    raison: string;
  };
  /** Commande payée puis refusée ou annulée : la somme entière a été rendue au client. */
  'paiements.paiement.rembourse': {
    paiementId: Uuid;
    commandeId: Uuid;
    montant: MontantXaf;
    operateur: Operateur;
  };
  /** Gain envoyé au livreur. */
  'paiements.versement.reussi': VersementLivreur & { operateur: Operateur };
  /**
   * Le livreur doit agir : aucun numéro Mobile Money (`COMPTE_MANQUANT`) ou numéro refusé. Publié une
   * fois par course ; Paiements continue d'essayer.
   */
  'paiements.versement.echoue': VersementLivreur & { raison: string };
  /** Prime de ponctualité envoyée au livreur, ou livreur à prévenir (mêmes règles que ses gains). */
  'paiements.prime.reussi': PrimeLivreur & { operateur: Operateur };
  'paiements.prime.echoue': PrimeLivreur & { raison: string };
  /** Paiement d'une réservation : mêmes étapes que celui d'une commande, sur des sujets séparés. */
  'paiements.reservation.initie': PaiementReservation;
  'paiements.reservation.reussi': PaiementReservation & { referenceAgregateur: string };
  'paiements.reservation.echoue': PaiementReservation & { raison: string };
  'paiements.reservation.rembourse': PaiementReservation;
}

export interface VersementLivreur {
  courseId: Uuid;
  commandeId: Uuid;
  livreurId: Uuid;
  montant: MontantXaf;
}

export interface PrimeLivreur {
  primeId: Uuid;
  livreurId: Uuid;
  montant: MontantXaf;
}

export interface PaiementReservation {
  paiementId: Uuid;
  reservationId: Uuid;
  montant: MontantXaf;
  operateur: Operateur;
}

/** Auteur des changements faits par la plateforme elle-même (aucun compte). */
export const UTILISATEUR_SYSTEME: Uuid = '00000000-0000-0000-0000-000000000000';

export type SujetEvenement = keyof ChargesUtiles;

export interface Evenement<S extends SujetEvenement = SujetEvenement> {
  id: Uuid;
  sujet: S;
  version: 1;
  produitLe: IsoDateTime;
  /** Identifiant de la requête HTTP d'origine (en-tête `X-Request-Id`), pour suivre un parcours de bout en bout. */
  correlationId?: string;
  donnees: ChargesUtiles[S];
}

export const SUJETS: readonly SujetEvenement[] = [
  'comptes.utilisateur.cree',
  'comptes.utilisateur.roles_modifies',
  'comptes.utilisateur.supprime',
  'restaurants.restaurant.soumis',
  'restaurants.restaurant.valide',
  'restaurants.restaurant.refuse',
  'restaurants.restaurant.suspendu',
  'restaurants.services.modifies',
  'commandes.commande.creee',
  'commandes.commande.statut_change',
  'commandes.commande.paiement_change',
  'commandes.commande.estimation_change',
  'commandes.livraison.mesuree',
  'commandes.bon.offert',
  'reservations.reservation.creee',
  'reservations.reservation.statut_change',
  'reservations.reservation.a_rembourser',
  'paiements.paiement.initie',
  'paiements.paiement.reussi',
  'paiements.paiement.echoue',
  'paiements.paiement.rembourse',
  'paiements.versement.reussi',
  'paiements.versement.echoue',
  'paiements.prime.reussi',
  'paiements.prime.echoue',
  'paiements.reservation.initie',
  'paiements.reservation.reussi',
  'paiements.reservation.echoue',
  'paiements.reservation.rembourse',
  'livraisons.livreur.inscrit',
  'livraisons.livreur.statut_change',
  'livraisons.avertissement.donne',
  'livraisons.avertissement.conteste',
  'livraisons.avertissement.tranche',
  'livraisons.prime.a_verser',
  'livraisons.collaboration.demandee',
  'livraisons.collaboration.acceptee',
  'livraisons.collaboration.refusee',
  'livraisons.collaboration.terminee',
  'livraisons.course.statut_change',
  'livraisons.course.plat_remis',
  'livraisons.course.code_bloque',
  'livraisons.probleme.signale',
  'livraisons.reclamation.ouverte',
  'livraisons.reclamation.tranchee',
  'livraisons.gain.a_verser',
  'avis.avis.publie',
  'avis.avis.masque',
  'avis.reponse.publiee',
  'avis.commentaire.publie',
  'avis.livreur.note',
  'avis.contenu.signale',
  'avis.contenu.retire',
  'notifications.annonce.publiee',
];

export const FORMAT_SUJET = /^[a-z]+\.[a-z_]+\.[a-z_]+$/;

/**
 * Sujets exacts d'un flux JetStream. Ne jamais déclarer un flux avec un joker (`commandes.>`) :
 * il capturerait aussi les requêtes request/reply (`commandes.commande.lire`) et y répondrait à la place du service.
 */
export function sujetsDuFlux(flux: (typeof FLUX)[keyof typeof FLUX]): SujetEvenement[] {
  return SUJETS.filter((s) => fluxDuSujet(s) === flux);
}

export function fluxDuSujet(sujet: SujetEvenement): (typeof FLUX)[keyof typeof FLUX] {
  return sujet.split('.')[0]!.toUpperCase() as (typeof FLUX)[keyof typeof FLUX];
}

export interface LibelleBilingue {
  fr: string;
  en: string;
}

/**
 * Requêtes synchrones NATS (request/reply) entre services, pour les lectures qui ne peuvent pas attendre un événement.
 * Délai maximal : 2 s ; au-delà, l'appelant répond 503 au client.
 */
export interface RequetesInternes extends RequetesInternesSprint2 {
  /** Commandes → Restaurants : prix et disponibilité des plats au moment de la commande. */
  'restaurants.carte.verifier': {
    requete: { restaurantId: Uuid; platIds: Uuid[] };
    reponse: {
      nom: string;
      restaurantOuvert: boolean;
      statut: 'valide' | 'autre';
      services: { livraison: boolean; emporter: boolean; reservation: boolean };
      fraisLivraison: MontantXaf;
      /** Position sur la carte et délai de préparation habituel, pour estimer l'heure de livraison. */
      position?: { lat: number; lng: number };
      delaiPreparationMinutes?: number;
      /** Codes des quartiers desservis ; vide = toute la ville. */
      zoneLivraison: string[];
      plats: { platId: Uuid; nom: string; prix: MontantXaf; disponible: boolean }[];
    };
  };
  /** Commandes, Réservations → Restaurants : l'utilisateur gère-t-il ce restaurant ? */
  'restaurants.restaurant.proprietaire': {
    requete: { restaurantId: Uuid; utilisateurId: Uuid };
    reponse: { proprietaire: boolean };
  };
  /** Réservations → Restaurants : configuration des créneaux. */
  'restaurants.reservation.config': {
    requete: { restaurantId: Uuid };
    reponse: {
      nom: string;
      statut: 'valide' | 'autre';
      actif: boolean;
      dureeCreneauMinutes: number;
      placesParCreneau: number;
      /** Plusieurs plages par jour possibles ; fermeture < ouverture = la plage finit le lendemain. */
      horaires: { jour: number; ouverture: HeureLocale; fermeture: HeureLocale }[];
      /** Tranches fixées par le restaurant ; vide = grille calculée depuis `horaires`. */
      tranches: TrancheReservation[];
      /** Au moins un type : « Standard » au prix minimum si le restaurant n'en a pas créé. */
      typesTable: TypeTable[];
    };
  };
  /** Paiements → Commandes : montant à encaisser. */
  'commandes.commande.montant': {
    requete: { commandeId: Uuid; clientId: Uuid };
    reponse: { total: MontantXaf; modePaiement: ModePaiement; statut: StatutCommande };
  };
  /** Paiements → Réservations : prix à encaisser. `payable` : demande en cours, pas encore payée. */
  'reservations.reservation.montant': {
    requete: { reservationId: Uuid; clientId: Uuid };
    reponse: { total: MontantXaf; payable: boolean };
  };
  /** Passerelle → Commandes : commande complète, pour alimenter les flux SSE à chaque événement. */
  'commandes.commande.lire': {
    requete: { commandeId: Uuid };
    /** Objet `Commande` de l'OpenAPI. */
    reponse: Record<string, unknown>;
  };
}

export type SujetRequete = keyof RequetesInternes;

/** Requêtes internes ajoutées au sprint 2 (incluses dans `RequetesInternes`). */
export interface RequetesInternesSprint2 {
  /** Avis → Commandes : le client a-t-il une commande terminée (livree ou servie) dans ce restaurant ? */
  'commandes.client.a_commande': {
    requete: { clientId: Uuid; restaurantId: Uuid };
    reponse: { commandeTerminee: boolean; commandeId?: Uuid };
  };
  /**
   * Comptes → Commandes : commandes non terminées où l'utilisateur est client ou livreur, ou qui
   * concernent un de ses restaurants. Une suppression de compte attend leur fin.
   */
  'commandes.utilisateur.en_cours': {
    requete: { utilisateurId: Uuid; restaurantIds: Uuid[] };
    reponse: { enCours: number };
  };
  /** Comptes → Restaurants : restaurants dont l'utilisateur est propriétaire. */
  'restaurants.utilisateur.restaurants': {
    requete: { utilisateurId: Uuid };
    reponse: { restaurantIds: Uuid[] };
  };
  /** Livraisons → Commandes : informations de livraison d'une commande (adresse, téléphone, total à encaisser). */
  'commandes.commande.livraison': {
    requete: { commandeId: Uuid };
    reponse: {
      restaurantId: Uuid;
      clientId: Uuid;
      mode: ModeCommande;
      statut: StatutCommande;
      aEncaisser: MontantXaf;
      livraison: {
        quartier: string;
        adresse: string;
        indications?: string;
        telephone: string;
        position?: { lat: number; lng: number };
      };
    };
  };
  /** Commandes, Restaurants → Livraisons : livreurs actifs d'un restaurant. */
  'livraisons.restaurant.livreurs': {
    requete: { restaurantId: Uuid };
    reponse: {
      livreurs: { livreurId: Uuid; nom: string; type: TypeLivreur; disponible: boolean }[];
    };
  };
  /** Paiements → Livraisons : compte Mobile Money où verser les gains ; absent s'il n'est pas renseigné.
   * Erreur : `LIVREUR_INTROUVABLE`. */
  'livraisons.livreur.compte': {
    requete: { livreurId: Uuid };
    reponse: { mobileMoney?: { operateur: Operateur; numero: string } };
  };
  /** Livraisons → Comptes : ajoute un rôle (`livreur`) à un compte, désigné par son id ou son téléphone.
   * Par téléphone, le compte est créé s'il n'existe pas (livreur ajouté par un restaurant).
   * Erreurs : `VALIDATION`, `UTILISATEUR_INTROUVABLE`. Comptes publie ensuite `comptes.utilisateur.roles_modifies`. */
  'comptes.utilisateur.ajouter_role': {
    requete: { role: 'livreur'; utilisateurId?: Uuid; telephone?: string; nom?: string };
    reponse: { utilisateurId: Uuid; cree: boolean };
  };
  /** Passerelle → Livraisons : course complète (objet `Course` de l'OpenAPI, jamais `codeRemise`),
   * pour alimenter le flux SSE `/courses/{id}/flux`. Erreur : `COURSE_INTROUVABLE`. */
  'livraisons.course.lire': {
    requete: { courseId: Uuid };
    reponse: Record<string, unknown>;
  };
  /** Notifications → Comptes : langue et téléphone d'un utilisateur, pour composer un message. */
  'comptes.utilisateur.contact': {
    requete: { utilisateurId: Uuid };
    reponse: { langue: 'fr' | 'en'; telephone?: string; nom: string };
  };
  /** Rapports → Restaurants : identité du restaurant et propriétaire, pour l'en-tête du PDF.
   * Les champs facultatifs sont absents s'ils ne sont pas renseignés. */
  'restaurants.restaurant.resume': {
    requete: { restaurantId: Uuid };
    reponse: {
      nom: string;
      /** Code du quartier ; `quartierLibelle` donne le nom à afficher. */
      quartier: string;
      quartierLibelle?: LibelleBilingue;
      proprietaireId: Uuid;
      adresse?: string;
      telephone?: string;
      email?: string;
      cuisines?: LibelleBilingue[];
      logoUrl?: string;
      /** Photo de couverture. */
      photoUrl?: string;
    };
  };
  /** Rapports → Restaurants : image publique de la plateforme (logo du PDF), par morceaux de
   * 512 Kio au plus (un message NATS est limité à 1 Mio). `debut` : premier octet voulu.
   * Erreur : `IMAGE_INTROUVABLE` (inconnue ou privée). */
  'restaurants.image.lire': {
    requete: { imageId: Uuid; debut: number };
    reponse: { type: string; taille: number; contenuBase64: string };
  };
}

/**
 * Réponse d'erreur d'une requête interne, à la place de la réponse normale.
 * Ex. commande inconnue : `{ erreur: { code: 'COMMANDE_INTROUVABLE' } }`.
 */
export interface ErreurInterne {
  erreur: { code: string; message?: string };
}
export type ReponseInterne<S extends SujetRequete> = RequetesInternes[S]['reponse'] | ErreurInterne;

export function estErreurInterne(r: unknown): r is ErreurInterne {
  return typeof r === 'object' && r !== null && 'erreur' in r;
}
export const DELAI_REQUETE_MS = 2000;
