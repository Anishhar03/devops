#!/usr/bin/env bash
set -euo pipefail

ENGINE_BIND_IP="${1:-0.0.0.0}"
APP_DIR="${APP_DIR:-/opt/alchemyst}"

bash "${APP_DIR}/scripts/install_common.sh"

if ! command -v iii >/dev/null 2>&1; then
  curl -fsSL https://install.iii.dev/iii/main/install.sh | sh
  if [ -x "${HOME}/.iii/bin/iii" ]; then
    install -m 0755 "${HOME}/.iii/bin/iii" /usr/local/bin/iii
  elif [ -x "/root/.iii/bin/iii" ]; then
    install -m 0755 "/root/.iii/bin/iii" /usr/local/bin/iii
  elif [ -x "/home/ec2-user/.iii/bin/iii" ]; then
    install -m 0755 "/home/ec2-user/.iii/bin/iii" /usr/local/bin/iii
  elif [ -x "${HOME}/.local/bin/iii" ]; then
    install -m 0755 "${HOME}/.local/bin/iii" /usr/local/bin/iii
  elif [ -x "/root/.local/bin/iii" ]; then
    install -m 0755 "/root/.local/bin/iii" /usr/local/bin/iii
  elif [ -x "/home/ec2-user/.local/bin/iii" ]; then
    install -m 0755 "/home/ec2-user/.local/bin/iii" /usr/local/bin/iii
  fi
fi

if ! command -v iii >/dev/null 2>&1; then
  echo "iii binary was not found after installation" >&2
  exit 1
fi

mkdir -p "${APP_DIR}/data"
chown -R ec2-user:ec2-user "${APP_DIR}"

cat >/etc/systemd/system/alchemyst-iii-engine.service <<EOF
[Unit]
Description=Alchemyst iii Engine
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=${APP_DIR}
Environment=III_PORT=49134
Environment=RUST_LOG=info
ExecStart=/usr/local/bin/iii --config ${APP_DIR}/config.yaml
Restart=always
RestartSec=5
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now alchemyst-iii-engine

echo "iii engine requested on ws://${ENGINE_BIND_IP}:49134 and http://${ENGINE_BIND_IP}:3111"
