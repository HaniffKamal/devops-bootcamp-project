terraform {
  required_version = ">= 1.15"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.72"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Remote state in the bucket created by terraform/bootstrap.
  # use_lockfile = native S3 state locking (no DynamoDB table needed).
  backend "s3" {
    bucket       = "devops-bootcamp-terraform-haniffkamal"
    key          = "final-project/terraform.tfstate"
    region       = "ap-southeast-1"
    use_lockfile = true
    encrypt      = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "devops-bootcamp-final"
      Owner     = var.nama
      ManagedBy = "terraform"
    }
  }
}

# Reads CLOUDFLARE_API_TOKEN from the environment — never put the token in code.
provider "cloudflare" {}

data "aws_caller_identity" "current" {}
