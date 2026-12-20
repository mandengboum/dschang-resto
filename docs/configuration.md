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

| Groupe                        | Sans clé (mode simulé)                | Avec les clés                        | Qui fournit la clé        |
| ----------------------------- | ------------------------------------- | ------------------------------------ | ------------------------- |
| Jetons, HMAC, codes de remise | générés par `pnpm env:preparer`       | —                                    | automatique               |
| Paiement Mobile Money         | simulateur : réussi au bout de 5 s    | CamPay ou Notch Pay (test ou réel)   | compte marchand           |
| SMS des codes de connexion    | code écrit dans `docker compose logs` | Twilio                               | compte Twilio             |
| Notifications push (serveur)  | push écrits dans le journal           | Firebase Cloud Messaging             | projet Firebase (gratuit) |
| Notifications push (app)      | aucune demande d'autorisation         | `--dart-define=FIREBASE_*` au build  | même projet Firebase      |
| Compte administrateur         | compte de démo `admin.demo@…` si démo | `ADMIN_EMAIL` + `ADMIN_MOT_DE_PASSE` | vous                      |

`pnpm env:preparer` ne remplace jamais une valeur déjà saisie. Relancez-le après une mise à jour du dépôt : il ajoute
les nouvelles clés de `.env.example` à votre `.env`.

## Infrastructure locale

| Clé                                                             | Rôle                                                                     |
| --------------------------------------------------------------- | ------------------------------------------------------------------------ |
| `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`             | identifiants du PostgreSQL de Docker (une base par service est créée)    |
| `POSTGRES_PORT`, `REDIS_PORT`, `NATS_PORT`, `NATS_MONITOR_PORT` | ports publiés sur votre machine                                          |
| `GATEWAY_PORT` … `AVIS_RAPPORTS_PORT`                           | ports publiés de la passerelle (3000) et de chaque service (3001-3008)   |
| `SEED_DEMO`                                                     | `true` : 5 restaurants et 3 comptes de démo. `false` sur un vrai serveur |

Changez un port s'il est déjà pris sur votre machine (par exemple un PostgreSQL déjà installé : `POSTGRES_PORT=5433`).

## Passerelle

| Clé             | Rôle                                                                                                                                                                                               |
| --------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `CORS_ORIGINES` | origines autorisées à appeler l'API depuis un navigateur (app Flutter web), séparées par des virgules. Vide : toutes. En production, mettre l'adresse du site, ex. `https://mandengboum.github.io` |

## Comptes : jetons et administrateur

| Clé                                              | Rôle                                                                                                                               | Valeur                           |
| ------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------- | -------------------------------- |
| `JWT_CLE_PRIVEE`, `JWT_CLE_PUBLIQUE`             | paire Ed25519 : Comptes signe les jetons, la passerelle les vérifie                                                                | générées par `pnpm env:preparer` |
| `CODES_SMS_SECRET`                               | secret du HMAC des codes SMS (seul le HMAC est stocké)                                                                             | généré                           |
| `ADMIN_EMAIL`, `ADMIN_MOT_DE_PASSE`, `ADMIN_NOM` | compte administrateur créé au démarrage de Comptes, ou rôle admin ajouté si l'e-mail existe. Mot de passe de 12 caractères minimum | à choisir                        |

Aucune route publique ne donne le rôle admin : c'est le seul moyen de créer un administrateur.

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

## App Flutter : réel ou démo

| Variable (`--dart-define`) | Rôle                                                                                                                |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `API_URL`                  | adresse de la passerelle, ex. `http://localhost:3000/api/v1`. Absente : mode démo (données simulées, aucun serveur) |

Sur un téléphone Android branché, `localhost` désigne le téléphone : utiliser l'adresse IP de votre ordinateur sur le
réseau local (`http://192.168.1.20:3000/api/v1`) ; sur l'émulateur Android, `http://10.0.2.2:3000/api/v1`.

## Réglages avancés (valeurs par défaut correctes)

| Clé                         | Service       | Défaut                  | Rôle                                                               |
| --------------------------- | ------------- | ----------------------- | ------------------------------------------------------------------ |
| `TRUST_PROXY`               | passerelle    | 1                       | nombre de proxys devant la passerelle (0 en accès direct)          |
| `LIMITE_AUTH`, `LIMITE_OTP` | passerelle    | 30, 5                   | appels `/auth/*` par minute et demandes de code par 10 min, par IP |
| `BCRYPT_COUT`               | comptes       | 12                      | coût du hachage des mots de passe                                  |
| `PAIEMENTS_URL_PUBLIQUE`    | paiements     | `http://localhost:3005` | adresse par laquelle le simulateur rappelle le service             |
| `RAPPELS_INTERVALLE_MS`     | notifications | 60000                   | relecture des rappels de réservation (0 désactive)                 |
