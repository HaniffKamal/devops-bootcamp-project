output "web_public_ip" {
  value = aws_eip.web.public_ip
}

output "web_instance_id" {
  value = module.web_server.id
}

output "controller_instance_id" {
  value = module.ansible_controller.id
}

output "monitoring_instance_id" {
  value = module.monitoring_server.id
}

output "nat_public_ip" {
  value = aws_eip.nat.public_ip
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "github_deploy_role_arn" {
  value = aws_iam_role.github_deploy.arn
}

output "github_plan_role_arn" {
  value = aws_iam_role.github_plan.arn
}

output "app_url" {
  value = "https://${local.web_fqdn}"
}

output "monitoring_url" {
  value = "https://${local.monitoring_fqdn}"
}

output "docs_url" {
  value = "https://${local.docs_fqdn}"
}

output "grafana_admin_password" {
  value     = random_password.grafana_admin.result
  sensitive = true
}
