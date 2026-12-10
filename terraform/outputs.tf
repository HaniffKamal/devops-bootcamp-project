# ==============================================================================
# Outputs: values the next steps need (Cloudflare record, SSM sessions)
# ==============================================================================

output "web_public_ip" {
  description = "Elastic IP of devops-web-server (Cloudflare web A record points here)"
  value       = module.web_server.public_ip
}

output "controller_instance_id" {
  description = "devops-ansible-controller instance ID (aws ssm start-session --target)"
  value       = module.ansible_controller.id
}

output "web_instance_id" {
  description = "devops-web-server instance ID"
  value       = module.web_server.id
}

output "monitoring_instance_id" {
  description = "devops-monitoring-server instance ID"
  value       = module.monitoring_server.id
}

output "ecr_repository_url" {
  description = "Private ECR repository URL for the app image"
  value       = aws_ecr_repository.app.repository_url
}

output "github_deploy_role_arn" {
  description = "OIDC role assumed by GitHub Actions (repo variable AWS_DEPLOY_ROLE_ARN)"
  value       = module.github_deploy_iam.arn
}

output "github_plan_role_arn" {
  description = "Read-only OIDC role assumed by terraform-plan.yaml on PRs (repo variable AWS_PLAN_ROLE_ARN)"
  value       = module.github_plan_iam.arn
}

output "app_url" {
  description = "Public app URL (Cloudflare proxy, SSL Flexible)"
  value       = "https://web.${var.domain}"
}

output "monitoring_url" {
  description = "Grafana URL through the Cloudflare Tunnel"
  value       = "https://monitoring.${var.domain}"
}

output "docs_url" {
  description = "Project documentation on GitHub Pages"
  value       = "https://docs.${var.domain}"
}
