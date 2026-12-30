#!/usr/bin/env bash
# Connect Terraform to your group's state bucket (created by the lab team as refapp-tfstate-<account id>).
set -euo pipefail
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
echo "Account: $ACCOUNT"
terraform -chdir="$(dirname "$0")/../terraform" init -reconfigure -backend-config="bucket=refapp-tfstate-${ACCOUNT}"
