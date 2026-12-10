# ==============================================================================
# Terraform Providers Configuration
# ==============================================================================
# AWS only. Cloudflare (DNS record, SSL/TLS Flexible, the tunnel) is set up by
# hand in the Cloudflare dashboard, as in lessons cloudflare1-2.
# ==============================================================================

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "devops-bootcamp-final"
      ManagedBy = "Terraform"
    }
  }
}
