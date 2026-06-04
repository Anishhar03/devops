#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="${TF_DIR:-${ROOT_DIR}/infra/terraform}"
API_URL="${API_URL:-$(terraform -chdir="${TF_DIR}" output -raw api_url)}"

echo "Calling ${API_URL}"
curl -sS -X POST "${API_URL}" \
  -H 'Content-Type: application/json' \
  -d @"${ROOT_DIR}/api/sample-request.json" | jq .
