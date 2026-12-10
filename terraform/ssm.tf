# ==============================================================================
# Ansible transfer bucket (SSM connection)
# ==============================================================================
# Private bucket the amazon.aws.aws_ssm connection plugin uses to move files
# between the controller and the targets (Ansible over SSM, no port 22).
# Module: terraform-aws-modules/s3-bucket (pinned).
# ==============================================================================

locals {
  transfer_bucket = "devops-bootcamp-ansible-ssm-haniffkamal"
}

module "ansible_transfer_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "~> 5.18"

  bucket        = local.transfer_bucket
  force_destroy = true

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  server_side_encryption_configuration = {
    rule = {
      apply_server_side_encryption_by_default = {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle_rule = [
    {
      id      = "expire-transfer-files"
      enabled = true
      expiration = {
        days = 1
      }
    }
  ]
}
