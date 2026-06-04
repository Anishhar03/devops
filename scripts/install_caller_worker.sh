#!/usr/bin/env bash
set -euo pipefail

ENGINE_PRIVATE_IP="${1:?Usage: install_caller_worker.sh <engine_private_ip>}"
APP_DIR="${APP_DIR:-/opt/alchemyst}"
WORKER_DIR="${APP_DIR}/workers/caller-worker"

bash "${APP_DIR}/scripts/install_common.sh"
dnf install -y nodejs npm

cd "${WORKER_DIR}"
npm ci

cat >/etc/systemd/system/alchemyst-caller-worker.service <<EOF
[Unit]
Description=Alchemyst TypeScript Caller Worker
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=${WORKER_DIR}
Environment=III_URL=ws://${ENGINE_PRIVATE_IP}:49134
ExecStart=/usr/bin/npm run start
Restart=always
RestartSec=5
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now alchemyst-caller-worker

echo "caller worker connected to ws://${ENGINE_PRIVATE_IP}:49134"
