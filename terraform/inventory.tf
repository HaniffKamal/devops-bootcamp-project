# Terraform writes the Ansible inventory (same pattern as the bootcamp repo).
# The file is committed so the controller gets it with `git pull`.
resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../ansible/inventory.ini"
  file_permission = "0644"

  content = templatefile("${path.module}/templates/inventory.ini.tftpl", {
    web_id        = module.web_server.id
    monitoring_id = module.monitoring_server.id
    region        = var.aws_region
    bucket        = aws_s3_bucket.ansible_transfer.bucket
    ecr_repo_url  = aws_ecr_repository.app.repository_url
    ecr_repo_name = aws_ecr_repository.app.name
    ssm_prefix    = local.ssm_prefix
  })
}
