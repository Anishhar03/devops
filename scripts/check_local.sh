#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "Checking sample JSON files..."
python -m json.tool "${ROOT_DIR}/api/sample-request.json" >/dev/null
python -m json.tool "${ROOT_DIR}/api/sample-response.json" >/dev/null

echo "Checking Python syntax..."
python -m py_compile "${ROOT_DIR}/workers/inference-worker/inference_worker.py"

if command -v npm >/dev/null 2>&1 && [ -d "${ROOT_DIR}/workers/caller-worker/node_modules" ]; then
  echo "Checking TypeScript build..."
  npm --prefix "${ROOT_DIR}/workers/caller-worker" run build
else
  echo "Skipping TypeScript build because npm or node_modules is not available."
  echo "Run: cd workers/caller-worker && npm ci && npm run build"
fi

if command -v terraform >/dev/null 2>&1; then
  echo "Checking Terraform formatting..."
  terraform -chdir="${ROOT_DIR}/infra/terraform" fmt -check -recursive

  echo "Checking Terraform validation..."
  terraform -chdir="${ROOT_DIR}/infra/terraform" init -backend=false
  terraform -chdir="${ROOT_DIR}/infra/terraform" validate
else
  echo "Skipping Terraform checks because terraform is not installed."
fi

echo "Local checks completed."

