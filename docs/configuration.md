# Configuration : les clés du fichier `.env`

Toute la configuration passe par des variables d'environnement. En local, elles vivent dans le fichier `.env` à la
racine du dépôt (jamais commité), lu par Docker Compose. En ligne (Render), elles se saisissent dans le tableau de
bord de l'hébergeur (voir [deploiement.md](deploiement.md)).

## En bref

```bash
pnpm env:preparer   # crée .env depuis .env.example et génère les secrets internes
pnpm infra:up       # construit et lance toute la plateforme avec Docker
```

Sans aucune clé externe, **tout fonctionne en mode simulé** : paiement Mobile Money sans débit, code SMS affiché dans
le journal, notifications push écrites dans le journal. On ajoute les vraies clés au fur et à mesure, puis on relance
avec `pnpm infra:up` (seuls les services modifiés redémarrent).

| Groupe                        | Sans clé (mode simulé)                 | Avec les clés                        | Qui fournit la clé          |
| ----------------------------- | -------------------------------------- | ------------------------------------ | --------------------------- |
| Jetons, HMAC, codes de remise | générés par `pnpm env:preparer`        | —                                    | automatique                 |
| Paiement Mobile Money         | simulateur : réussi au bout de 5 s     | CamPay ou Notch Pay (test ou réel)   | compte marchand             |
| Codes de connexion par e-mail | code écrit dans `docker compose logs`  | Brevo, Resend ou SMTP (Gmail…)       | compte d'envoi d'e-mails    |
| Connexion Google              | bouton Google refusé par le serveur    | `GOOGLE_CLIENT_IDS` + build de l'app | Google Cloud (gratuit)      |
| SMS des codes de connexion    | code écrit dans `docker compose logs`  | Twilio                               | compte Twilio               |
| Notifications push (serveur)  | push écrits dans le journal            | Firebase Cloud Messaging             | projet Firebase (gratuit)   |
| Notifications push (app)      | aucune demande d'autorisation          | `--dart-define=FIREBASE_*` au build  | même projet Firebase        |
| Base de données               | MongoDB local, lancé par Docker        | MongoDB Atlas, en ligne              | compte Atlas (gratuit)      |
| Photos et vidéos              | stockées dans MongoDB                  | stockées sur Cloudinary              | compte Cloudinary (gratuit) |
| Compte administrateur         | `admin@gmail.com`, mot de passe généré | `ADMIN_EMAIL` + `ADMIN_MOT_DE_PASSE` | vous                        |

`pnpm env:preparer` ne remplace jamais une valeur déjà saisie. Relancez-le après une mise à jour du dépôt : il ajoute
les nouvelles clés de `.env.example` à votre `.env`.

## Infrastructure locale

| Clé                                                          | Rôle                                                                     |
| ------------------------------------------------------------ | ------------------------------------------------------------------------ |
| `MONGO_PORT`, `REDIS_PORT`, `NATS_PORT`, `NATS_MONITOR_PORT` | ports publiés sur votre machine                                          |
| `GATEWAY_PORT` … `AVIS_RAPPORTS_PORT`                        | ports publiés de la passerelle (3000) et de chaque service (3001-3008)   |
| `SEED_DEMO`                                                  | `true` : 5 restaurants et 3 comptes de démo. `false` sur un vrai serveur |

Changez un port s'il est déjà pris sur votre machine (par exemple un MongoDB déjà installé : `MONGO_PORT=27018`).

## Base de données (MongoDB)

| Clé           | Rôle                                                                                          |
| ------------- | --------------------------------------------------------------------------------------------- |
| `MONGODB_URL` | adresse du serveur MongoDB, la même pour tous les services. Vide : le MongoDB local de Docker |

En local, il n'y a rien à faire : `pnpm infra:up` lance MongoDB avec le reste. Pour voir les données, ouvrir
`mongodb://localhost:27017/?directConnection=true` avec [MongoDB Compass](https://www.mongodb.com/products/tools/compass).

Pour utiliser **MongoDB Atlas** (en ligne, offre gratuite) :

1. Créer un compte sur <https://cloud.mongodb.com>, puis un cluster **Free** en région Francfort (`eu-central-1`).
2. **Database Access** : créer un utilisateur avec le droit _Read and write to any database_. Prendre un mot de passe
   fait seulement de lettres et de chiffres : un caractère comme `@` ou `/` casserait l'adresse.
3. **Network Access** : autoriser votre adresse IP. Pour Render, dont l'adresse change, autoriser `0.0.0.0/0` (toutes) :
   le mot de passe est alors la seule protection, il doit être long.
4. **Connect > Drivers** : copier l'adresse, y mettre l'utilisateur et le mot de passe, et la coller dans `MONGODB_URL`.
   Forme : `mongodb+srv://<utilisateur>:<mot de passe>@<cluster>.mongodb.net/`.
5. Relancer. Chaque service crée tout seul sa base (`comptes`, `restaurants`, `commandes`…), ses collections et ses index.

Cette adresse contient un mot de passe : ne jamais la mettre dans le code, dans `.env.example` ou dans un message.
La même adresse en local et en ligne veut dire **les mêmes données** : garder `MONGODB_URL` vide en local pour essayer
sans risque. Un MongoDB installé soi-même doit être en « replica set », sinon les transactions sont refusées.

Limites de l'offre gratuite : 0,5 Go, 100 opérations par seconde, mise en pause après 30 jours sans connexion, pas de
sauvegarde incluse ([détail](https://www.mongodb.com/docs/atlas/reference/free-shared-limitations/)). Ranger les photos et
vidéos sur Cloudinary pour ne pas remplir la base.

Réglages facultatifs : `MONGODB_POOL_MAX` (connexions par service, 10 par défaut) et `OUTBOX_INTERVALLE_MS` (relecture des
événements en attente, 2000 par défaut).

## Passerelle

| Clé             | Rôle                                                                                                                                                                                               |
| --------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `CORS_ORIGINES` | origines autorisées à appeler l'API depuis un navigateur (app Flutter web), séparées par des virgules. Vide : toutes. En production, mettre l'adresse du site, ex. `https://mandengboum.github.io` |

## Comptes : jetons et administrateur

| Clé                                              | Rôle                                                                                                                                                                                                                                                                                                       | Valeur                                                          |
| ------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------- |
| `JWT_CLE_PRIVEE`, `JWT_CLE_PUBLIQUE`             | paire Ed25519 : Comptes signe les jetons, la passerelle les vérifie                                                                                                                                                                                                                                        | générées par `pnpm env:preparer`                                |
| `CODES_SMS_SECRET`                               | secret du HMAC des codes SMS (seul le HMAC est stocké)                                                                                                                                                                                                                                                     | généré                                                          |
| `ADMIN_EMAIL`, `ADMIN_MOT_DE_PASSE`, `ADMIN_NOM` | compte administrateur créé au démarrage de Comptes, ou rôle admin et mot de passe donnés au compte si l'e-mail existe. Changer la valeur puis redémarrer remet ce mot de passe, même si l'admin en a choisi un autre dans l'app (Profil > Changer mon mot de passe). Mot de passe de 12 caractères minimum | `admin@gmail.com` ; mot de passe généré par `pnpm env:preparer` |

Aucune route publique ne donne le rôle admin : c'est le seul moyen de créer un administrateur. Sans
`ADMIN_MOT_DE_PASSE`, aucun administrateur n'est créé (le service l'écrit dans son journal).

**L'administrateur se connecte uniquement par e-mail + mot de passe** (onglet « Mot de passe » de l'écran de
connexion). Le code par e-mail et Google lui sont refusés (erreur `MOT_DE_PASSE_REQUIS`) : l'adresse par défaut
`admin@gmail.com` est une vraie boîte Gmail qui n'appartient pas au projet, et son propriétaire ne doit pas pouvoir
ouvrir l'administration avec un code reçu dans sa boîte. Une demande de code pour un compte admin ne déclenche
d'ailleurs aucun envoi. Pour plus de confort, remplacez `ADMIN_EMAIL` par une adresse à vous et gardez le mot de
passe dans un gestionnaire de mots de passe.

## Codes de connexion par e-mail

Les clients, restaurateurs et livreurs se connectent avec un code à 6 chiffres reçu par e-mail (valable 10 minutes,
5 essais). Le premier code pour une adresse inconnue crée le compte. Seul le HMAC du code est stocké (même secret que
les codes SMS, `CODES_SMS_SECRET`).

| Clé                                                               | Rôle                                                                                                                |
| ----------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `EMAIL_FOURNISSEUR`                                               | `console` (défaut) : le code s'affiche dans `docker compose logs comptes`. `brevo`, `resend` ou `smtp` : envoi réel |
| `EMAIL_EXPEDITEUR`                                                | adresse d'expédition, ex. `Dschang Saveurs <no-reply@votre-domaine.cm>`                                             |
| `BREVO_CLE_API`                                                   | clé API Brevo (`xkeysib-…`)                                                                                         |
| `RESEND_CLE_API`                                                  | clé API Resend (`re_…`)                                                                                             |
| `SMTP_HOTE`, `SMTP_PORT`, `SMTP_UTILISATEUR`, `SMTP_MOT_DE_PASSE` | serveur SMTP (port 587 STARTTLS ou 465 TLS)                                                                         |

Trois façons d'obtenir l'envoi réel, de la plus simple à la plus solide :

- **Gmail (SMTP), pour démarrer** : activer la validation en deux étapes du compte Google, puis créer un « mot de
  passe d'application » sur <https://myaccount.google.com/apppasswords>. Mettre `EMAIL_FOURNISSEUR=smtp`,
  `SMTP_HOTE=smtp.gmail.com`, `SMTP_PORT=587`, `SMTP_UTILISATEUR=votre.adresse@gmail.com`, `SMTP_MOT_DE_PASSE=` les 16
  lettres. Limite d'environ 500 e-mails par jour.
- **Brevo** (300 e-mails/jour gratuits) : créer un compte sur <https://www.brevo.com>, déclarer l'adresse
  d'expédition dans _Senders, Domains & Dedicated IPs_, puis créer une clé dans _SMTP & API > API keys_.
  `EMAIL_FOURNISSEUR=brevo`, `BREVO_CLE_API=…`, `EMAIL_EXPEDITEUR=` l'adresse déclarée.
- **Resend** (3 000 e-mails/mois gratuits) : créer un compte sur <https://resend.com>, vérifier votre nom de domaine
  (enregistrements DNS fournis), puis _API Keys > Create_. `EMAIL_FOURNISSEUR=resend`, `RESEND_CLE_API=re_…`.

Avec Brevo ou Resend, vérifier un nom de domaine (SPF, DKIM) évite que les codes arrivent dans les spams. Si l'envoi
échoue, l'app reçoit une erreur 503 et peut redemander un code.

## Connexion Google

| Variable               | Où                              | Rôle                                                                                                                      |
| ---------------------- | ------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `GOOGLE_CLIENT_IDS`    | `.env` (serveur)                | identifiants clients OAuth acceptés, séparés par des virgules. Vide : Google refusé                                       |
| `GOOGLE_CLIENT_ID`     | build de l'app (web et Android) | identifiant du client **Web** (`…apps.googleusercontent.com`). Absent : le bouton explique que Google n'est pas configuré |
| `GOOGLE_CLIENT_ID_IOS` | build de l'app (iOS)            | identifiant du client iOS                                                                                                 |

Le serveur vérifie lui-même le jeton Google (signature, émetteur, audience, expiration, e-mail vérifié) : aucune clé
secrète Google n'est nécessaire. Le compte est retrouvé par son identifiant Google, sinon par son e-mail.

Obtenir les identifiants (gratuit) :

1. Sur <https://console.cloud.google.com>, créer un projet, puis _API et services > Écran de consentement OAuth_ :
   type « Externe », nom de l'app, e-mail d'assistance, logo facultatif. Publier l'app pour sortir du mode test.
2. _API et services > Identifiants > Créer des identifiants > ID client OAuth_ :
   - **Application Web** (obligatoire, sert aussi à Android) : ajouter dans « Origines JavaScript autorisées »
     l'adresse du site (`https://mandengboum.github.io`) et `http://localhost:8080` pour les essais.
   - **Android** : nom du paquet de l'app et empreinte SHA-1 de la clé de signature (`cd apps/mobile/android &&
./gradlew signingReport`). Rien à copier dans l'app : Google reconnaît l'app à son empreinte.
   - **iOS** (si l'app iOS est publiée) : identifiant de bundle. Ajouter aussi le « schéma d'URL inversé » du client
     iOS dans `apps/mobile/ios/Runner/Info.plist` (`CFBundleURLTypes`).
3. Mettre tous les identifiants dans `GOOGLE_CLIENT_IDS` (Web en premier), puis construire l'app avec
   `--dart-define=GOOGLE_CLIENT_ID=<client Web>` (et `GOOGLE_CLIENT_ID_IOS=<client iOS>` pour iOS), ou les mettre
   dans `apps/mobile/config.json` (voir `config.example.json`).

Comme pour le code par e-mail, Google refuse l'accès aux comptes administrateurs.

## SMS des codes de connexion

| Clé                 | Rôle                                                                                                                        |
| ------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| `SMS_FOURNISSEUR`   | `console` (défaut) : le code s'affiche dans `docker compose logs comptes`. `twilio` : envoi réel                            |
| `TWILIO_COMPTE_SID` | « Account SID » (commence par `AC`)                                                                                         |
| `TWILIO_JETON`      | « Auth Token »                                                                                                              |
| `TWILIO_EXPEDITEUR` | numéro Twilio (`+1…`), nom d'expéditeur alphanumérique (`DschangResto`, 11 caractères max) ou service de messagerie (`MG…`) |

Obtenir les clés : créer un compte sur <https://www.twilio.com/try-twilio>, puis la page d'accueil de la console
affiche le SID et le jeton. Vérifier dans _Messaging > Settings > Geo permissions_ que le Cameroun (+237) est autorisé.
Le compte d'essai n'envoie qu'aux numéros vérifiés. Si Twilio refuse un envoi, l'app reçoit une erreur 503 et peut
redemander un code.

## Paiement Mobile Money

| Clé                                         | Rôle                                                                                      |
| ------------------------------------------- | ----------------------------------------------------------------------------------------- |
| `PAIEMENTS_FOURNISSEUR`                     | agrégateur des nouveaux paiements : `simulateur` (défaut), `campay` ou `notchpay`         |
| `PAIEMENTS_SIMULATEUR_SECRET`               | secret HMAC des notifications du simulateur (généré). Requis seulement avec le simulateur |
| `CAMPAY_UTILISATEUR`, `CAMPAY_MOT_DE_PASSE` | « App username » et « App password » de votre application CamPay                          |
| `CAMPAY_CLE_WEBHOOK`                        | « Webhook key » : vérifie la signature (JWT HS256) des rappels CamPay                     |
| `CAMPAY_URL`                                | `https://demo.campay.net` (test, défaut) ou `https://www.campay.net` (production)         |
| `NOTCHPAY_CLE_PUBLIQUE`                     | clé publique (`pk_test_…` en test)                                                        |
| `NOTCHPAY_CLE_PRIVEE`                       | clé privée, facultative (en-tête `X-Grant`, exigée par certains comptes)                  |
| `NOTCHPAY_HASH_WEBHOOK`                     | « Hash key » des webhooks (HMAC-SHA256)                                                   |

**CamPay (recommandé).** Créer un compte sur <https://www.campay.net>, puis une application. Le compte de test
(`demo.campay.net`) donne des clés et des numéros de test, avec des montants de 25 FCFA maximum. Dans les réglages de
l'application, renseigner l'adresse de rappel (webhook) :

```
https://<adresse publique de la passerelle>/api/v1/paiements/notifications/campay
```

CamPay peut appeler cette adresse en GET ou en POST ; les deux sont acceptés. La signature du champ `signature` est
vérifiée avec `CAMPAY_CLE_WEBHOOK` : sans la bonne clé, le rappel est refusé (401) et le paiement est rattrapé par une
lecture de statut toutes les 30 s.

**Remboursements.** Une commande payée puis refusée ou annulée est remboursée automatiquement. Avec CamPay, c'est un
retrait depuis votre solde : autorisez les retraits par API dans les réglages de l'application CamPay et gardez un solde
suffisant. Avec Notch Pay, renseignez `NOTCHPAY_CLE_PRIVEE`. Tant que l'agrégateur refuse, la demande est retentée et
l'erreur est dans les journaux du service Paiements.

**Paie des livreurs.** La plateforme envoie le gain des courses payées en Mobile Money avec les mêmes retraits CamPay :
retraits par API autorisés et solde suffisant sont donc indispensables. Si le solde manque, l'envoi est retenté tout seul
et le livreur voit son gain « en attente ». Notch Pay ne paie pas les livreurs. Les courses en espèces non remises sont
payées par le solde de la plateforme, 7 jours après.

**Notch Pay (repli).** Compte sur <https://business.notchpay.co>, clés dans _Settings > API keys_. Adresse du webhook :
`https://<passerelle>/api/v1/paiements/notifications/notchpay`. À vérifier en mode test avant la production : la
documentation de Notch Pay varie d'une page à l'autre sur la forme des réponses ; le code lit les deux formes connues.

**En local**, CamPay et Notch Pay ne peuvent pas joindre `localhost` : les rappels n'arrivent pas, mais le paiement
est quand même finalisé par le rattrapage (lecture du statut toutes les 30 s). Pour recevoir les rappels, exposer la
passerelle avec un tunnel (`cloudflared tunnel --url http://localhost:3000`, ou ngrok) et mettre cette adresse dans
le tableau de bord de l'agrégateur.

**Passer en production** : tous les agrégateurs exigent une entreprise immatriculée (RCCM, NIU). Changer seulement les
clés et `CAMPAY_URL=https://www.campay.net` ; le code ne change pas. Un agrégateur dont les clés restent présentes
continue de traiter ses rappels même s'il n'est plus l'agrégateur actif.

## Photos et vidéos (Cloudinary)

| Clé              | Rôle                                                                                                       |
| ---------------- | ---------------------------------------------------------------------------------------------------------- |
| `CLOUDINARY_URL` | `cloudinary://<API key>:<API secret>@<cloud name>`. Vide : les photos et vidéos sont stockées dans MongoDB |

1. Créer un compte gratuit sur <https://cloudinary.com>.
2. Dans la console, _Settings > API Keys_ : copier la ligne `CLOUDINARY_URL=…` et y remettre l'API key et l'API secret
   s'ils sont masqués.
3. La coller dans `.env` (en local) ou dans Render > _Environment_ (en ligne), puis relancer. Elle
   contient un secret : ne jamais la mettre dans le code, un message ou une variable GitHub du site.
4. Le journal du service Restaurants affiche `Photos et vidéos : Cloudinary`.

Seuls les nouveaux envois vont sur Cloudinary, dans le dossier `dschang-resto` ; les fichiers déjà dans MongoDB y
restent et continuent de s'afficher. Les photos privées (pièces d'identité, preuves de livraison) y sont en accès
`authenticated` : le serveur les lit avec une signature et ne donne jamais leur adresse. Si Cloudinary refuse ou ne
répond pas, l'envoi est gardé dans MongoDB et le journal dit pourquoi. **Ne pas vider la clé ni changer de compte**
une fois en service : les photos privées déjà envoyées ne seraient plus lisibles.

## Livraisons

| Clé                   | Rôle                                                                                                                                             |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `LIVRAISONS_CLE_CODE` | clé de chiffrement AES-256-GCM des codes de remise (générée). Ne pas la changer en cours de route : les codes déjà émis deviendraient illisibles |

## Notifications push (Firebase Cloud Messaging, gratuit)

Un seul projet Firebase sert au serveur et à l'app.

1. Créer un projet sur <https://console.firebase.google.com> (Google Analytics facultatif).
2. **Serveur** : _Paramètres du projet > Comptes de service > Générer une nouvelle clé privée_. Un fichier JSON est
   téléchargé. Le mettre dans `FCM_COMPTE_SERVICE`, soit sur une seule ligne, soit encodé en base64 :
   `base64 -w0 compte-service.json` (macOS : `base64 -i compte-service.json`). Ne jamais commiter ce fichier.
3. **App** : _Paramètres du projet > Général > Vos applications_, ajouter une application Web (et Android si besoin).
   Firebase affiche `apiKey`, `appId`, `messagingSenderId` et `projectId`. Pour le web, générer aussi une clé VAPID
   dans _Cloud Messaging > Certificats Web Push_. Ces valeurs ne sont pas secrètes ; elles se passent au build :

```bash
flutter run -d chrome \
  --dart-define=API_URL=http://localhost:3000/api/v1 \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_VAPID_KEY=...
```

Pour ne pas tout retaper, les mettre dans un fichier `apps/mobile/config.json` (ignoré par git, modèle dans
`apps/mobile/config.example.json`) et lancer `flutter run --dart-define-from-file=config.json`.

| Variable                                                                           | Où               | Sans elle                                                                                                        |
| ---------------------------------------------------------------------------------- | ---------------- | ---------------------------------------------------------------------------------------------------------------- |
| `FCM_COMPTE_SERVICE`                                                               | `.env` (serveur) | push écrits dans `docker compose logs notifications`                                                             |
| `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID` | build de l'app   | l'app ne demande pas l'autorisation et n'enregistre pas d'appareil ; la boîte de notifications marche quand même |
| `FIREBASE_VAPID_KEY`                                                               | build web        | pas de push dans le navigateur                                                                                   |

### Ce qui marche sans Firebase

Tant que l'app ou le site est ouvert, la boîte est relue toutes les 20 s : pastille sur la cloche, bannière à
l'arrivée et, sur ordinateur, alerte du navigateur si l'onglet est en arrière-plan (bouton « Activer les alertes » de
l'écran Notifications). Firebase, gratuit lui aussi, est nécessaire pour être prévenu **app ou site fermé**.

Pour le push web, lancer aussi `dart run tool/config_firebase_web.dart` dans `apps/mobile` avant le build.

## App Flutter : réel ou démo

| Variable (`--dart-define`)             | Rôle                                                                                                                                                                                |
| -------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `API_URL`                              | adresse de la passerelle, ex. `http://localhost:3000/api/v1`. Absente : mode démo (données simulées, aucun serveur)                                                                 |
| `CARTE_TUILES_URL`                     | fond de carte. Absente : tuiles publiques OpenStreetMap, gratuites et sans clé                                                                                                      |
| `SUPPORT_EMAIL`, `SUPPORT_WHATSAPP`    | contacts affichés dans « Aide », « À propos » et les règles. Absents : la rubrique « Nous contacter » est masquée                                                                   |
| `EXPLOITANT_NOM`, `EXPLOITANT_ADRESSE` | qui exploite l'application, affiché dans les conditions d'utilisation et la politique de confidentialité. Absents : la ligne n'apparaît pas. **À remplir avant d'ouvrir au public** |
| `GOOGLE_CLIENT_ID`                     | client Web Google (voir [Connexion Google](#connexion-google)). En mode démo, le bouton Google ouvre un compte fictif                                                               |

**Conditions et confidentialité** : textes dans `apps/mobile/lib/ecrans/regles_textes.dart`. Après un changement qui
touche les droits ou les données, augmenter `versionConditions` (`apps/mobile/lib/api/modeles.dart`) et
`VERSION_CONDITIONS` (`packages/contracts/src/common.ts`) ensemble : l'accord est alors redemandé à chaque compte. Pages
publiques à donner aux magasins d'applications : `/#/confidentialite` et `/#/suppression-compte`.

**Site en ligne (GitHub Pages)** : saisir ces variables dans le dépôt, _Settings > Secrets and variables > Actions >
Variables_, puis relancer le workflow « Site web (GitHub Pages) ».
Avec `API_URL`, la publication vérifie d'abord que le serveur et sa base répondent ; sinon le site en place ne change
pas (voir [deploiement.md](deploiement.md)). Elles sont lisibles par tout visiteur du site : y mettre une clé de
carte limitée à l'adresse du site, jamais une clé secrète (paiement, e-mail, SMS), qui va sur le serveur.

En mode démo, le code e-mail est toujours `123456` ; `admin@gmail.com` demande le mot de passe, comme en vrai.

Sur un téléphone Android branché, `localhost` désigne le téléphone : utiliser l'adresse IP de votre ordinateur sur le
réseau local (`http://192.168.1.20:3000/api/v1`) ; sur l'émulateur Android, `http://10.0.2.2:3000/api/v1`.

## Réglages avancés (valeurs par défaut correctes)

| Clé                             | Service       | Défaut                  | Rôle                                                                         |
| ------------------------------- | ------------- | ----------------------- | ---------------------------------------------------------------------------- |
| `TRUST_PROXY`                   | passerelle    | 1                       | nombre de proxys devant la passerelle (0 en accès direct)                    |
| `LIMITE_AUTH`, `LIMITE_OTP`     | passerelle    | 30, 5                   | appels `/auth/*` par minute et demandes de code par 10 min, par IP           |
| `BCRYPT_COUT`                   | comptes       | 12                      | coût du hachage des mots de passe                                            |
| `PAIEMENTS_URL_PUBLIQUE`        | paiements     | `http://localhost:3005` | adresse par laquelle le simulateur rappelle le service                       |
| `ACHATS_EN_LIGNE_AVANT_ESPECES` | commandes     | 2                       | achats payés en ligne avant chaque paiement en espèces (0 : toujours permis) |
| `PROBLEMES_INTERVALLE_MS`       | livraisons    | 15000                   | fermeture des livraisons sans code (0 désactive)                             |
| `RETARDS_INTERVALLE_MS`         | commandes     | 60000                   | relève des livraisons en retard (0 désactive)                                |
| `RAPPELS_INTERVALLE_MS`         | notifications | 60000                   | relecture des rappels de réservation (0 désactive)                           |

### Grands retards : bon, avertissements et prime

Un nombre entier par clé. Le changement compte au redémarrage du service, sans modifier le code.

| Clé                         | Service    | Défaut | Rôle                                                                                 |
| --------------------------- | ---------- | ------ | ------------------------------------------------------------------------------------ |
| `RETARD_BON_MINUTES`        | commandes  | 30     | minutes de retard qui donnent un bon au client et un avertissement au livreur fautif |
| `RETARD_BON_MONTANT`        | commandes  | 200    | montant du bon en FCFA (0 : pas de bon)                                              |
| `RETARD_BON_VALIDITE_JOURS` | commandes  | 90     | durée de vie du bon                                                                  |
| `PRIME_LIVRAISONS`          | livraisons | 20     | livraisons à l'heure pour une prime (0 : pas de prime)                               |
| `PRIME_MONTANT`             | livraisons | 500    | montant de la prime en FCFA (0 : pas de prime)                                       |
| `AVERTISSEMENT_JOURS`       | livraisons | 30     | durée pendant laquelle un avertissement compte                                       |
| `AVERTISSEMENTS_LIMITE`     | livraisons | 2      | avertissements à partir desquels les courses par jour sont limitées (0 : jamais)     |
| `AVERTI_COURSES_PAR_JOUR`   | livraisons | 3      | courses par jour d'un livreur limité                                                 |
| `AVERTISSEMENTS_SUSPENSION` | livraisons | 3      | avertissements qui suspendent le livreur (0 : jamais)                                |
