# Service Livraisons

Livreurs du restaurant et indépendants, collaborations, courses avec code de remise. Port 3006, base `livraisons`.

## Routes (relayées par la passerelle sous `/api/v1`)

| Méthode | Route                                        | Qui                                                                   |
| ------- | -------------------------------------------- | --------------------------------------------------------------------- |
| POST    | `/livreurs`                                  | compte connecté (devient indépendant `en_attente`)                    |
| GET     | `/livreurs/moi`                              | livreur                                                               |
| PUT     | `/livreurs/moi/disponibilite`                | livreur `valide`                                                      |
| GET     | `/livreurs/moi/collaborations`               | livreur                                                               |
| POST    | `/livreurs/moi/collaborations`               | indépendant `valide`                                                  |
| GET     | `/livreurs/moi/courses?restaurantId&enCours` | livreur                                                               |
| GET     | `/livreurs/moi/gains?du&au`                  | livreur (366 jours au plus)                                           |
| GET     | `/restaurants/{id}/livreurs`                 | restaurateur propriétaire ou admin                                    |
| POST    | `/restaurants/{id}/livreurs`                 | restaurateur propriétaire ou admin                                    |
| GET     | `/restaurants/{id}/collaborations?statut`    | restaurateur propriétaire ou admin                                    |
| POST    | `/collaborations/{id}/statut`                | restaurateur (accepter, refuser, terminer) ; livreur (terminer)       |
| GET     | `/commandes/{id}/course`                     | client (avec `codeRemise`), livreur de la course, restaurateur, admin |
| POST    | `/courses/{id}/attribution`                  | restaurateur propriétaire ou admin                                    |
| POST    | `/courses/{id}/statut`                       | livreur de la course ; restaurateur (`a_attribuer` : retirer)         |
| POST    | `/courses/{id}/remise`                       | restaurateur propriétaire ou admin (plat remis au livreur)            |
| PUT     | `/courses/{id}/position`                     | livreur de la course (`acceptee` ou `recuperee`)                      |
| POST    | `/courses/{id}/code/reinitialisation`        | restaurateur propriétaire ou admin                                    |
| GET     | `/livreurs/moi/ponctualite`                  | livreur (primes et avertissements)                                    |
| POST    | `/avertissements/{id}/raison`                | livreur averti, une fois                                              |
| GET     | `/admin/avertissements?contestes`            | admin                                                                 |
| POST    | `/admin/avertissements/{id}/decision`        | admin (`annule` ou `maintenu`)                                        |
| POST    | `/courses/{id}/probleme`                     | livreur de la course (`recuperee`)                                    |
| POST    | `/commandes/{id}/reclamation`                | client de la commande                                                 |
| GET     | `/restaurants/{id}/livreurs/gains?du&au`     | restaurateur propriétaire ou admin                                    |
| GET     | `/admin/reclamations?statut`                 | admin                                                                 |
| POST    | `/admin/reclamations/{id}/decision`          | admin                                                                 |
| GET     | `/admin/livreurs?statut`                     | admin                                                                 |
| POST    | `/admin/livreurs/{id}/decision`              | admin                                                                 |

Le flux SSE `/courses/{id}/flux` est servi par la passerelle depuis le flux `LIVRAISONS`, avec `livraisons.course.lire`.

## Règles

- **Livreur = compte utilisateur** (même id). Le rôle `livreur` est ajouté par `comptes.utilisateur.ajouter_role` :
  par `utilisateurId` pour un indépendant, par téléphone pour un livreur ajouté par un restaurant (compte créé au
  besoin). Le jeton n'a le rôle qu'au rafraîchissement suivant : les routes du livreur s'appuient sur le profil livreur.
- **Statut du livreur** : indépendant `en_attente` jusqu'à la décision de l'admin (`valide`/`refuse`, puis
  `suspendu`/réactivation ; motif requis pour refuser ou suspendre). Livreur du restaurant `valide` d'office, rattaché
  à ce seul restaurant. Seul un livreur `valide` se déclare disponible ; une suspension le rend indisponible.
- **Collaborations** : `TRANSITIONS_COLLABORATION`, une seule demande ou collaboration active par couple
  livreur-restaurant (index unique partiel, 409 `COLLABORATION_EXISTANTE`). Seul un indépendant `valide` demande
  (409 `LIVREUR_NON_VALIDE`). Une collaboration terminée remet `a_attribuer` les courses seulement proposées.
- **Courses** (`TRANSITIONS_COURSE`) : créée `a_attribuer` sur `commandes.commande.creee` en mode livraison, adresse lue
  par `commandes.commande.livraison` (complétée plus tard si Commandes ne répond pas). Proposée par le restaurateur à
  un livreur validé, rattaché et disponible (404 `LIVREUR_INTROUVABLE`, 409 `LIVREUR_NON_VALIDE`, `LIVREUR_NON_RATTACHE`,
  `LIVREUR_INDISPONIBLE`) ; une proposition sans réponse peut être redirigée. Le livreur accepte, refuse ou abandonne
  (retour `a_attribuer`), récupère (commande `prete`, sinon 409 ; 503 si Commandes ne répond pas), livre avec le code.
  Annulée sur `commandes.commande.statut_change` vers `annulee`/`refusee` tant qu'elle n'est pas récupérée.
  Commandes suit `livraisons.course.statut_change` (`recuperee` → `en_route`, puis `livree` ou `non_remise`).
- **Code de remise** : 4 chiffres tirés au hasard, conservés chiffrés AES-256-GCM (`LIVRAISONS_CLE_CODE`, lié à l'id
  de la course). Lisible en clair par le client seulement, tant que la course est en cours. 5 essais (422
  `CODE_REMISE_INVALIDE` avec `details.essaisRestants`), puis 429 `TROP_D_ESSAIS_CODE` jusqu'à la réinitialisation.
- **Problème de remise** : le livreur signale `client_absent`, `code_refuse` ou `repas_pris` avec une photo (image
  privée) et sa position, à 200 m au plus de l'adresse placée par le client (422 `TROP_LOIN_DU_CLIENT` ; sans adresse
  placée, la distance reste inconnue). Le client a 10 minutes pour donner son code, qui reste accepté ; sinon la
  course passe seule à `non_remise`. `repas_pris` la ferme tout de suite, même pendant l'attente.
- **Réclamation** : une par livraison, pendant la course ou dans les 7 jours. Elle ne bloque rien ; l'admin tranche une
  fois la course terminée. Acceptée, une livraison `non_remise` ne compte plus contre le client ; l'admin peut
  rembourser (Mobile Money) et retirer le gain du livreur.
- **Livreur à surveiller** : au moins 3 courses `non_remise` en 30 jours et plus de 20 % de ses courses.
- **Position du livreur** : l'app du livreur l'envoie pendant la course ; `Course.positionLivreur` la montre au client et
  au restaurateur, qui relisent la course (pas d'événement NATS). Seule la dernière est gardée, sans trace, et elle est
  effacée dès que la course est livrée, annulée ou rendue.
- **Paie des livreurs** : le gain d'une course est le montant de livraison fixé par le restaurant, en entier
  (`src/domaine/gains.ts`). Commande en Mobile Money livrée : la plateforme le verse tout de suite (`livraisons.gain.a_verser`,
  traité par Paiements, qui répond par `paiements.versement.reussi/echoue`). Commande en espèces livrée : le livreur le
  garde sur l'argent reçu et remet le reste au restaurant. Course `non_remise` : la plateforme verse ce qui manque, mais
  7 jours après, et jamais pendant qu'une réclamation est ouverte. L'admin peut annuler un gain encore `retenu` ; un gain
  versé ne se reprend pas. Les courses finies avant cette règle n'ont pas de `versement` et ne sont pas payées.
- **Avant d'accepter**, le livreur voit le montant, les plats, l'adresse et la position du client, pas son téléphone.
- **Limite connue** : un livreur qui supprime son compte n'a plus de numéro ; un gain encore retenu reste alors en attente.
- **Gains** : somme des frais de livraison des courses `livree` et `non_remise` (sauf gain retiré par l'admin), par restaurant, sur des dates locales
  (Africa/Douala) ; `especesEncaissees` vaut le montant déclaré à la remise, sinon `aEncaisser` pour les espèces.
- **Événements** : `livraisons.livreur.*`, `livraisons.collaboration.*`, `livraisons.course.statut_change`,
  `livraisons.gain.a_verser`, `livraisons.course.code_bloque`, `livraisons.probleme.signale`, `livraisons.reclamation.*`, `livraisons.avertissement.*`, `livraisons.prime.a_verser`, écrits dans
  `outbox` dans la même transaction, publiés sur le flux `LIVRAISONS` (créé au démarrage avec `sujetsDuFlux`).
  Consommateurs durables `livraisons-commandes` (flux `COMMANDES`) et `livraisons-versements` (flux `PAIEMENTS`) ; un `id` déjà traité est ignoré.
- **Requêtes internes servies** : `livraisons.restaurant.livreurs` (livreurs validés et rattachés),
  `livraisons.livreur.compte` (compte Mobile Money où verser), `livraisons.course.lire` (objet `Course` sans code, erreur `COURSE_INTROUVABLE`).
- Pas d'`Idempotency-Key` : les créations de Livraisons sont naturellement uniques (409 en cas de doublon).

## Variables

`PORT` (3006), `MONGODB_URL`, `NATS_URL`, `LIVRAISONS_CLE_CODE` (clé des codes de remise ; obligatoire en production, le
service refuse de démarrer sans elle ; ailleurs, clé de développement et avertissement), `OUTBOX_INTERVALLE_MS` (2000 ; 0 désactive le relais),
`PROBLEMES_INTERVALLE_MS` (15000 : fermeture des courses dont le client n'a pas donné le code, et versement des gains retenus échus ; 0 la désactive).

## Tests

`pnpm --filter @resto/livraisons test` : unitaires (code de remise, transitions, période) et intégration sur
MongoDB (base jetable `livraisons_test`) et NATS JetStream (ignorés s'il est absent).
