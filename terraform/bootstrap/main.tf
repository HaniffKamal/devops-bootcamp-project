# Bootstrap: creates the S3 bucket that stores the main Terraform state.
# Run ONCE with local state (this folder's state stays on your laptop, gitignored).
terraform {
  required_version = ">= 1.15"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.72"
    }
  }
}

variable "nama" {
  description = "Your name, used in globally-unique resource names"
  type        = string
  default     = "haniffkamal"
}

variable "force_destroy" {
  description = "Set true only at teardown so the versioned bucket can be deleted"
  type        = bool
  default     = false
}

provider "aws" {
  region = "ap-southeast-1"

  default_tags {
    tags = {
      Project   = "devops-bootcamp-final"
      Owner     = var.nama
      ManagedBy = "terraform"
    }
  }
}

resource "aws_s3_bucket" "tfstate" {
  bucket        = "devops-bootcamp-terraform-${var.nama}"
  force_destroy = var.force_destroy

  tags = {
    Name = "devops-bootcamp-terraform-${var.nama}"
  }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket                  = aws_s3_bucket.tfstate.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "state_bucket" {
  value = aws_s3_bucket.tfstate.bucket
}
