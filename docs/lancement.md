# Lancer la version web et l'app mobile

Le site et l'app mobile sont **la même application Flutter** (`apps/mobile`). Elle a deux modes :

- **Démo** (par défaut) : données fictives, aucun serveur. Le code de connexion est toujours **`123456`**.
- **Réel** : l'app parle au serveur dont on donne l'adresse avec `API_URL`.

| Je veux…                               | Aller à                                                    |
| -------------------------------------- | ---------------------------------------------------------- |
| voir le site tout de suite             | [1.1](#11-la-démo-en-ligne-rien-à-installer)               |
| lancer le site sur mon PC              | [1.2](#12-sur-votre-pc-mode-démo)                          |
| installer l'app sur un téléphone       | [2.1](#21-android--installer-lapk-de-démo-rien-à-compiler) |
| tester avec le vrai serveur sur mon PC | [3](#3-avec-le-vrai-serveur-sur-votre-pc)                  |
| envoyer de vrais e-mails, encaisser    | [4](#4-activer-les-vrais-e-mails-google-et-mobile-money)   |
| ouvrir la plateforme au public         | [5](#5-mettre-en-ligne)                                    |

## 1. La version web

### 1.1 La démo en ligne (rien à installer)

1. Ouvrir <https://mandengboum.github.io/dschang-resto/> sur un PC ou un téléphone.
2. Choisir un rôle (Client, Restaurateur, Livreur, Administrateur), ou entrer un e-mail puis le code `123456`.

Elle est republiée à chaque fusion sur `main` qui modifie `apps/mobile`. Si l'ancienne version s'affiche encore,
recharger avec Ctrl + F5.

### 1.2 Sur votre PC (mode démo)

Installer [Git](https://git-scm.com/), [Flutter](https://docs.flutter.dev/get-started/install) (3.50 stable) et Google
Chrome, puis ouvrir un terminal :

```bash
git clone https://github.com/mandengboum/dschang-resto.git
cd dschang-resto/apps/mobile
flutter pub get
flutter run -d chrome
```

Chrome s'ouvre avec l'app (le premier lancement est plus long). Dans le terminal, `r` recharge l'app et `q` l'arrête.
Si `flutter` est introuvable ou si Chrome n'apparaît pas, lancer `flutter doctor` et suivre ses indications.

## 2. L'app mobile

### 2.1 Android : installer l'APK de démo (rien à compiler)

1. Se connecter à GitHub, puis ouvrir la [liste des exécutions CI de `main`](https://github.com/mandengboum/dschang-resto/actions/workflows/ci.yml?query=branch%3Amain).
2. Ouvrir la plus récente avec une coche verte et descendre jusqu'à **Artifacts**.
3. Télécharger **`dschang-saveurs-demo-apk`** et décompresser le `.zip` : il contient `app-release.apk`.
4. Envoyer ce fichier sur le téléphone (câble USB, Drive, WhatsApp) et l'ouvrir.
5. Accepter « Autoriser l'installation depuis cette source », puis **Installer**.

Si Android signale un conflit avec une version déjà installée, désinstaller l'ancienne d'abord : chaque machine signe
l'APK avec sa propre clé de test.

### 2.2 Android : depuis le code, sur un émulateur

1. Installer [Android Studio](https://developer.android.com/studio), puis accepter les licences :
   `flutter doctor --android-licenses`.
2. Dans Android Studio : **More Actions > Virtual Device Manager**, créer un téléphone et le démarrer (▶).
3. Dans `apps/mobile` :

```bash
flutter devices              # donne l'identifiant, par exemple emulator-5554
flutter run -d emulator-5554
```

### 2.3 Android : depuis le code, sur votre téléphone

Android Studio doit être installé sur le PC, comme en 2.2.

1. Sur le téléphone : **Paramètres > À propos du téléphone**, toucher 7 fois **Numéro de build**.
2. Dans **Options pour les développeurs**, activer **Débogage USB**.
3. Brancher le téléphone au PC et accepter la demande « Autoriser le débogage USB ».
4. Lancer `flutter devices`, puis `flutter run -d <identifiant>`.

Pour fabriquer un APK à partager : `flutter build apk --release`. Le fichier est
`apps/mobile/build/app/outputs/flutter-apk/app-release.apk`.

### 2.4 iPhone

**Sans Mac**, ouvrir la démo web (1.1) dans Safari, puis **Partager > Sur l'écran d'accueil**. Apple ne permet pas
d'installer un fichier comme l'APK.

**Avec un Mac**, installer Xcode et Flutter, puis, dans `apps/mobile` :

```bash
flutter pub get
open -a Simulator
flutter run                  # choisir le simulateur
```

Pour un vrai iPhone (iOS 15 ou plus) : ouvrir `ios/Runner.xcworkspace` dans Xcode, choisir votre compte Apple dans
**Runner > Signing & Capabilities > Team**, activer le **Mode développeur** sur l'iPhone, puis `flutter run`. Avec un
compte Apple gratuit, l'app cesse de s'ouvrir au bout de 7 jours et doit être réinstallée. L'app iOS n'est pas
construite par la CI : prévoir un premier essai sur Mac avant de la promettre à des utilisateurs.

## 3. Avec le vrai serveur sur votre PC

Installer en plus [Node.js 22](https://nodejs.org/) et [Docker Desktop](https://www.docker.com/products/docker-desktop/),
puis démarrer Docker Desktop. À la racine du dépôt :

```bash
corepack enable
pnpm install
pnpm env:preparer            # crée .env et affiche une fois le mot de passe de l'administrateur
pnpm infra:up                # lance toute la plateforme (quelques minutes la première fois)
curl http://localhost:3000/health
```

Quand la dernière commande répond `"status":"ok"`, lancer l'app dans un autre terminal, depuis `apps/mobile` :

| Où                          | Commande                                                                                   |
| --------------------------- | ------------------------------------------------------------------------------------------ |
| Chrome                      | `flutter run -d chrome --web-port=8080 --dart-define=API_URL=http://localhost:3000/api/v1` |
| Émulateur Android           | `flutter run --dart-define=API_URL=http://10.0.2.2:3000/api/v1`                            |
| Téléphone sur le même Wi-Fi | `flutter run --dart-define=API_URL=http://<IP-du-PC>:3000/api/v1`                          |

Ici, `123456` ne marche plus : le vrai code s'affiche dans `pnpm infra:logs` (ligne `E-mail`) tant que l'envoi
d'e-mails n'est pas configuré. L'administrateur se connecte par mot de passe, gardé dans `.env`
(`ADMIN_MOT_DE_PASSE`). Pour tout arrêter : `pnpm infra:down`.

## 4. Activer les vrais e-mails, Google et Mobile Money

Remplir les clés dans `.env`, puis relancer `pnpm infra:up`. Ne jamais envoyer `.env` sur GitHub. Le détail pour
obtenir chaque clé est dans [configuration.md](configuration.md).

| Service      | Ce qu'il faut                                                                | Clés à remplir                                                                                                                              |
| ------------ | ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| E-mails      | un compte Brevo (ou Resend, ou Gmail pour des essais en local)               | `EMAIL_FOURNISSEUR=brevo`, `BREVO_CLE_API`, `EMAIL_EXPEDITEUR`                                                                              |
| Google       | un projet Google Cloud et un « ID client OAuth » de type Application Web     | `GOOGLE_CLIENT_IDS` dans `.env`, et `--dart-define=GOOGLE_CLIENT_ID=…` au lancement de l'app                                                |
| Mobile Money | un compte marchand CamPay ; en réel, une entreprise immatriculée (RCCM, NIU) | `PAIEMENTS_FOURNISSEUR=campay`, `CAMPAY_UTILISATEUR`, `CAMPAY_MOT_DE_PASSE`, `CAMPAY_CLE_WEBHOOK`, puis `CAMPAY_URL=https://www.campay.net` |

- **Google** : autoriser les origines `http://localhost:8080` et `https://mandengboum.github.io`. Pour Android,
  ajouter aussi un identifiant de type Android (paquet `cm.dschangsaveurs.dschang_saveurs` et empreinte SHA-1).
- **Mobile Money** : commencer par `https://demo.campay.net` (25 FCFA maximum), qui ne demande pas d'entreprise.

## 5. Mettre en ligne

La démo web est déjà publique. Pour une plateforme réelle, dans cet ordre :

1. **Le serveur** : créer un compte MongoDB Atlas (base de données) et un compte Render, puis suivre
   [deploiement.md](deploiement.md). Vérifier que `https://<votre-service>.onrender.com/health` répond.
2. **Les comptes de démo** : dans `render.yaml`, passer `SEED_DEMO` à `'false'` **avant le premier déploiement**.
   Sinon le serveur crée un administrateur de démo dont le mot de passe est public dans ce dépôt.
3. **Les clés** : saisir celles de la partie 4 dans Render, _Environment_. Les réglages qui ont déjà une `value` dans
   `render.yaml` (`EMAIL_FOURNISSEUR`, `PAIEMENTS_FOURNISSEUR`, `CAMPAY_URL`, `ADMIN_EMAIL`) se changent dans ce
   fichier. Pour les e-mails, prendre **Brevo ou Resend** : l'offre gratuite de Render
   [bloque l'envoi SMTP](https://render.com/changelog/free-web-services-will-no-longer-allow-outbound-traffic-to-smtp-ports),
   donc Gmail n'y marche pas.
4. **Le site** : dans `.github/workflows/pages.yml`, compléter la commande de construction, puis fusionner sur `main` :

   ```bash
   flutter build web --release --base-href /dschang-resto/ \
     --dart-define=API_URL=https://<votre-service>.onrender.com/api/v1 \
     --dart-define=GOOGLE_CLIENT_ID=<client Web>
   ```

   Le site en ligne n'est alors plus une démo. Pour un autre nom de domaine, l'ajouter à `CORS_ORIGINES` et aux
   origines Google.

5. **L'app Android** : construire avec les mêmes `--dart-define` (`flutter build apk --release …`) et partager l'APK.
   Pour le Play Store, il faut un compte Google Play Console (payant), une vraie clé de signature (l'app est encore
   signée avec une clé de test) et un fichier `flutter build appbundle --release …`.
6. **L'app iPhone** : il faut un Mac et l'adhésion annuelle payante à l'Apple Developer Program, pour TestFlight puis
   l'App Store.

L'offre gratuite de Render s'endort après 15 minutes sans visite et met environ une minute à se réveiller. Elle
convient à une démonstration ; prévoir une offre payante avant d'accueillir de vrais clients.
