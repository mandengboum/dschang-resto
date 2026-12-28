# Service Comptes (port 3001, base `comptes`)

Inscription et connexion par téléphone (code SMS) ou e-mail, rôles, jetons. Contrat : `packages/contracts/openapi/api-v1.yaml` (tag `comptes`).

| Route                                  | Rôle                                                                                                          |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| `POST /auth/otp/demande`               | Code à 6 chiffres, 5 min, 3 envois max par numéro et par 15 min                                               |
| `POST /auth/otp/verification`          | Vérifie le code (5 essais max) ; crée le compte au premier passage (`nom` requis, `role` facultatif)          |
| `POST /auth/inscription` / `connexion` | E-mail et mot de passe (bcrypt)                                                                               |
| `POST /auth/email/demande`             | Code à 6 chiffres par e-mail, 10 min, mêmes limites que le SMS ; rien n'est envoyé pour un compte admin       |
| `POST /auth/email/verification`        | Vérifie le code ; crée le compte au premier passage (`nom` requis, `role` facultatif)                         |
| `POST /auth/google`                    | Jeton d'identité Google vérifié localement (JWKS) ; retrouve le compte par identifiant Google puis par e-mail |
| `POST /auth/rafraichir`                | Jeton de 30 jours à usage unique ; une réutilisation révoque toute la famille                                 |
| `POST /auth/deconnexion`               | Révoque la famille du jeton                                                                                   |
| `GET` / `PATCH /moi`                   | Profil (nom, langue), d'après `X-Utilisateur-Id` posé par la passerelle                                       |
| `GET /admin/utilisateurs`              | Admin : comptes, plus récents d'abord ; filtres `role`, `statut`, `q` (nom, téléphone, e-mail)                |
| `POST /admin/utilisateurs/{id}/statut` | Admin : `suspendu` (motif requis) ou `actif` ; la suspension révoque les jetons de rafraîchissement           |

- Jeton d'accès : JWT EdDSA (Ed25519) de 15 min, claims `sub`, `roles`, `iss=dschang-resto/comptes`, `aud=dschang-resto`. Comptes signe avec `JWT_CLE_PRIVEE` ; la passerelle vérifie avec `JWT_CLE_PUBLIQUE` (`gateway/src/auth/verificateur-jwt.ts`).
- Codes SMS : HMAC (`CODES_SMS_SECRET`) dans Redis. Envoi par `SMS_FOURNISSEUR` : `console` (défaut, le code apparaît dans les logs) ou `twilio` (`TWILIO_*`). Une panne du fournisseur renvoie 503.
- Compte suspendu : connexion (e-mail ou SMS) et rafraîchissement refusés avec 403 `COMPTE_SUSPENDU` ; le jeton d'accès en cours reste valable au plus 15 min.
- Au démarrage : comptes de démo si `SEED_DEMO=true`, compte admin si `ADMIN_EMAIL` et `ADMIN_MOT_DE_PASSE` (`src/outils/amorcage.ts`).
- Conditions : aucun compte ne se crée sans `conditionsVersion` = `VERSION_CONDITIONS` (400 `CONDITIONS_REQUISES`) ; `POST /moi/conditions` pour un compte déjà ouvert.
- Suppression : `DELETE /moi` vérifie auprès de Commandes et Restaurants qu'aucune commande n'est en cours, efface le compte et publie `comptes.utilisateur.supprime`.
- Événement : `comptes.utilisateur.cree`, écrit dans la collection `outbox` dans la transaction de création, puis publié sur le flux `COMPTES` (créé au démarrage) avec `Nats-Msg-Id` = `id` de l'enveloppe.
- Rôles : tout compte a toujours `client`, y compris un restaurateur, un livreur ou un admin (il commande et réserve avec le même compte) ; `POST /admin/utilisateurs` et `.../roles` l'ajoutent s'il manque. `admin` : par le seed ou par un autre admin.
- Requêtes internes NATS (groupe `comptes`, `src/nats`) :
  - `comptes.utilisateur.ajouter_role` (Livraisons) : ajoute `livreur` par `utilisateurId` ou `telephone`. Par téléphone inconnu, crée le compte (`client` + `livreur`, nom « Livreur » par défaut), qui se connecte ensuite par SMS. Idempotent (`cree=false` si le rôle est déjà là). Publie `comptes.utilisateur.roles_modifies` via l'outbox ; le rôle entre dans le jeton au rafraîchissement suivant.
  - `comptes.utilisateur.contact` (Notifications) : langue, nom, téléphone.
  - Erreurs `{ erreur: { code } }` : `VALIDATION`, `UTILISATEUR_INTROUVABLE`, `SERVICE_INDISPONIBLE`.
- Collections, règles et index : `src/db/collections.ts`, créés au démarrage.

## Commandes

```bash
pnpm --filter @resto/comptes build
pnpm --filter @resto/comptes cles:jwt >> .env      # paire Ed25519 de développement
ADMIN_EMAIL=... ADMIN_MOT_DE_PASSE=... pnpm --filter @resto/comptes seed:admin   # seul moyen de créer un admin
pnpm --filter @resto/comptes seed:demo               # comptes de démo ci-dessous (idempotent)
pnpm --filter @resto/comptes test                    # règles métier (sans infrastructure)
MONGODB_URL='mongodb://localhost:27017/?directConnection=true' \
  NATS_URL=nats://localhost:4222 pnpm --filter @resto/comptes test   # + intégration (base jetable comptes_test)
```

## Comptes de démo (valeurs de test uniquement)

Créés par `seed:demo` avec des ids fixes. Mots de passe publics : ne jamais lancer ce seed sur un serveur ouvert à de vrais utilisateurs.
Connexion par e-mail et mot de passe, ou par SMS avec le numéro (le code apparaît dans les logs du service).

| Rôle                                                           | Id                                     | E-mail                                 | Mot de passe             | Téléphone       |
| -------------------------------------------------------------- | -------------------------------------- | -------------------------------------- | ------------------------ | --------------- |
| client + restaurateur (propriétaire des 5 restaurants de démo) | `00000000-0000-4000-8000-000000000101` | `restaurateur.demo@dschang-resto.test` | `demo-restaurateur-2026` | `+237690000101` |
| admin                                                          | `00000000-0000-4000-8000-000000000102` | `admin.demo@dschang-resto.test`        | `demo-admin-2026`        | `+237690000102` |
| client                                                         | `00000000-0000-4000-8000-000000000103` | `client.demo@dschang-resto.test`       | `demo-client-2026`       | `+237690000103` |

Les comptes administrateurs se connectent uniquement par mot de passe : code e-mail et Google renvoient
`MOT_DE_PASSE_REQUIS` (403). L'admin par défaut (`ADMIN_EMAIL`, `admin@gmail.com` par défaut) est créé au démarrage si
`ADMIN_MOT_DE_PASSE` est défini (`src/outils/amorcage.ts`).
