#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="${TF_DIR:-${ROOT_DIR}/infra/terraform}"
SSH_USER="${SSH_USER:-ec2-user}"
KEY_PATH="${KEY_PATH:-${1:-}}"

if [ -z "${KEY_PATH}" ]; then
  echo "Usage: ./scripts/logs.sh ~/.ssh/id_rsa" >&2
  exit 1
fi

GATEWAY_PUBLIC_IP="$(terraform -chdir="${TF_DIR}" output -raw gateway_public_ip)"
ENGINE_PRIVATE_IP="$(terraform -chdir="${TF_DIR}" output -raw engine_private_ip)"
CALLER_PRIVATE_IP="$(terraform -chdir="${TF_DIR}" output -raw caller_private_ip)"
INFERENCE_PRIVATE_IP="$(terraform -chdir="${TF_DIR}" output -raw inference_private_ip)"

SSH_BASE=(ssh -i "${KEY_PATH}" -o StrictHostKeyChecking=accept-new)

echo "=== gateway nginx ==="
"${SSH_BASE[@]}" "${SSH_USER}@${GATEWAY_PUBLIC_IP}" "sudo systemctl --no-pager --full status nginx || true"

echo "=== iii engine ==="
"${SSH_BASE[@]}" -J "${SSH_USER}@${GATEWAY_PUBLIC_IP}" "${SSH_USER}@${ENGINE_PRIVATE_IP}" \
  "sudo journalctl -u alchemyst-iii-engine -n 120 --no-pager"

echo "=== caller worker ==="
"${SSH_BASE[@]}" -J "${SSH_USER}@${GATEWAY_PUBLIC_IP}" "${SSH_USER}@${CALLER_PRIVATE_IP}" \
  "sudo journalctl -u alchemyst-caller-worker -n 120 --no-pager"

echo "=== inference worker ==="
"${SSH_BASE[@]}" -J "${SSH_USER}@${GATEWAY_PUBLIC_IP}" "${SSH_USER}@${INFERENCE_PRIVATE_IP}" \
  "sudo journalctl -u alchemyst-inference-worker -n 120 --no-pager"
