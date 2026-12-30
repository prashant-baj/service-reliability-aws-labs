# Connect Terraform to your group's state bucket (created by the lab team as refapp-tfstate-<account id>).
$ErrorActionPreference = "Stop"
$account = aws sts get-caller-identity --query Account --output text
Write-Host "Account: $account"
terraform -chdir="$PSScriptRoot\..\terraform" init -reconfigure "-backend-config=bucket=refapp-tfstate-$account"
