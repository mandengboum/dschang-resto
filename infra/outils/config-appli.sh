#!/usr/bin/env bash
# Écrit la configuration publique de l'appli (site et APK) pour --dart-define-from-file.
# Entrée : VARIABLES, les variables GitHub du dépôt en JSON. Seules celles de la liste, et remplies, sont transmises.
# Usage : VARIABLES='{"API_URL":"https://…/api/v1"}' infra/outils/config-appli.sh > config.json
set -euo pipefail

jq -n 'env.VARIABLES | fromjson | with_entries(select(
  (.key | IN("API_URL", "CARTE_TUILES_URL", "SUPPORT_EMAIL", "SUPPORT_WHATSAPP", "EXPLOITANT_NOM", "EXPLOITANT_ADRESSE",
    "GOOGLE_CLIENT_ID",
    "FIREBASE_API_KEY", "FIREBASE_APP_ID", "FIREBASE_SENDER_ID", "FIREBASE_PROJECT_ID", "FIREBASE_VAPID_KEY"))
  and .value != ""))'
