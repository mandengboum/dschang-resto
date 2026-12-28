# Déploiement de la démo (hébergement gratuit Render)

## Principe

L'offre gratuite de Render donne des services web de 512 Mo qui s'endorment après 15 min sans trafic
(réveil en 1 min environ), 750 heures par mois et par espace de travail. Un service gratuit ne peut pas
recevoir de trafic du réseau privé. Six services séparés se réveilleraient donc chacun leur tour, ce qui n'est pas viable.

On déploie donc **une seule image** (`infra/render/Dockerfile`) qui contient toute la plateforme :

- `nats-server` (JetStream) en processus enfant, sur `127.0.0.1:4222` ;
- chaque service NestJS de `services/*` dans son propre _worker thread_ (`infra/render/lanceur.mjs`), avec son propre
  `PORT` (3001 à 3008) ; ils partagent `MONGODB_URL`, avec une base chacun, et se parlent en `localhost` ;
- la passerelle sur le port public fourni par Render.

Mesuré en local : passerelle + Restaurants + NATS ≈ 75 Mo. Un nouveau service dans `services/` est pris en compte
automatiquement s'il a son port dans `lanceur.mjs`.

| Élément          | Outil gratuit                                         | Limite à connaître                                                             |
| ---------------- | ----------------------------------------------------- | ------------------------------------------------------------------------------ |
| Application      | Render, service web gratuit (Docker)                  | s'endort après 15 min, réveil ≈ 1 min                                          |
| MongoDB          | MongoDB Atlas, cluster gratuit (une base par service) | 0,5 Go, 100 opérations par seconde, en pause après 30 jours sans connexion     |
| Redis            | Render Key Value gratuit                              | en mémoire : vidé à chaque redémarrage                                         |
| NATS             | dans le conteneur                                     | événements en transit perdus au redémarrage (les données restent dans MongoDB) |
| HTTPS et domaine | Render (`https://dschang-resto.onrender.com`)         | —                                                                              |

## Mise en place (une seule fois, par MB)

1. **MongoDB Atlas** : créer un cluster gratuit en région Francfort, un utilisateur et l'accès réseau `0.0.0.0/0` (l'adresse
   de Render change), puis copier l'adresse de connexion. Étapes détaillées :
   [configuration.md](configuration.md#base-de-données-mongodb). Il n'y a aucune base à créer à la main.
2. **Render** : créer un compte sur <https://render.com> avec GitHub (sans carte), puis _New → Blueprint_ et choisir
   le dépôt `dschang-resto`. Render lit `render.yaml` et crée le service web et le Key Value.
   À la question `MONGODB_URL`, coller l'adresse Atlas.
3. Attendre le premier déploiement, puis ouvrir `https://dschang-resto.onrender.com/health`.

**Service Render déjà en place** (ancienne version sur PostgreSQL) : ajouter `MONGODB_URL` dans _Environment_ **avant** de
fusionner, sinon le service s'arrête au démarrage en le disant dans son journal. `DATABASE_URL_BASE` ne sert plus. Les
données de l'ancienne base ne sont pas copiées.

Ensuite, chaque fusion dans `main` redéploie automatiquement.

## Variables secrètes à saisir dans Render

Le dépôt est public : **aucun secret dans le code**. Les secrets se saisissent dans Render → service `dschang-resto` →
_Environment_ (Render les demande à la création du Blueprint). Le lanceur transmet toutes les variables d'environnement à tous les services.

| Variable                      | Service       | Valeur                                                                                                                                                                           |
| ----------------------------- | ------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `MONGODB_URL`                 | tous          | adresse de connexion MongoDB Atlas (demandée à la création du Blueprint)                                                                                                         |
| `JWT_CLE_PRIVEE`              | Comptes       | clé privée Ed25519 au format PEM (voir ci-dessous)                                                                                                                               |
| `JWT_CLE_PUBLIQUE`            | passerelle    | clé publique Ed25519 correspondante, au format PEM                                                                                                                               |
| `CODES_SMS_SECRET`            | Comptes       | chaîne aléatoire : `openssl rand -hex 32`                                                                                                                                        |
| `PAIEMENTS_SIMULATEUR_SECRET` | Paiements     | chaîne aléatoire : `openssl rand -hex 32`                                                                                                                                        |
| `LIVRAISONS_CLE_CODE`         | Livraisons    | 32 octets aléatoires : `openssl rand -base64 32` (le service refuse de démarrer sans)                                                                                            |
| `FCM_COMPTE_SERVICE`          | Notifications | facultatif : JSON du compte de service Firebase (Firebase Cloud Messaging est gratuit), brut ou en base64. Sans lui, les push sont écrits dans le journal au lieu d'être envoyés |
| `CLOUDINARY_URL`              | Restaurants   | facultatif : `cloudinary://cle:secret@cloud`, stockage des photos et vidéos (voir [configuration.md](configuration.md)). Sans lui, elles sont dans MongoDB                       |
| `REDIS_URL`                   | tous          | rempli automatiquement par le Blueprint (Key Value)                                                                                                                              |

Clés facultatives (paiement CamPay ou Notch Pay, SMS Twilio, compte admin, CORS) : voir [configuration.md](configuration.md).
Vides, la plateforme reste en mode simulé. Avec `ADMIN_EMAIL` et `ADMIN_MOT_DE_PASSE`, le compte admin est créé au
démarrage (plus besoin de la commande `seed:admin` ci-dessous).

Génération des clés JWT, sur votre ordinateur (Node 22 et le dépôt installé) :

```bash
pnpm install && pnpm build
pnpm --filter @resto/comptes cles:jwt      # affiche JWT_CLE_PRIVEE="..." et JWT_CLE_PUBLIQUE="..."
```

ou avec OpenSSL :

```bash
openssl genpkey -algorithm ed25519 -out jwt-prive.pem
openssl pkey -in jwt-prive.pem -pubout -out jwt-public.pem
```

Les clés PEM peuvent être collées sur plusieurs lignes, ou sur une seule ligne avec des `\n`. Ne commitez jamais ces fichiers.

**Compte administrateur** : l'offre gratuite de Render n'a pas de terminal. On crée le premier admin depuis son
ordinateur, directement sur la base Atlas (autoriser d'abord votre adresse IP dans _Network Access_) :

```bash
MONGODB_URL="<adresse Atlas>" \
ADMIN_EMAIL=... ADMIN_MOT_DE_PASSE=... ADMIN_NOM=... \
pnpm --filter @resto/comptes seed:admin
```

## Ce qui est perdu au redémarrage

Render redémarre le service quand il s'endort, à chaque déploiement, ou quand il le décide.

- **NATS JetStream** est stocké dans `/tmp` du conteneur : les événements déjà publiés mais pas encore traités par
  leurs consommateurs sont perdus. Les données métier restent dans MongoDB, et ce qui n'était pas encore sorti de
  la collection `outbox` d'un service est publié au redémarrage. C'est acceptable pour la démo. Un flux SSE coupé repart
  sans reprise `Last-Event-ID`.
- **Redis** (Key Value gratuit) est vidé : codes SMS en cours, clés d'idempotence et compteurs de limite de débit.

## Pour la démo

Ouvrir `/health` une minute avant de commencer, pour réveiller le service.
