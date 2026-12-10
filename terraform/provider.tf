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
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.4"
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
