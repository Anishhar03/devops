#!/usr/bin/env bash
set -euo pipefail

ENGINE_PRIVATE_IP="${1:?Usage: install_gateway.sh <engine_private_ip>}"

dnf update -y
dnf install -y nginx iptables-services

cat >/etc/sysctl.d/99-alchemyst-nat.conf <<'EOF'
net.ipv4.ip_forward = 1
EOF
sysctl --system

iptables -t nat -C POSTROUTING -o eth0 -j MASQUERADE || \
  iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
service iptables save || iptables-save >/etc/sysconfig/iptables
systemctl enable --now iptables

cat >/etc/nginx/conf.d/alchemyst-api.conf <<EOF
server {
    listen 80 default_server;
    server_name _;

    access_log /var/log/nginx/alchemyst-api.access.log;
    error_log  /var/log/nginx/alchemyst-api.error.log warn;

    location = /health {
        default_type application/json;
        return 200 '{"status":"ok","service":"api-gateway"}';
    }

    location = /v1/chat/completions {
        proxy_pass http://${ENGINE_PRIVATE_IP}:3111/v1/chat/completions;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_connect_timeout 30s;
        proxy_send_timeout 900s;
        proxy_read_timeout 900s;
    }
}
EOF

rm -f /etc/nginx/conf.d/default.conf
systemctl enable --now nginx
systemctl restart nginx

echo "gateway proxying /v1/chat/completions to ${ENGINE_PRIVATE_IP}:3111"
