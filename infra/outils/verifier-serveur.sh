#!/usr/bin/env bash
# Vérifie qu'un serveur en ligne peut remplacer la démo : il répond, lit sa base, et accepte les appels du site.
# Usage : infra/outils/verifier-serveur.sh https://<serveur>/api/v1 [origine du site]
# Utilisé par .github/workflows/pages.yml : en cas d'échec, rien n'est publié et le site en place reste en ligne.
set -uo pipefail
api="${1:-}"
origine="${2:-https://mandengboum.github.io}"
essais="${ESSAIS:-6}"

echec() {
  echo "::error title=Serveur pas prêt::$1 Le site déjà en ligne n'est pas modifié."
  exit 1
}

[[ "$api" =~ ^(https://[^/]+|http://localhost(:[0-9]+)?)/api/v1$ ]] ||
  echec "API_URL doit avoir la forme https://<serveur>/api/v1, sans / à la fin."

entetes="$(mktemp)"
trap 'rm -f "$entetes"' EXIT
for ((i = 1; i <= essais; i++)); do
  sante="$(curl -s -o /dev/null -m 20 -w '%{http_code}' "${api%/api/v1}/health")"
  # Cette liste est lue dans MongoDB : un 200 prouve que la base répond.
  liste="$(curl -s -o /dev/null -D "$entetes" -m 20 -w '%{http_code}' -H "Origin: $origine" "$api/restaurants")"
  echo "Essai $i/$essais : /health $sante, /restaurants $liste"
  if [[ "$sante" == 200 && "$liste" == 200 ]]; then
    grep -qiE "^access-control-allow-origin: *(\*|$origine)[[:space:]]*$" "$entetes" ||
      echec "Le serveur refuse les appels de $origine : ajouter cette adresse à CORS_ORIGINES."
    echo "Le serveur est prêt."
    exit 0
  fi
  ((i < essais)) && sleep "${PAUSE:-10}"
done
echec "Le serveur ou sa base ne répond pas (/health $sante, /restaurants $liste)."
