terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.80" }
  }
  # State lives in your group's state bucket. scripts/init.sh fills in the bucket name.
  backend "s3" {
    key          = "refapp.tfstate"
    region       = "ap-south-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Group   = var.group
      Session = "S00"
      Project = "refapp"
    }
  }
}

data "aws_caller_identity" "me" {}
data "aws_availability_zones" "azs" { state = "available" }

locals {
  g       = lower(var.group) # for names that must be lower case
  G       = upper(var.group) # for names people read
  account = data.aws_caller_identity.me.account_id
  az_a    = "${var.region}a"
  az_b    = "${var.region}b"
}
