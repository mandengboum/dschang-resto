# Service Avis et rapports

Avis des clients, commentaires des plats et de la livraison, notes des livreurs, signalements, modération, statistiques et rapports PDF. Port 3008, base `avis_rapports`.

## Routes (relayées par la passerelle sous `/api/v1`)

| Méthode     | Route                                                                          | Qui                                             |
| ----------- | ------------------------------------------------------------------------------ | ----------------------------------------------- |
| GET         | `/restaurants/{id}/avis?page&taillePage`                                       | public (avis publiés)                           |
| POST        | `/restaurants/{id}/avis`                                                       | client ayant une commande terminée              |
| PUT         | `/avis/{id}/reponse`                                                           | restaurateur propriétaire, admin                |
| GET         | `/admin/avis?statut&restaurantId`                                              | admin                                           |
| POST        | `/admin/avis/{id}/moderation`                                                  | admin                                           |
| GET         | `/restaurants/{id}/commentaires?cible&platId`                                  | public (commentaires publiés)                   |
| POST        | `/restaurants/{id}/commentaires`                                               | client ayant commandé ; réponse : tout compte   |
| PUT, DELETE | `/commentaires/{id}`                                                           | auteur                                          |
| PUT, DELETE | `/commentaires/{id}/jaime`                                                     | tout compte                                     |
| POST        | `/signalements`                                                                | tout compte ; note de livreur : le livreur noté |
| PUT         | `/courses/{id}/note`                                                           | restaurateur de la course                       |
| GET         | `/restaurants/{id}/notes-livreurs`                                             | restaurateur propriétaire, admin                |
| GET         | `/livreurs/moi/notes`                                                          | livreur                                         |
| GET         | `/notes-livreurs?ids`                                                          | restaurateur, admin (moyennes seulement)        |
| GET         | `/admin/commentaires`, `/admin/notes-livreurs` (`?statut&signales`)            | admin                                           |
| POST        | `/admin/commentaires/{id}/moderation`, `/admin/notes-livreurs/{id}/moderation` | admin                                           |
| GET         | `/restaurants/{id}/statistiques?du&au`                                         | restaurateur propriétaire, admin                |
| GET         | `/restaurants/{id}/rapport.pdf?du&au`                                          | restaurateur propriétaire, admin                |
| GET         | `/admin/statistiques?du&au`                                                    | admin                                           |
| GET         | `/admin/rapport.pdf?du&au`                                                     | admin                                           |

## Avis

- Un avis par client et par restaurant (`UNIQUE`), modifiable : un nouveau `POST` remplace note et commentaire.
- Éligibilité : `commandes.client.a_commande` doit répondre `commandeTerminee: true` (commande `livree` ou `servie`),
  sinon 403 `COMMANDE_REQUISE`. Commandes injoignable : 503 `SERVICE_INDISPONIBLE`.
- Nom affiché (`clientNom`) : prénom et initiale, tirés du `nom` de `comptes.utilisateur.contact`. Si Comptes ne répond
  pas, l'avis est publié sans nom (le nom est complété à la prochaine modification).
- Publier, modifier ou republier publie `avis.avis.publie` ; masquer publie `avis.avis.masque` (motif requis, 400
  `MOTIF_REQUIS`). Les deux portent `noteMoyenne` (une décimale) et `nombreAvis` recalculés sur les avis publiés, sous un
  verrou par restaurant. Un avis masqué reste masqué si le client le modifie.
- Réponse : une par avis, modifiable ; publie `avis.reponse.publiee`.
- Événements écrits dans `outbox` dans la même transaction, puis publiés sur le flux `AVIS` (créé au démarrage avec
  `sujetsDuFlux`, sujets remis à jour s'ils diffèrent).
- Le propriétaire ne note pas son propre restaurant (`PROPRE_RESTAURANT`).
- Pas d'`Idempotency-Key` : le `POST` d'un avis est idempotent par nature (un avis par client et par restaurant).

## Commentaires, signalements et notes des livreurs

- Un commentaire porte sur un plat (commande terminée contenant ce plat) ou sur la livraison (commande livrée). Un seul
  niveau de réponses. Le restaurant répond sous son nom (`auteurType: restaurant`). 20 par personne et par heure.
- L'auteur corrige ou supprime ; supprimer efface le texte et cache les réponses.
- Une note de livreur par course `livree` ou `non_remise`, modifiable ; explication requise en dessous de 3. Le livreur
  voit le détail de ses notes et peut en contester une ; les autres restaurants voient sa moyenne.
- Signalement : une fois par personne, une seule alerte admin par contenu (`avis.contenu.signale`). « Garder » ou
  « Supprimer » le clôt. Supprimer demande un motif, prévient l'auteur (`avis.contenu.retire`) et reste réversible.
- Événements : `avis.commentaire.publie`, `avis.livreur.note`, `avis.contenu.signale`, `avis.contenu.retire`.

## Vue de lecture des ventes

Construite uniquement depuis les événements (jamais la base Commandes), par deux consommateurs durables :
`avis-rapports-commandes` (`commandes.commande.creee`, `.statut_change`, `.paiement_change`) et
`avis-rapports-reservations` (`reservations.reservation.creee`, `.statut_change`).

- Un `id` d'enveloppe déjà traité est ignoré (`evenements_traites`).
- Désordre toléré : un `statut_change` reçu avant `creee` crée la ligne, `creee` la complète ; un statut terminal
  n'est jamais remplacé.
- Les lignes ne sont pas dans `creee` : elles sont relues une fois par `commandes.commande.lire`, hors du traitement de
  l'événement, puis retentées toutes les 30 s (`LIGNES_INTERVALLE_MS`) tant que Commandes ne répond pas.
- **Reconstruction** : arrêter le service, puis le relancer (une seule instance) avec `VENTES_RECONSTRUIRE=1`. Il
  supprime ses consommateurs durables, vide la vue, et les consommateurs recréés relisent les flux depuis le début.
  Relancer ensuite sans la variable.

## Statistiques et rapports

- Période `du`…`au` incluse, en journées de Dschang (UTC+1) ; 400 `PERIODE_INVALIDE` si `au` < `du`, 400
  `PERIODE_TROP_LONGUE` au-delà de 366 jours.
- Une commande compte dans la journée locale de sa création. Chiffre d'affaires : commandes `livree` ou `servie`, sur le
  sous-total des plats (hors frais de livraison, comme la commission). Panier moyen : chiffre d'affaires / commandes
  terminées. `commandes`, `commandesParStatut` et `parMode.nombre` comptent toutes les commandes créées.
- `platsLesPlusVendus` : 10 premiers par quantité, commandes terminées. `reservations` : date dans la période, hors
  refusées et annulées. `noteMoyenne` : avis publiés pendant la période (absent s'il n'y en a pas).
- Réservations payées, à part des ventes : `reservationsMontant` (payées et gardées), `reservationsCommissions` (200 FCFA
  chacune, y compris les remboursées, à la charge du restaurant), `reservationsRemboursements` et `reservationsNet`.
- Admin : `restaurantsActifs` (restaurants ayant reçu au moins une commande) et `commissions` (commandes terminées).
- PDF généré par pdfkit (libre, polices standard), en français ou en anglais selon `Accept-Language` : totaux, par mode,
  plats les plus vendus, tableau par jour, pages numérotées.
- **Personnalisé par restaurant** (`restaurants.restaurant.resume`) : bandeau avec logo, nom, cuisines, adresse, quartier,
  téléphone et e-mail ; nom du restaurant dans le nom du fichier. Sans logo utilisable, la photo de couverture ; sinon les
  initiales. Images JPEG et PNG de la plateforme seulement (`restaurants.image.lire`) : une adresse extérieure n'est jamais
  téléchargée, et une image illisible ou en WebP n'empêche pas le rapport.
- **Provenance** : « Rapport tiré de la plateforme Dschang Saveurs », avec l'icône, en tête et au pied de chaque page.

## Variables

`PORT` (3008), `MONGODB_URL`, `NATS_URL`, `OUTBOX_INTERVALLE_MS` (2000 ; 0 désactive le relais),
`LIGNES_INTERVALLE_MS` (30000 ; 0 désactive la relecture), `VENTES_RECONSTRUIRE` (`1` : reconstruction au démarrage).
Collections, règles et index (`src/db/collections.ts`) sont créés au démarrage.

## Tests

`pnpm --filter @resto/avis-rapports test` : unitaires (nom affiché, moyenne, bornes de période) et intégration sur
MongoDB (`pnpm infra:up` ; base jetable `avis_rapports_test`). Le test JetStream
utilise des flux temporaires et est ignoré si NATS n'est pas joignable.
