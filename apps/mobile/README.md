# Application Flutter « Dschang Saveurs »

Une seule app pour Android, iOS et le web : client, restaurateur, livreur et admin, en français et en anglais.

## Lancer

```bash
flutter pub get
flutter run -d chrome                                             # données simulées (mode démo)
flutter run -d chrome --dart-define=API_URL=http://localhost:3000/api/v1   # passerelle réelle
```

Sans `API_URL`, l'app tourne sur `ApiSimulee` : l'écran de connexion propose un bouton par rôle.

## Mode démo : ce qui est simulé

Sans `API_URL`, tout tourne sur le téléphone (`ApiSimulee`), rien n'est envoyé à un serveur :

- **Connexion** : un bouton par rôle, pas de mot de passe ni de SMS.
- **Restaurants et menus** : données de démo fixes (Dschang).
- **Commande et suivi** : le restaurant simulé fait avancer le statut toutes les quelques secondes.
- **Paiement MTN / Orange Money** : aucun argent débité ; le paiement passe « réussi » au bout de 3 s.
- **Réservation** : confirmée automatiquement au bout de 5 s ; le créneau de 19:00 est toujours complet.
- Les données s'effacent à la fermeture de l'app. Les espaces restaurateur, livreur et admin restent à venir.

L'APK de démo et le build web sont produits par la CI (job « Flutter (APK de démo et build web) », artefacts téléchargeables). L'APK est signé avec la clé de debug : test uniquement.

## Organisation

| Dossier | Contenu |
| --- | --- |
| `lib/api/` | Contrat `ApiDschang` (une méthode par `operationId` de `packages/contracts/openapi/api-v1.yaml`), `ApiHttp` (Dio, Idempotency-Key, SSE avec reconnexion `Last-Event-ID`, renouvellement du jeton sur 401), `ApiSimulee` (démo), erreurs `{code, message}` |
| `lib/etat/` | Riverpod : session, langue, panier, données client |
| `lib/theme/` | `tokens.g.dart` **généré** depuis `design/tokens-charte.json`, `app_theme.dart` |
| `lib/l10n/` | Textes FR (`app_fr.arb`, modèle) et EN (`app_en.arb`) |
| `lib/ecrans/` | Écrans ; `client/` = maquettes 01 à 06 validées |
| `lib/routeur.dart` | go_router, redirection selon le rôle |

## Règles

- **Charte** : ne jamais recopier une valeur. Mettre à jour `design/tokens-charte.json` (export Figma) puis `dart run tool/generer_tokens.dart`. Un test échoue si `tokens.g.dart` n'est pas à jour.
- **Contrat** : un test vérifie que chaque `operationId` a sa méthode dans `ApiDschang` et que les enums suivent le contrat.
- **Montants** : XAF entiers, formatés par `formaterXaf`.
- **Idempotence** : la clé d'une commande vit dans le panier (renouvelée quand le panier change) ; celle d'un paiement est créée une fois par commande ; celle d'une réservation est renouvelée quand un choix change. Un renvoi réutilise toujours la même clé.
- **Erreurs** : jamais le `message` du serveur ; le texte vient du `code` (`messageErreur`).
- **Écrans** : aucun écran avant la validation de sa maquette par MB.

## Vérifier

```bash
flutter analyze
flutter test                         # contrat, API, SSE, panier, navigation, parcours client
flutter test tool/captures_test.dart # captures PNG des écrans dans build/captures/
```
