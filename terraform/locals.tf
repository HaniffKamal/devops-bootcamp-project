locals {
  account_id = data.aws_caller_identity.current.account_id

  # Fixed private IPs from the rubric architecture diagram
  web_ip        = "10.0.0.5"
  controller_ip = "10.0.0.135"
  monitoring_ip = "10.0.0.136"
  # NAT gateway pinned so AWS never auto-assigns it 10.0.0.5 before the web server exists
  nat_ip = "10.0.0.4"

  ecr_repo_name   = "devops-bootcamp/final-project-${var.nama}"
  transfer_bucket = "devops-bootcamp-ansible-ssm-${var.nama}"
  ssm_prefix      = "/devops-bootcamp/final-project-${var.nama}"

  repo_url        = "https://github.com/${var.github_owner}/${var.github_repo}.git"
  web_fqdn        = "web.${var.domain}"
  monitoring_fqdn = "monitoring.${var.domain}"
  docs_fqdn       = "docs.${var.domain}"

  # Token format used by `cloudflared tunnel run --token`
  tunnel_token = base64encode(jsonencode({
    a = local.cf_account_id
    t = cloudflare_zero_trust_tunnel_cloudflared.monitoring.id
    s = random_bytes.tunnel_secret.base64
  }))
}
