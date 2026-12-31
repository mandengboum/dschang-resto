# Architecture technique (sprint 1)

Référence fonctionnelle : [cahier des charges](https://claude.ai/artifact/AXNpBisCACbWuymEdJBDe8).
Contrats : [`packages/contracts`](../packages/contracts) — API REST dans `openapi/api-v1.yaml`, événements et requêtes internes dans `src/evenements.ts`.

## Vue d'ensemble

```
App Flutter (Android, iOS, web)
        │ HTTPS  /api/v1  (+ SSE pour le temps réel)
        ▼
Passerelle API (NestJS) ── vérifie le JWT, droits par rôle, limite de débit, X-Request-Id
        │ HTTP interne (relais)            ▲ abonnements NATS → flux SSE
        ▼                                  │
┌──────────┬─────────────┬───────────┬──────────────┬───────────┐
│ comptes  │ restaurants │ commandes │ reservations │ paiements │   sprint 1
└──────────┴─────────────┴───────────┴──────────────┴───────────┘
     │ chacun sa base MongoDB             │ NATS JetStream (événements + request/reply)
     ▼                                    ▼
 MongoDB 8 · Redis 7 (codes SMS, idempotence, limite de débit) · NATS
```

Sprints suivants : `livraisons`, `notifications` (FCM + SMS), `avis-rapports` (avis, statistiques, PDF).

## Responsabilités

| Service      | Possède                                                        | Publie                                                                                                              | Écoute                                                                                                             |
| ------------ | -------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| comptes      | utilisateurs, rôles, codes SMS, jetons                         | `comptes.utilisateur.cree`, `comptes.utilisateur.supprime` (chaque service efface alors les données de la personne) | —                                                                                                                  |
| restaurants  | restaurants, horaires, services, carte, catégories, recherche  | `restaurants.restaurant.*`, `restaurants.services.modifies`                                                         | — ; répond à `restaurants.carte.verifier`, `restaurants.restaurant.proprietaire`, `restaurants.reservation.config` |
| commandes    | commandes, lignes (prix figés), historique de statuts          | `commandes.commande.creee`, `commandes.commande.statut_change`                                                      | `paiements.paiement.reussi/echoue` (met à jour `statutPaiement`) ; répond à `commandes.commande.montant`           |
| reservations | réservations, occupation par créneau                           | `reservations.reservation.*`                                                                                        | —                                                                                                                  |
| paiements    | paiements, échanges avec l'agrégateur, versements aux livreurs | `paiements.paiement.*`, `paiements.versement.reussi/echoue`                                                         | `livraisons.gain.a_verser` (paie le livreur, compte lu par `livraisons.livreur.compte`)                            |
| passerelle   | aucune donnée                                                  | —                                                                                                                   | `commandes.*`, `reservations.*` pour les flux SSE                                                                  |

## Règles

1. **Un service, une base.** Aucun service ne lit la base d'un autre ; il passe par une requête NATS (délai max 2 s) ou un événement.
2. **Authentification à la passerelle.** Jeton d'accès JWT de 15 min (`sub`, `roles`), rafraîchissement de 30 jours à usage unique. La passerelle transmet `X-Utilisateur-Id` et `X-Roles` aux services, qui ne sont jamais exposés directement.
3. **Contrôle de propriété dans le service** (un restaurateur ne touche qu'à ses restaurants), via `restaurants.restaurant.proprietaire`.
4. **Prix côté serveur.** Commandes relit les prix par `restaurants.carte.verifier` et les fige dans la commande. La commission (7,5 % des plats payés en ligne, rien en espèces, entier XAF arrondi à l'inférieur) est calculée par `calculerCommission`.
5. **Réseau instable.** Toute création (commande, réservation, paiement) exige un en-tête `Idempotency-Key` ; la réponse est conservée 24 h dans Redis.
6. **Événements idempotents.** L'`id` de l'enveloppe sert de `Nats-Msg-Id` ; un consommateur ignore un `id` déjà traité. Pour publier après une écriture en base, utiliser la collection `outbox` dans la même transaction.
7. **Temps réel.** La passerelle relaie `commandes.commande.*` en Server-Sent Events (`/restaurants/{id}/commandes/flux`, `/commandes/{id}/flux`). Objectif : moins de 5 s.
8. **Statuts.** Les transitions autorisées sont dans `TRANSITIONS_COMMANDE` et `TRANSITIONS_RESERVATION` ; toute autre transition renvoie 409 `TRANSITION_INTERDITE`.
9. **Erreurs.** Corps `{ code, message, details? }` ; `code` est stable, `message` suit `Accept-Language` (fr par défaut).
10. **Flux JetStream sans joker.** Un flux déclare ses sujets exacts avec `sujetsDuFlux(FLUX.X)`, jamais `x.>` : sinon JetStream capture les requêtes request/reply du même préfixe et y répond à la place du service.
11. **Erreurs des requêtes internes.** Un service répond `{ erreur: { code, message? } }` (type `ErreurInterne`, test `estErreurInterne`), par exemple `COMMANDE_INTROUVABLE` pour une commande inconnue.
12. **Paiements.** Sprint 1 : espèces + agrégateur en mode test derrière une interface `FournisseurPaiement`, pour changer d'agrégateur sans toucher au reste.

## Ports en local

| Service      | Port |
| ------------ | ---- |
| passerelle   | 3000 |
| comptes      | 3001 |
| restaurants  | 3002 |
| commandes    | 3003 |
| reservations | 3004 |
| paiements    | 3005 |

## Pile par service

NestJS 12, TypeScript strict, accès base par `packages/base-mongo` (transactions, outbox, collections et index créés au démarrage), tests `node:test` (unitaires sur les règles métier, intégration sur MongoDB de Docker Compose). Chaque service a son `Dockerfile` et une entrée dans `infra/docker-compose.yml`.

## Décisions de contrat (15 décembre)

Réponses aux questions des fils de service. Ce qui n'est pas listé ici suit la proposition du fil.

### Commun

- Catalogue complet des codes d'erreur : `CODES_ERREUR_COMMUNS` et `CODES_ERREUR_METIER` (`src/common.ts`).
- Le service sur place est toujours proposé. `Services.delaiPreparationMinutes` (20 par défaut) sert à l'estimation affichée au client.
- Les flux SSE n'envoient pas l'état courant à la connexion : le client lit la commande, puis s'abonne.

- Codes d'erreur génériques : `CODES_ERREUR_COMMUNS` dans `src/common.ts`. Toute erreur de saisie, y compris un motif manquant, renvoie 400 (`VALIDATION`, `MOTIF_REQUIS`). Une règle métier non respectée renvoie 409 ou 422, avec un code propre au service. Un délai NATS dépassé renvoie 503 `SERVICE_INDISPONIBLE`.
- Droits : la passerelle authentifie (jeton valide) ; les services contrôlent le rôle (`X-Roles`, 403 `ROLE_REQUIS`) et la propriété (403 `NON_PROPRIETAIRE`). L'admin passe tous les contrôles de propriété.
- Sur une route publique, si un jeton valide est fourni, la passerelle pose quand même `X-Utilisateur-Id` et `X-Roles`. Un propriétaire voit donc son restaurant non validé.
- Flux JetStream : chaque service crée au démarrage (pas à la première publication) le flux qu'il publie, et met à jour ses sujets (`streams.update`) s'il existe déjà, pour que les sujets ajoutés aux contrats y entrent, s'il n'existe pas ; les consommateurs créent leurs consommateurs durables.
- `Idempotency-Key` absente : 400 `IDEMPOTENCY_KEY_REQUISE`. Même clé avec un corps différent : 409 `IDEMPOTENCE_CONFLIT`.

### Comptes

- JWT signé EdDSA (Ed25519). Comptes détient `JWT_CLE_PRIVEE`, la passerelle seulement `JWT_CLE_PUBLIQUE`.
- `POST /auth/deconnexion` ajouté. Si un jeton de rafraîchissement déjà consommé est réutilisé, toute sa famille est révoquée (401 `JETON_INVALIDE`).
- `role` (client | restaurateur) est facultatif sur `/auth/otp/verification` et n'est pris en compte qu'à la création du compte.
- La limite d'envoi des codes se compte par numéro de téléphone.

### Restaurants

- Champs requis à l'inscription : nom, adresse, quartier, téléphone, au moins une cuisine.
- Un PATCH sur un restaurant `refuse` le repasse `en_attente` et republie `soumis`. Réactiver `suspendu` → `valide` republie `valide`.
- `prixMoyen` : moyenne, arrondie à l'inférieur, des plats disponibles de catégorie `plat`. `noteMoyenne` est omis au sprint 1.
- Les horaires peuvent avoir plusieurs plages par jour et franchir minuit. `categorie` : entree | plat | boisson | dessert. La suppression d'un plat est logique : `carte.verifier` le renvoie avec `disponible=false`.
- `restaurants.carte.verifier` renvoie `nom` ; `restaurants.reservation.config` renvoie `nom`, `statut` et `horaires`.

### Commandes

- La commission porte sur le sous-total, hors frais de livraison. Elle est figée à la création : un changement de taux ne
  touche pas les commandes déjà passées. Aucune commission en espèces.
- Statut de paiement d'une commande (`StatutPaiementCommande`) : `a_encaisser` pour les espèces, `en_attente` pour Mobile Money au départ.
- Une commande Mobile Money non payée reste `recue` et le restaurateur la voit. Il ne peut l'accepter qu'une fois le paiement `reussi`, sinon 409 `PAIEMENT_EN_ATTENTE`.
- Le restaurateur peut annuler une commande `acceptee`, avec un motif. Le client ne peut annuler qu'une commande `recue`.
- Quand un événement de Paiements change `statutPaiement`, Commandes publie `commandes.commande.paiement_change`, que la passerelle relaie en SSE comme les autres événements `commandes.*`.
- Commande Mobile Money payée puis refusée ou annulée : Paiements rembourse le client en entier, livraison comprise
  (consommateur `paiements-commandes` sur `commandes.commande.statut_change`), puis publie
  `paiements.paiement.rembourse` ; Commandes passe `statutPaiement` à `rembourse`.
- La plateforme garde sa commission (7,5 % du sous-total) quand le restaurant refuse ou annule une commande payée ; elle est à la
  charge du restaurant. Si le client annule, il n'y a pas de commission (règle courante du secteur). Avis et rapports la compte dans `commissions` et la déduit du `net` du restaurant. Le reversement de ce
  net au restaurant n'est pas automatisé.
- Flux SSE : la passerelle relit la commande complète par la requête `commandes.commande.lire` à chaque événement. Les événements restent légers.
- Le filtre `date` s'applique en heure locale (Africa/Douala).

### Réservations

- `clientNom` reste absent au sprint 1 ; `restaurantNom` vient de `reservation.config`.
- Les créneaux commencent à l'ouverture, puis tous les `dureeCreneauMinutes`, le dernier au plus tard à fermeture − durée. Un créneau commencé n'est plus proposé. « Passé » s'apprécie en heure de Dschang.
- Codes : 422 `DATE_PASSEE`, 422 `CRENEAU_INVALIDE`, 409 `RESERVATIONS_FERMEES`, 409 `CRENEAU_COMPLET`, 404 `RESERVATION_INTROUVABLE`.
- Le restaurant fixe ses tranches horaires (`services.tranchesReservation`) et ses types de table (`services.typesTable` : nom, prix, places). Sans tranche, la grille des horaires ci-dessus s'applique ; sans type, une table « Standard » à 500 FCFA.
- Une réservation est payante : un prix par réservation selon le type de table, quel que soit le nombre de personnes, au moins `PRIX_RESERVATION_MIN` (500 FCFA). La plateforme garde `COMMISSION_RESERVATION` (200 FCFA) sur chaque réservation payée.
- Elle est créée `demandee`, à payer dans les 30 minutes (places tenues), et n'est annoncée au restaurant (`reservations.reservation.creee`) qu'une fois payée. Sans réponse 2 h après le début du créneau, elle est refusée.
- Le client qui annule n'est pas remboursé. Si le restaurant refuse, annule ou ne répond pas, Réservations publie `reservations.reservation.a_rembourser` et Paiements rend tout ; les 200 FCFA restent à la charge du restaurant.
- Codes ajoutés : 422 `TYPE_TABLE_INVALIDE`, 409 `PAIEMENT_EN_ATTENTE` (confirmer une demande non payée), 409 `RESERVATION_NON_PAYABLE`.

### Paiements

- `POST /paiements` prend `commandeId` ou `reservationId`. Le prix d'une réservation est lu par la requête `reservations.reservation.montant` ; les événements sont `paiements.reservation.*`.
- Les espèces sont gérées entièrement par Commandes : `POST /paiements` sur une commande en espèces renvoie 409 `MODE_PAIEMENT_ESPECES`.
- `Paiement` gagne `telephoneMasque`, `referenceAgregateur` et `creeLe` (facultatifs). Il n'est lisible que par le client propriétaire et l'admin, 404 sinon.
- Notification du simulateur : en-tête `X-Signature: sha256=<hex>` (HMAC-SHA256 du corps brut, secret `PAIEMENTS_SIMULATEUR_SECRET`). La passerelle relaie cette route sans jeton et sans altérer le corps brut.

## Sprint 2 : livraisons, notifications, avis et rapports

Contrats : routes taguées `livraisons`, `notifications`, `avis`, `rapports` dans l'OpenAPI ; événements et requêtes internes « Sprint 2 » dans `src/evenements.ts` ; machines à états `TRANSITIONS_COLLABORATION` et `TRANSITIONS_COURSE`.

| Service       | Port | Base          | Possède                                                                     | Écoute                                                                                                                                                     |
| ------------- | ---- | ------------- | --------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| livraisons    | 3006 | livraisons    | livreurs, collaborations, courses, codes de remise                          | `commandes.commande.creee` (crée la course en `a_attribuer` si mode livraison), `commandes.commande.statut_change` (annule la course si la commande l'est) |
| notifications | 3007 | notifications | appareils FCM, boîte de notifications, annonces, rappels programmés         | tous les flux ; compose les messages FR/EN                                                                                                                 |
| avis-rapports | 3008 | avis_rapports | avis, réponses ; vue de lecture des ventes construite depuis les événements | `commandes.*`, `reservations.*`                                                                                                                            |

### Règles du parcours de livraison

1. La course naît à la création d'une commande en livraison. Le restaurateur la propose à un livreur disponible et rattaché (le sien, ou un indépendant à collaboration `acceptee`).
2. Le livreur accepte ou refuse ; un refus ou un abandon avant récupération la remet `a_attribuer`.
3. `recuperee` exige la commande `prete` (lue par `commandes.commande.livraison`). Livraisons n'appelle pas Commandes en HTTP : Commandes écoute `livraisons.course.statut_change` et passe la commande `en_route` quand la course devient `recuperee`.
4. `livree` exige le code de remise à 4 chiffres, que seul le client voit (5 essais, puis 429). Livraisons publie la course `livree` ; Commandes passe la commande `livree` et, en espèces, `statutPaiement` → `reussi`.
5. Aucune autre voie ne termine une livraison : `POST /commandes/{id}/statut` refuse `en_route`, `livree` et `non_remise` en mode livraison. Un restaurateur qui livre lui-même s'ajoute comme livreur.
6. Client absent, code refusé ou repas gardé sans code : le livreur le signale (photo, position à 200 m au plus). Sans code après 10 minutes, la course et la commande passent seules à `non_remise` ; le gain du livreur est compté. L'admin n'intervient que sur réclamation du client.
7. Après 2 livraisons non remises, le client ne paie plus en espèces ; après 3, il ne commande plus. Une réclamation acceptée retire le signalement.
8. Le restaurant paie lui-même ses livreurs ; `GET /restaurants/{id}/livreurs/gains` donne la somme due.

### Temps de livraison et double confirmation

1. **Préparation** : en acceptant, le restaurant donne `preparationMinutes` (sinon `Services.delaiPreparationMinutes`). `POST /commandes/{id}/preparation` ajoute du temps tant que le plat n'est pas prêt.
2. **Trajet** : `minutesTrajet` des contrats, du restaurant à l'adresse du client : distance à vol d'oiseau, +40 % pour la route, 20 km/h, 3 minutes de manœuvre ; 15 minutes si une position manque. Aucun service payant. Un calcul d'itinéraire (Google Maps) remplacerait cette seule fonction.
3. **Heure annoncée** : `arriveeVers` est la fin d'une fourchette de 10 minutes, recalculée à l'acceptation, quand le plat est prêt et quand il part. `promiseLe` garde la première heure annoncée.
4. **Client prévenu** : `commandes.commande.estimation_change` (`ajout`, `retard`). Une heure dépassée est relevée chaque minute (`RETARDS_INTERVALLE_MS`), 3 annonces au plus par commande.
5. **Annulation** : une commande `acceptee` mais pas commencée s'annule 20 minutes après l'heure où le plat devait être prêt (`annulableLe`). Du temps ajouté ne repousse pas ce droit. Le remboursement Mobile Money suit le chemin habituel d'une commande annulée.
6. **Double confirmation** : `POST /courses/{id}/remise` (restaurant : plat remis) et `recuperee` (livreur : plat récupéré). L'ordre est libre et aucun ne bloque l'autre ; la commande passe `en_route` avec la confirmation du livreur.
7. **Retard** : à la livraison, `retard` répartit les minutes entre restaurant et livreur. Le livreur ne répond que de sa venue au restaurant une fois le plat prêt (15 minutes laissées) et de son trajet ; l'attente en cuisine ne lui est pas comptée. Rien n'est jamais retiré du gain du livreur.

### Grands retards : bon, avertissement et prime

Les montants et seuils ci-dessous sont des réglages (`docs/configuration.md`).

1. **Mesure** : à chaque livraison, Commandes publie `commandes.livraison.mesuree`. À partir de 30 minutes de retard, le responsable est celui qui en a causé la plus grande part.
2. **Bon du client** : 200 FCFA, 90 jours, une seule commande (`bonId` dans `POST /commandes`). Mobile Money seulement : la plateforme n'encaisse pas les espèces et ne pourrait pas rendre la réduction au restaurant. Le bon revient au client si la commande est refusée ou annulée.
3. **Qui paie le bon** : le restaurant en faute, déduit de son `net` quand le bon sert (`bonsRestaurants`), même chez un autre restaurant ; sinon la plateforme (`bonsPlateforme`). La commission et le montant dû au restaurant de la nouvelle commande ne changent pas.
4. **Livreur en faute** : un avertissement, compté 30 jours. À 2, 3 courses par jour au plus (409 `LIVREUR_LIMITE`) ; à 3, suspension automatique, levée par l'admin, et le compte repart à zéro.
5. **Raison du livreur** (pluie, panne, accident, client, autre) : l'avertissement ne compte plus jusqu'à la réponse de l'admin, qui l'annule ou le maintient.
6. **Prime** : 500 FCFA toutes les 20 livraisons où le livreur n'a causé aucun retard, payée par la plateforme (`livraisons.prime.a_verser`).

### Localisation et carte

- Solution gratuite et sans clé : GPS de l'appareil (`geolocator`) et fond de carte OpenStreetMap (`flutter_map`).
- `RestaurantResume.position` place les restaurants sur la carte. Le tri par distance se fait dans l'app : la position du client n'est jamais envoyée au serveur, sauf s'il l'ajoute à son adresse de livraison (`livraison.position`).
- `PUT /courses/{id}/position` : le livreur envoie sa position pendant la course seulement (`acceptee`, `recuperee`). Livraisons garde la dernière, sans trace, et l'efface à la fin. Le client relit `GET /commandes/{id}/course` toutes les 10 s ; aucun événement NATS n'est publié pour une position.

### Notifications

- Push FCM (gratuit) ; la boîte `/notifications` garde tout. SMS seulement pour les codes de connexion (Comptes) au sprint 2.
- Rappel de réservation 2 h avant le créneau confirmé, programmé à partir de `reservations.reservation.statut_change`, annulé si la réservation l'est.
- Un jeton FCM refusé par Firebase (`UNREGISTERED`) est supprimé.

### Avis et rapports

- Un avis par client et par restaurant, modifiable ; exige une commande `livree` ou `servie` (`commandes.client.a_commande`).
- Commentaires d'un plat ou de la livraison (commande terminée exigée), réponses, « J'aime » ; note du livreur par le restaurant, une par course terminée ; signalements examinés par l'admin, qui peut supprimer à tout moment (motif requis, auteur prévenu).
- Restaurants écoute `avis.avis.publie` et `avis.avis.masque` pour tenir `noteMoyenne` et `nombreAvis`.
- Statistiques et PDF sont calculés sur la vue de lecture du service (jamais en lisant la base Commandes). Période max : 366 jours. PDF généré côté serveur sans service payant (bibliothèque libre, ex. pdfkit).

### Décisions Livraisons (17 décembre)

- Requête interne `comptes.utilisateur.ajouter_role` (Livraisons → Comptes) : ajoute le rôle `livreur` à un compte désigné par `utilisateurId` ou par `telephone` (compte créé s'il n'existe pas, connexion ensuite par SMS). Comptes publie alors `comptes.utilisateur.roles_modifies` ; le rôle apparaît dans le jeton au rafraîchissement suivant.
- Le jeton n'ayant le rôle qu'après rafraîchissement, Livraisons n'exige pas `X-Roles=livreur` : `/livreurs/moi*` et les actions du livreur sur `/courses/*` s'appuient sur le profil livreur dont l'id est `X-Utilisateur-Id`.
- Code de remise : tiré au hasard à la création de la course, conservé seulement chiffré en AES-256-GCM (`LIVRAISONS_CLE_CODE`), déchiffré pour l'afficher au client et pour la comparaison en temps constant. Pas de hachage : 4 chiffres se forcent en 10 000 essais, la protection est la limite de 5 essais.
- Après 5 codes faux : 429 `TROP_D_ESSAIS_CODE`. `POST /courses/{id}/code/reinitialisation` (restaurateur propriétaire ou admin) remet le compteur à zéro et publie un `livraisons.course.statut_change` sans changement de statut.
- Flux SSE `/courses/{id}/flux` : servi par la passerelle depuis le flux `LIVRAISONS`, la course étant relue par `livraisons.course.lire` (objet `Course` sans `codeRemise` ; erreur `COURSE_INTROUVABLE`).
