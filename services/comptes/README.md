# Service Comptes (port 3001, base `comptes`)

Inscription et connexion par téléphone (code SMS) ou e-mail, rôles, jetons. Contrat : `packages/contracts/openapi/api-v1.yaml` (tag `comptes`).

| Route                                  | Rôle                                                                                                 |
| -------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| `POST /auth/otp/demande`               | Code à 6 chiffres, 5 min, 3 envois max par numéro et par 15 min                                      |
| `POST /auth/otp/verification`          | Vérifie le code (5 essais max) ; crée le compte au premier passage (`nom` requis, `role` facultatif) |
| `POST /auth/inscription` / `connexion` | E-mail et mot de passe (bcrypt)                                                                      |
| `POST /auth/rafraichir`                | Jeton de 30 jours à usage unique ; une réutilisation révoque toute la famille                        |
| `POST /auth/deconnexion`               | Révoque la famille du jeton                                                                          |
| `GET` / `PATCH /moi`                   | Profil (nom, langue), d'après `X-Utilisateur-Id` posé par la passerelle                              |

- Jeton d'accès : JWT EdDSA (Ed25519) de 15 min, claims `sub`, `roles`, `iss=dschang-resto/comptes`, `aud=dschang-resto`. Comptes signe avec `JWT_CLE_PRIVEE` ; la passerelle vérifie avec `JWT_CLE_PUBLIQUE` (`gateway/src/auth/verificateur-jwt.ts`).
- Codes SMS : HMAC (`CODES_SMS_SECRET`) dans Redis. Sprint 1 : `EnvoyeurSmsConsole`, le code apparaît dans les logs du service.
- Événement : `comptes.utilisateur.cree`, écrit dans la table `outbox` dans la transaction de création, puis publié sur le flux `COMPTES` (créé au démarrage) avec `Nats-Msg-Id` = `id` de l'enveloppe.
- Migrations : `src/infra/migrations`, appliquées au démarrage.

## Commandes

```bash
pnpm --filter @resto/comptes build
pnpm --filter @resto/comptes cles:jwt >> .env      # paire Ed25519 de développement
ADMIN_EMAIL=... ADMIN_MOT_DE_PASSE=... pnpm --filter @resto/comptes seed:admin   # seul moyen de créer un admin
pnpm --filter @resto/comptes test                    # règles métier (sans infrastructure)
DATABASE_URL=postgres://resto:resto_dev@localhost:5432/resto \
  NATS_URL=nats://localhost:4222 pnpm --filter @resto/comptes test   # + intégration (base jetable comptes_test)
```
