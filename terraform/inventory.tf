# ==============================================================================
# Ansible Inventory: rendered from templates/inventory.ini.tftpl
# ==============================================================================
# Terraform writes ansible/inventory.ini on every apply, so the instance IDs
# used by the SSM connection always match the running servers.
# ==============================================================================

resource "local_file" "ansible_inventory" {
  filename = "${path.module}/../ansible/inventory.ini"
  content = templatefile("${path.module}/templates/inventory.ini.tftpl", {
    web_ip        = module.web_server.private_ip
    web_id        = module.web_server.id
    monitoring_ip = module.monitoring_server.private_ip
    monitoring_id = module.monitoring_server.id
    region        = var.aws_region
    bucket        = module.ansible_transfer_bucket.s3_bucket_id
    ssm_prefix    = var.ssm_prefix
    ecr_repo_name = aws_ecr_repository.app.name
    ecr_repo_url  = aws_ecr_repository.app.repository_url
  })
}
