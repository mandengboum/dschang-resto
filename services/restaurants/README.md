# Service Restaurants

Fiche restaurant, carte, catégories (quartiers, cuisines), recherche par plat avec filtres et
validation par l'admin. Port **3002**, base PostgreSQL **`restaurants`**.

## Lancer en local

```bash
pnpm infra:up                              # PostgreSQL, Redis, NATS
pnpm --filter @resto/contracts build
pnpm --filter @resto/restaurants dev       # migrations au démarrage
```

| Variable         | Défaut                                                  | Rôle                                                   |
| ---------------- | ------------------------------------------------------- | ------------------------------------------------------ |
| `PORT`           | `3002`                                                  |                                                        |
| `DATABASE_URL`   | `postgres://resto:resto_dev@localhost:5432/restaurants` |                                                        |
| `NATS_URL`       | _(vide)_                                                | Vide : ni requêtes internes ni publication (tests)     |
| `CLOUDINARY_URL` | _(vide)_                                                | Stockage des photos et vidéos ; vide : dans PostgreSQL |
| `SEED_DEMO`      | `false`                                                 | `true` : charge les 5 restaurants de démo au démarrage |

## Tests

`pnpm --filter @resto/restaurants test` (PostgreSQL et NATS lancés, par exemple avec `pnpm infra:up`). Les tests d'intégration créent une base jetable sur le
PostgreSQL de `TEST_DATABASE_URL`, sinon `DATABASE_URL` (fourni par la CI), sinon celui de Docker Compose, et la suppriment ensuite.

## Choix techniques

- **Migrations** : fichiers `migrations/NNN_*.sql` appliqués dans l'ordre au démarrage (table
  `schema_migrations`, verrou consultatif pour plusieurs instances).
- **Recherche** : `unaccent` + `pg_trgm`, sans moteur externe. Le nom normalisé
  (`texte_normalise(nom)` : minuscules, sans accents) est indexé en GIN trigrammes. Un plat
  correspond s'il contient le texte cherché ou s'il en est proche (`<%`, petites fautes de frappe).
  Seuls les plats disponibles des restaurants `valide` sortent.
- **Horaires** : jour ISO (1 = lundi), plusieurs plages par jour, une plage dont la fermeture est
  avant l'ouverture finit le lendemain, et une plage où elles sont égales dure 24 h. `ouvertMaintenant` est calculé à l'heure d'`Africa/Douala`.
- **Inscription** : la position sur la carte et au moins un jour d'ouverture sont obligatoires (`REQUIS`).
  Une modification ne peut pas les retirer ; une ancienne fiche qui ne les a pas reste modifiable.
- **Statuts** : `en_attente` → `valide` | `refuse` ; `valide` ↔ `suspendu` (motif requis pour
  refuser ou suspendre). Un restaurant `refuse` modifié par son propriétaire repasse `en_attente`.
- **Réservations** : `services.typesTable` (10 au plus, prix d'au moins 500 FCFA) et `services.tranchesReservation` (jours,
  début, fin). `placesParCreneau` devient la somme des places des types.
- **Événements** : écrits dans la table `outbox` dans la même transaction que la donnée, puis
  publiés sur JetStream (flux `RESTAURANTS`, sujets exacts) avec l'`id` comme `Nats-Msg-Id`.
- **Requêtes internes** : `restaurants.carte.verifier`, `restaurants.restaurant.proprietaire`,
  `restaurants.reservation.config`, `restaurants.restaurant.resume`, `restaurants.image.lire` (groupe de file `restaurants`). Erreur :
  `{ erreur: { code } }`, par exemple `RESTAURANT_INTROUVABLE`.
- **Notes des avis (sprint 2)** : consommateur durable `restaurants-notes` sur le flux `AVIS`
  (`avis.avis.publie`, `avis.avis.masque`). Il réessaie tant que le flux n'existe pas. Les valeurs
  `noteMoyenne` et `nombreAvis` de l'événement sont reprises sans recalcul. Idempotence par `id`
  d'enveloppe (table `evenements_traites`) ; un événement émis (`produitLe`) avant le dernier
  appliqué est ignoré. Sans avis, `noteMoyenne` est omis et `nombreAvis` vaut 0.
- **Photos** : `POST /images` (JPEG, PNG ou WebP en base64, 2 Mo max).
- **Stockage des photos et vidéos** (`src/medias`) : Cloudinary si `CLOUDINARY_URL` est remplie, sinon (ou s'il refuse
  l'envoi) PostgreSQL. L'adresse reste `/api/v1/images/<id>` : une image publique lue sans jeton et une vidéo sont
  redirigées (302) vers le CDN ; une image privée est relayée par le service, après contrôle. Une ligne supprimée met
  son fichier dans `cloudinary_a_effacer` (déclencheur SQL), vidée chaque minute.
- **Vidéo** (facultative, une par restaurant) : `POST /videos` reçoit le fichier brut (MP4, MOV ou WebM,
  20 Mo max). `GET /videos/:id` répond par plages d'octets (`Range`) et lit PostgreSQL par morceaux, ou redirige vers Cloudinary.
  La vidéo remplacée ou retirée est effacée ; un envoi jamais enregistré l'est au suivant.
- **Types de cuisine ajoutés** : `POST /categories/cuisines` (restaurateur ou admin, 20 par compte).
  Un nom déjà connu, sans tenir compte des accents ni des majuscules, renvoie le type existant. Un type
  ajouté n'entre dans les filtres des clients qu'une fois porté par un restaurant validé.

## Données de démo

Propriétaire commun des 5 restaurants : `00000000-0000-4000-8000-000000000101` (à créer comme
compte restaurateur de démo dans le service Comptes).
