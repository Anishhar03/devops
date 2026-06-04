#!/usr/bin/env bash
set -euo pipefail

ENGINE_PRIVATE_IP="${1:?Usage: install_inference_worker.sh <engine_private_ip>}"
APP_DIR="${APP_DIR:-/opt/alchemyst}"
WORKER_DIR="${APP_DIR}/workers/inference-worker"
VENV_DIR="${WORKER_DIR}/.venv"

bash "${APP_DIR}/scripts/install_common.sh"
dnf install -y python3 python3-pip python3-devel gcc gcc-c++ make

cd "${WORKER_DIR}"
python3 -m venv "${VENV_DIR}"
"${VENV_DIR}/bin/pip" install --upgrade pip wheel setuptools
"${VENV_DIR}/bin/pip" install -r requirements.txt

mkdir -p "${APP_DIR}/.cache/huggingface"
chown -R ec2-user:ec2-user "${APP_DIR}"

cat >/etc/systemd/system/alchemyst-inference-worker.service <<EOF
[Unit]
Description=Alchemyst Python Inference Worker
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=${WORKER_DIR}
Environment=III_URL=ws://${ENGINE_PRIVATE_IP}:49134
Environment=HF_HOME=${APP_DIR}/.cache/huggingface
Environment=TRANSFORMERS_CACHE=${APP_DIR}/.cache/huggingface
Environment=DEFAULT_MAX_NEW_TOKENS=256
Environment=MAX_NEW_TOKENS_LIMIT=2048
ExecStart=${VENV_DIR}/bin/python inference_worker.py
Restart=always
RestartSec=10
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now alchemyst-inference-worker

echo "inference worker connected to ws://${ENGINE_PRIVATE_IP}:49134"
