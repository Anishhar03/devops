#!/usr/bin/env bash
set -euo pipefail

dnf update -y
dnf install -y curl git jq tar gzip

mkdir -p /opt/alchemyst
chown -R ec2-user:ec2-user /opt/alchemyst
