#!/bin/bash
set -euxo pipefail

dnf update -y
dnf install -y git curl tar gzip jq

mkdir -p /opt/alchemyst
chown ec2-user:ec2-user /opt/alchemyst
