# Secrets live in SSM Parameter Store (SecureString), never in Git.
resource "random_password" "grafana_admin" {
  length  = 24
  special = false
}

resource "aws_ssm_parameter" "tunnel_token" {
  name        = "${local.ssm_prefix}/tunnel-token"
  description = "Cloudflare Tunnel token for cloudflared on the monitoring server"
  type        = "SecureString"
  value       = local.tunnel_token
}

resource "aws_ssm_parameter" "grafana_admin_password" {
  name        = "${local.ssm_prefix}/grafana-admin-password"
  description = "Grafana admin password"
  type        = "SecureString"
  value       = random_password.grafana_admin.result
}

# Small private bucket the amazon.aws.aws_ssm connection plugin uses to move files
# between the controller and the targets (Ansible over SSM, no port 22).
resource "aws_s3_bucket" "ansible_transfer" {
  bucket        = local.transfer_bucket
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "ansible_transfer" {
  bucket                  = aws_s3_bucket.ansible_transfer.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "ansible_transfer" {
  bucket = aws_s3_bucket.ansible_transfer.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "ansible_transfer" {
  bucket = aws_s3_bucket.ansible_transfer.id

  rule {
    id     = "expire-transfer-files"
    status = "Enabled"

    filter {}

    expiration {
      days = 1
    }
  }
}
