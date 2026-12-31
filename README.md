# Plateforme de restauration de Dschang

Site web et application mobile « Dschang Saveurs » pour commander, réserver et gérer des restaurants à Dschang (Cameroun).
Une seule app Flutter (Android, iOS et web) pour les 4 rôles : client, restaurateur, livreur et administrateur.
Référence fonctionnelle : le cahier des charges du projet.

## Architecture

| Dossier              | Contenu                                                                                                                      |
| -------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `apps/mobile`        | Application Flutter (voir [apps/mobile/README.md](apps/mobile/README.md))                                                    |
| `services/gateway`   | Passerelle API NestJS, point d'entrée unique `/api/v1`, port 3000                                                            |
| `services/*`         | Microservices NestJS : comptes, restaurants, commandes, réservations, paiements, livraisons, notifications, avis et rapports |
| `packages/contracts` | Contrat d'API OpenAPI (`openapi/api-v1.yaml`) et événements NATS partagés                                                    |
| `infra/`             | Docker Compose local : MongoDB 8, Redis 7, NATS JetStream et les services                                                    |
| `docs/`              | Architecture, déploiement et configuration des clés                                                                          |

**Pour lancer rapidement le site ou l'app mobile (démo, APK, iPhone, mise en ligne), suivre [docs/lancement.md](docs/lancement.md).**

## Lancer le projet en local, pas à pas

### 1. Installer les outils (une seule fois)

| Outil                                                             | Version                 | Pour quoi faire                            | Vérifier                         |
| ----------------------------------------------------------------- | ----------------------- | ------------------------------------------ | -------------------------------- |
| [Git](https://git-scm.com/)                                       | récent                  | récupérer le code                          | `git --version`                  |
| [VS Code](https://code.visualstudio.com/)                         | récent                  | éditeur                                    |                                  |
| [Flutter](https://docs.flutter.dev/get-started/install)           | 3.50 stable (Dart 3.14) | l'application                              | `flutter doctor`                 |
| [Node.js](https://nodejs.org/)                                    | 22                      | le backend                                 | `node -v`                        |
| pnpm                                                              | 10 (via Corepack)       | dépendances du backend                     | `corepack enable` puis `pnpm -v` |
| [Docker Desktop](https://www.docker.com/products/docker-desktop/) | récent                  | bases de données et services               | `docker compose version`         |
| [Android Studio](https://developer.android.com/studio)            | récent                  | émulateur Android et construction de l'APK | `flutter doctor`                 |
| Google Chrome                                                     | récent                  | lancer la version web                      |                                  |

Sous Windows, installez Flutter dans un dossier sans espace (par exemple `C:\src\flutter`) et ajoutez `C:\src\flutter\bin` au `PATH`.
Lancez `flutter doctor` et corrigez ce qu'il signale (licences Android : `flutter doctor --android-licenses`).

### 2. Récupérer le code et l'ouvrir dans VS Code

```bash
git clone https://github.com/mandengboum/dschang-resto.git
cd dschang-resto
code .
```

VS Code propose d'installer les extensions recommandées (Flutter, Dart, Prettier, Docker, YAML) : acceptez.

### 3. Lancer l'application seule, en mode démo (aucun serveur nécessaire)

Le mode démo tourne sur des données simulées dans l'app : c'est le moyen le plus rapide de tout voir.

```bash
cd apps/mobile
flutter pub get
flutter run -d chrome        # dans le navigateur
flutter devices              # liste des téléphones et émulateurs branchés
flutter run -d <appareil>    # sur un téléphone Android (débogage USB activé) ou un émulateur
```

Dans VS Code : onglet « Exécuter et déboguer », configuration **App : mode démo (sans serveur)**, puis choisir l'appareil en bas à droite.

L'écran de connexion propose un bouton par rôle (Client, Restaurateur, Livreur, Administrateur).
La langue, le panier et l'espace choisi sont gardés d'un lancement à l'autre ; les commandes de démo repartent de zéro.

### 4. Lancer le backend

Docker Desktop doit être démarré.

```bash
# à la racine du dépôt
corepack enable
pnpm install
pnpm env:preparer        # crée .env et génère les secrets (clés JWT, HMAC…) ; ne touche jamais une valeur saisie
pnpm infra:up            # construit et lance les 9 services + MongoDB, Redis et NATS (2 à 5 min la première fois)
curl http://localhost:3000/health         # {"status":"ok",...}
```

Au premier démarrage, avec `SEED_DEMO=true` (valeur par défaut), le backend crée 5 restaurants de démo et trois comptes :

| Rôle         | E-mail                                 | Mot de passe             |
| ------------ | -------------------------------------- | ------------------------ |
| Client       | `client.demo@dschang-resto.test`       | `demo-client-2026`       |
| Restaurateur | `restaurateur.demo@dschang-resto.test` | `demo-restaurateur-2026` |
| Admin        | `admin.demo@dschang-resto.test`        | `demo-admin-2026`        |

**Administrateur par défaut : `admin@gmail.com`.** `pnpm env:preparer` génère son mot de passe (`ADMIN_MOT_DE_PASSE` dans `.env`) et l'affiche une fois ; il se connecte dans l'onglet « Mot de passe » de l'écran de connexion.
Pour des raisons de sécurité, ce compte n'accepte ni code par e-mail ni Google (l'adresse Gmail n'appartient pas au projet) : voir [docs/configuration.md](docs/configuration.md#comptes--jetons-et-administrateur).

Tous les autres se connectent **avec un code à 6 chiffres reçu par e-mail** (ou par SMS), ou **avec Google**. Tant que `EMAIL_FOURNISSEUR=console`, le code s'affiche dans `pnpm infra:logs` (ligne `E-mail`). Dans l'app de démo, le code est toujours `123456`.

Créer d'autres comptes se fait depuis l'app, écran de connexion, lien **Créer un compte** (nom, e-mail, téléphone, puis code reçu par e-mail, ou bouton Google) :

- **Client** : quartier et adresse de livraison facultatifs ; un premier code reçu sur une adresse inconnue crée aussi un compte client.
- **Restaurateur** : l'app demande ensuite la fiche du restaurant : photos et logo, adresse, position sur la carte (obligatoire), quartier (« Autre » pour en écrire un absent de la liste), jours d'ouverture et horaires de chaque jour (obligatoires), services, WhatsApp, e-mail, responsable (nom, fonction, CNI facultative), papiers facultatifs (NIU, RCCM ; « NA » si non disponible) et compte Mobile Money d'encaissement. Les informations privées ne sont visibles que du restaurateur et de l'admin. Le restaurant reste « en attente » jusqu'à validation par un admin (Admin, onglet Restaurants), mais la carte (avec la photo de chaque plat) peut déjà être préparée.
- **Livreur** : téléphone, n° de CNI et quartiers desservis obligatoires ; photo, photo de la CNI (visible de l'admin seulement), permis et immatriculation pour une moto, compte Mobile Money et contact d'urgence facultatifs. Le profil reste « en attente » jusqu'à validation par un admin (Admin, Comptes, Livreurs). Une fois validé, le livreur peut **demander à travailler avec un restaurant** depuis son profil ; le restaurateur accepte dans son onglet Livreurs.
- **Admin** : jamais depuis l'app. Le compte de `ADMIN_EMAIL`, ou un admin existant qui coche « Administrateur » dans Admin, Comptes, bouton **Rôles**.

**Tout compte est d'abord client** : un restaurateur, un livreur et un admin commandent et réservent avec le même compte, en plus de leurs propres écrans. Ils passent d'un espace à l'autre avec la barre « Client | Restaurateur » en haut des onglets sur téléphone, ou le menu des espaces en haut sur grand écran. Un client peut aussi devenir restaurateur ou livreur plus tard depuis son profil.

| Outil                  | Adresse locale                         |
| ---------------------- | -------------------------------------- |
| Passerelle API         | http://localhost:3000/api/v1           |
| Santé de la passerelle | http://localhost:3000/health           |
| MongoDB                | localhost:27017 (une base par service) |
| Redis                  | localhost:6379                         |
| NATS / supervision     | localhost:4222 / http://localhost:8222 |

Commandes utiles :

```bash
pnpm infra:logs                                                       # journaux de tous les services
docker compose --env-file .env -f infra/docker-compose.yml ps         # état des conteneurs
pnpm infra:down                                                       # tout arrêter (les données restent)
docker compose --env-file .env -f infra/docker-compose.yml down -v    # tout arrêter et effacer les bases
```

### 5. Brancher l'application sur le backend local

L'adresse du serveur se donne au lancement avec `--dart-define=API_URL=...` ; sans elle, l'app reste en mode démo.

| Où tourne l'app             | Commande                                                                   |
| --------------------------- | -------------------------------------------------------------------------- |
| Chrome sur le PC            | `flutter run -d chrome --dart-define=API_URL=http://localhost:3000/api/v1` |
| Émulateur Android           | `flutter run --dart-define=API_URL=http://10.0.2.2:3000/api/v1`            |
| Téléphone sur le même Wi-Fi | `flutter run --dart-define=API_URL=http://<IP-du-PC>:3000/api/v1`          |

Dans VS Code, les configurations **App : backend local (Chrome, PC)** et **App : backend local (émulateur Android)** font la même chose.
L'adresse IP du PC s'obtient avec `ipconfig` (Windows) ou `ip addr` (Linux, macOS).
Le `http://` non chiffré n'est autorisé sur Android qu'en débogage (`flutter run`) ; un APK release doit viser une adresse `https://`.
La version web lancée dans Chrome doit être autorisée par la passerelle (CORS, variable `CORS_ORIGINES`) : voir [docs/configuration.md](docs/configuration.md).

### 6. Clés d'API (paiement, e-mails, SMS, Google, notifications)

Sans clé, chaque service externe tourne en mode simulé : le paiement Mobile Money réussit sans débit, les codes (e-mail ou SMS) et les notifications s'écrivent dans les journaux, et le bouton Google indique qu'il n'est pas configuré.
Pour passer en réel, remplissez les variables de `.env` puis relancez `pnpm infra:up` (seuls les services concernés redémarrent).
La liste des clés, où les obtenir et ce que fait le mode simulé sont dans [docs/configuration.md](docs/configuration.md) et commentés dans [.env.example](.env.example).

### 7. Tester

```bash
# backend (à la racine ; MongoDB, Redis et NATS doivent tourner pour les tests d'intégration)
pnpm format:check && pnpm build && pnpm lint && pnpm test

# application
cd apps/mobile
flutter analyze
flutter test                          # contrat, API, panier, persistance, parcours des 4 rôles
flutter test tool/captures_test.dart  # captures PNG des écrans dans build/captures/
```

### 8. Construire l'APK et la version web

```bash
cd apps/mobile
flutter build apk --release                                         # mode démo
flutter build apk --release --dart-define=API_URL=https://<serveur>/api/v1   # branché sur un serveur
flutter build web --release --wasm                                  # site dans build/web
```

L'APK se trouve dans `apps/mobile/build/app/outputs/flutter-apk/app-release.apk` : copiez-le sur le téléphone et ouvrez-le (autorisez l'installation depuis cette source).
Il est signé avec la clé de débogage : bon pour tester, pas pour le Play Store.
Pour servir la version web en local : `cd build/web && python -m http.server 8080`, puis http://localhost:8080.

La CI construit aussi l'APK de démo et la version web à chaque pull request : onglet **Actions** du dépôt, job « Flutter (APK de démo et build web) », section **Artifacts**.
La démo web en ligne est publiée à chaque fusion sur `main` : https://mandengboum.github.io/dschang-resto/.

## En cas de problème

| Symptôme                                           | Solution                                                                                                 |
| -------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| `flutter` ou `pnpm` introuvable                    | Ajouter Flutter au `PATH`, lancer `corepack enable`, rouvrir le terminal                                 |
| `port is already allocated` au lancement de Docker | Un autre programme utilise le port : changer `GATEWAY_PORT`, `MONGO_PORT`… dans `.env`                   |
| L'app affiche « Pas de connexion » avec le backend | Vérifier `curl http://localhost:3000/health` ; sur émulateur, utiliser `10.0.2.2`, pas `localhost`       |
| Toute route répond 401                             | `JWT_CLE_PUBLIQUE` est vide dans `.env` : lancer `pnpm env:preparer` puis `pnpm infra:up`                |
| `mongo` s'arrête aussitôt                          | Processeur ancien (sans AVX), que MongoDB 8 refuse : mettre une adresse MongoDB Atlas dans `MONGODB_URL` |
| `comptes` redémarre en boucle                      | `JWT_CLE_PRIVEE` vide ou abîmée : la vider avec `JWT_CLE_PUBLIQUE`, puis `pnpm env:preparer`             |
| Le paiement CamPay reste « en attente » en local   | Normal sans tunnel : CamPay ne joint pas `localhost` ; le statut est relu toutes les 30 s                |
| Un test Flutter échoue sur `tokens.g.dart`         | `dart run tool/generer_tokens.dart` dans `apps/mobile`                                                   |
| Textes FR/EN modifiés sans effet                   | `flutter gen-l10n` dans `apps/mobile`                                                                    |

## Contribuer

Voir [CONTRIBUTING.md](CONTRIBUTING.md).
