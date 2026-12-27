# Service Restaurants

Fiche restaurant, carte, catégories (quartiers, cuisines), recherche par plat avec filtres et
validation par l'admin. Port **3002**, base PostgreSQL **`restaurants`**.

## Lancer en local

```bash
pnpm infra:up                              # PostgreSQL, Redis, NATS
pnpm --filter @resto/contracts build
pnpm --filter @resto/restaurants dev       # migrations au démarrage
```

| Variable       | Défaut                                                  | Rôle                                                   |
| -------------- | ------------------------------------------------------- | ------------------------------------------------------ |
| `PORT`         | `3002`                                                  |                                                        |
| `DATABASE_URL` | `postgres://resto:resto_dev@localhost:5432/restaurants` |                                                        |
| `NATS_URL`     | _(vide)_                                                | Vide : ni requêtes internes ni publication (tests)     |
| `SEED_DEMO`    | `false`                                                 | `true` : charge les 5 restaurants de démo au démarrage |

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
- **Statuts** : `en_attente` → `valide` | `refuse` ; `valide` ↔ `suspendu` (motif requis pour
  refuser ou suspendre). Un restaurant `refuse` modifié par son propriétaire repasse `en_attente`.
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
- **Photos** : URL seulement au sprint 1.

## Données de démo

Propriétaire commun des 5 restaurants : `00000000-0000-4000-8000-000000000101` (à créer comme
compte restaurateur de démo dans le service Comptes).
