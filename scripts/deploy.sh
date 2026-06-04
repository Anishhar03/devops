#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="${TF_DIR:-${ROOT_DIR}/infra/terraform}"
SSH_USER="${SSH_USER:-ec2-user}"
KEY_PATH="${KEY_PATH:-${1:-}}"

if [ -z "${KEY_PATH}" ]; then
  echo "Usage: KEY_PATH=~/.ssh/id_rsa ./scripts/deploy.sh" >&2
  echo "   or: ./scripts/deploy.sh ~/.ssh/id_rsa" >&2
  exit 1
fi

GATEWAY_PUBLIC_IP="$(terraform -chdir="${TF_DIR}" output -raw gateway_public_ip)"
ENGINE_PRIVATE_IP="$(terraform -chdir="${TF_DIR}" output -raw engine_private_ip)"
CALLER_PRIVATE_IP="$(terraform -chdir="${TF_DIR}" output -raw caller_private_ip)"
INFERENCE_PRIVATE_IP="$(terraform -chdir="${TF_DIR}" output -raw inference_private_ip)"

ARCHIVE="$(mktemp -t alchemyst-solution.XXXXXX.tar.gz)"
trap 'rm -f "${ARCHIVE}"' EXIT

tar \
  --exclude='.terraform' \
  --exclude='terraform.tfstate*' \
  --exclude='node_modules' \
  --exclude='.venv' \
  --exclude='__pycache__' \
  -C "${ROOT_DIR}" \
  -czf "${ARCHIVE}" .

SSH_BASE=(ssh -i "${KEY_PATH}" -o StrictHostKeyChecking=accept-new)
SCP_BASE=(scp -i "${KEY_PATH}" -o StrictHostKeyChecking=accept-new)

copy_direct() {
  local host="$1"
  "${SCP_BASE[@]}" "${ARCHIVE}" "${SSH_USER}@${host}:/tmp/alchemyst-solution.tar.gz"
  "${SSH_BASE[@]}" "${SSH_USER}@${host}" \
    "sudo mkdir -p /opt/alchemyst && sudo tar -xzf /tmp/alchemyst-solution.tar.gz -C /opt/alchemyst && sudo chown -R ${SSH_USER}:${SSH_USER} /opt/alchemyst"
}

copy_private() {
  local host="$1"
  "${SCP_BASE[@]}" -o ProxyJump="${SSH_USER}@${GATEWAY_PUBLIC_IP}" "${ARCHIVE}" "${SSH_USER}@${host}:/tmp/alchemyst-solution.tar.gz"
  "${SSH_BASE[@]}" -J "${SSH_USER}@${GATEWAY_PUBLIC_IP}" "${SSH_USER}@${host}" \
    "sudo mkdir -p /opt/alchemyst && sudo tar -xzf /tmp/alchemyst-solution.tar.gz -C /opt/alchemyst && sudo chown -R ${SSH_USER}:${SSH_USER} /opt/alchemyst"
}

run_private() {
  local host="$1"
  shift
  "${SSH_BASE[@]}" -J "${SSH_USER}@${GATEWAY_PUBLIC_IP}" "${SSH_USER}@${host}" "$@"
}

run_gateway() {
  "${SSH_BASE[@]}" "${SSH_USER}@${GATEWAY_PUBLIC_IP}" "$@"
}

echo "Copying solution bundle..."
copy_direct "${GATEWAY_PUBLIC_IP}"
copy_private "${ENGINE_PRIVATE_IP}"
copy_private "${CALLER_PRIVATE_IP}"
copy_private "${INFERENCE_PRIVATE_IP}"

echo "Installing iii engine..."
run_private "${ENGINE_PRIVATE_IP}" "sudo bash /opt/alchemyst/scripts/install_engine.sh ${ENGINE_PRIVATE_IP}"

echo "Installing inference worker..."
run_private "${INFERENCE_PRIVATE_IP}" "sudo bash /opt/alchemyst/scripts/install_inference_worker.sh ${ENGINE_PRIVATE_IP}"

echo "Installing caller worker..."
run_private "${CALLER_PRIVATE_IP}" "sudo bash /opt/alchemyst/scripts/install_caller_worker.sh ${ENGINE_PRIVATE_IP}"

echo "Refreshing gateway proxy..."
run_gateway "sudo bash /opt/alchemyst/scripts/install_gateway.sh ${ENGINE_PRIVATE_IP}"

echo "Deployment complete."
terraform -chdir="${TF_DIR}" output api_url
