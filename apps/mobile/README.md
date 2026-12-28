# Application Flutter « Dschang Saveurs »

Une seule app pour Android, iOS et le web : client, restaurateur, livreur et admin, en français et en anglais.

## Lancer

Pas à pas complet (installation, backend, clés, APK) : [README racine](../../README.md).

```bash
flutter pub get
flutter run -d chrome                                             # données simulées (mode démo)
flutter run -d chrome --dart-define=API_URL=http://localhost:3000/api/v1   # passerelle réelle
```

Sans `API_URL`, l'app tourne sur `ApiSimulee` : l'écran de connexion propose un accès rapide par rôle et le code de connexion est rempli tout seul. Aucun texte ne signale que les données sont simulées : ne pas donner cette version à de vrais clients.

## Démo en ligne

À chaque push sur `main`, le workflow `.github/workflows/pages.yml` construit la version web avec les variables du dépôt (voir `docs/configuration.md`) ; sans `API_URL`
(données simulées) et la publie sur https://mandengboum.github.io/dschang-resto/. Il faut avoir choisi une fois
Settings > Pages > Source: GitHub Actions.

Après le build, `tool/versionner_web.dart` donne une version aux fichiers et écrit `publication.json` : le site se recharge seul à l'ouverture
s'il est ancien, et un onglet déjà ouvert propose la mise à jour (script de `web/index.html`).

## Mode démo : ce qui est simulé

Connexion par bouton de rôle, restaurants de démo, commandes du jour chez Mama Ngo (restaurateur), course proposée à Paul (livreur), restaurants et livreurs en attente de validation, comptes et commandes de la plateforme (admin), commande qui avance toute seule, paiement Mobile Money sans débit (réussi au bout de 3 s), réservation confirmée au bout de 5 s. La langue, le panier et l'espace choisi sont gardés sur l'appareil (`shared_preferences`) ; les données de démo repartent de zéro à chaque lancement. L'APK de démo (signé clé de debug, test uniquement) est un artefact du job CI « Flutter (APK de démo et build web) ».

## Carte et localisation

Gratuit et sans clé : GPS de l'appareil (`geolocator`), fond de carte OpenStreetMap (`flutter_map`).

- **Restaurants proches** (`/client/carte`) : carte et liste triée par distance, calculée sur l'appareil. Un restaurant y apparaît quand son propriétaire a placé son repère dans « Mon restaurant ».
- **Adresse de livraison** : repère facultatif, placé à la main ou avec « Ma position ».
- **Suivi** : le livreur partage sa position pendant la course (au plus un envoi toutes les 10 s, app ouverte seulement) ; le client la relit toutes les 10 s.
- **Code de remise** : le client lit dans le suivi le code à 4 chiffres que le livreur saisit pour confirmer la livraison.
- La ligne pointillée est à vol d'oiseau : aucun service d'itinéraire n'est utilisé.

Les tuiles de `tile.openstreetmap.org` sont offertes sans garantie de service, et l'accès peut être retiré à une app commerciale ([règles](https://operations.osmfoundation.org/policies/tiles/)). Garder la mention « © OpenStreetMap », ne pas précharger de zones. Pour changer de fournisseur : `--dart-define=CARTE_TUILES_URL=https://.../{z}/{x}/{y}.png` (adapter alors la mention de crédit).

Sur le web, le navigateur ne donne la position qu'en HTTPS ou sur `localhost`.

## Écrans de bienvenue

`lib/ecrans/bienvenue.dart` : quatre écrans illustrés à la première ouverture, avant la connexion (« Suivant », « Passer »). Ils ne reviennent plus une fois passés (préférence `bienvenue_vue`) et ne s'affichent pas à partir de 900 px de large. Pour les revoir : effacer les données de l'app ou du site. Les dessins sont dans `design/bienvenue/*.svg`, exportés à 1080 px de large, fond transparent, dans `assets/bienvenue/*.webp`.

## Aide et À propos

`lib/ecrans/aide.dart`, ouverts depuis le profil de chaque espace et depuis la connexion. La rubrique « Nous contacter » apparaît quand `SUPPORT_EMAIL` ou `SUPPORT_WHATSAPP` (numéro international) est fourni au build. La version affichée (`versionApp`) suit `pubspec.yaml`, un test le vérifie.

## Organisation

| Dossier | Contenu |
| --- | --- |
| `lib/api/` | Contrat `ApiDschang` (une méthode par `operationId` de `packages/contracts/openapi/api-v1.yaml`), `ApiHttp` (Dio, Idempotency-Key, SSE avec reconnexion `Last-Event-ID`, renouvellement du jeton sur 401), `ApiSimulee` (démo), erreurs `{code, message}` |
| `lib/etat/` | Riverpod : session, langue, panier, données client ; `preferences.dart` (langue, panier et rôle de démo gardés sur l'appareil), `fichiers.dart` (rapport PDF enregistré puis partagé) |
| `lib/theme/` | `tokens.g.dart` **généré** depuis `design/tokens-charte.json`, `app_theme.dart` |
| `lib/l10n/` | Textes FR (`app_fr.arb`, modèle) et EN (`app_en.arb`) |
| `lib/ecrans/` | Écrans ; `client/` = maquettes 01 à 06 validées ; `restaurateur/` (10 à 14), `livreur/` (20 à 23), `admin/` (30 à 34) et `pro/` (coquilles et composants communs) = maquettes v0.3, conçues le 19/12 sans validation préalable à la demande de MB |
| `lib/routeur.dart` | go_router, redirection selon le rôle |

## Règles

- **Charte** : ne jamais recopier une valeur. Mettre à jour `design/tokens-charte.json` (export Figma) puis `dart run tool/generer_tokens.dart`. Un test échoue si `tokens.g.dart` n'est pas à jour.
- **Contrat** : un test vérifie que chaque `operationId` a sa méthode dans `ApiDschang` et que les enums suivent le contrat.
- **Montants** : XAF entiers, formatés par `formaterXaf`.
- **Idempotence** : le panier est séparé par restaurant et chaque part devient une commande avec sa propre clé (renouvelée quand cette part change ou quand la commande est refusée) ; celle d'un paiement est créée une fois par commande ; celle d'une réservation est renouvelée quand un choix change. Un renvoi réutilise toujours la même clé.
- **Erreurs** : jamais le `message` du serveur ; le texte vient du `code` (`messageErreur`).
- **Écrans** : chaque écran suit une maquette du dossier projet `maquettes/` (client v0.2 validée ; restaurateur, livreur et admin v0.3 à relire sur les captures).

## Site web : chargement et mouvement

- **Ouverture** : `web/index.html` affiche tout de suite le logo et cinq losanges ndop, puis s'efface à la première image de l'app. Il prévient si la connexion est lente et propose « Réessayer » si `flutter_bootstrap.js` n'arrive pas. Garder le même dessin que `lib/ecrans/chargement.dart`.
- **`--wasm`** : version plus légère à télécharger ; les navigateurs qui ne la lisent pas reçoivent la version JavaScript.
- **Attente** : pas de rond qui tourne pour une page ou une liste, mais un squelette (`lib/ui/squelettes.dart`) aux dimensions du contenu. Le petit rond reste réservé aux boutons.
- **Mouvement** : durées et effets communs dans `lib/ui/mouvement.dart`. Toute animation passe par `duree()` ou `sansMouvement()`, pour respecter le réglage « moins d'animations » de la personne.
- **Grand écran** (900 px et plus) : `estLarge()` choisit la mise en page ; `ContenuCentre` limite la largeur des formulaires et des listes.

## Vérifier

```bash
flutter analyze
flutter test                         # contrat, API, SSE, panier, navigation, parcours client et pros
flutter test tool/captures_test.dart # captures PNG des écrans dans build/captures/
```

## Rapports PDF

Le rapport des ventes (restaurateur) et le rapport global (admin) sont enregistrés sur l'appareil puis proposés au partage :
Android dans `Android/data/<appli>/files` (visible dans l'app Fichiers), iOS dans Documents (app Fichiers), web dans le dossier Téléchargements.
Le bouton « Partager » de la barre de confirmation ouvre la feuille de partage du système (WhatsApp, Drive, e-mail).
