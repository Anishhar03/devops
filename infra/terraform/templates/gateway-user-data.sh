#!/bin/bash
set -euxo pipefail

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

cat >/etc/nginx/conf.d/alchemyst-api.conf <<'EOF'
server {
    listen 80 default_server;
    server_name _;

    location = /health {
        default_type application/json;
        return 200 '{"status":"bootstrapped","service":"api-gateway"}';
    }
}
EOF

rm -f /etc/nginx/conf.d/default.conf
systemctl enable --now nginx
systemctl restart nginx
