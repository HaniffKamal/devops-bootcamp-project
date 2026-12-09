data "cloudflare_zone" "this" {
  filter = {
    name = var.domain
  }
}

locals {
  cf_zone_id    = data.cloudflare_zone.this.zone_id
  cf_account_id = data.cloudflare_zone.this.account.id
}

# ---------- Cloudflare Tunnel for Grafana (no inbound port on the monitoring server) ----------
resource "random_bytes" "tunnel_secret" {
  length = 32
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "monitoring" {
  account_id    = local.cf_account_id
  name          = "devops-monitoring-${var.nama}"
  config_src    = "cloudflare"
  tunnel_secret = random_bytes.tunnel_secret.base64
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "monitoring" {
  account_id = local.cf_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.monitoring.id

  config = {
    ingress = [
      {
        hostname = local.monitoring_fqdn
        service  = "http://grafana:3000" # docker compose service name
      },
      {
        service = "http_status:404"
      },
    ]
  }
}

# ---------- DNS ----------
# web.<domain> → Elastic IP (proxied → Cloudflare serves HTTPS, origin is HTTP:80)
resource "cloudflare_dns_record" "web" {
  zone_id = local.cf_zone_id
  name    = local.web_fqdn
  type    = "A"
  content = aws_eip.web.public_ip
  proxied = true
  ttl     = 1
  comment = "DevOps bootcamp web server (Terraform)"
}

# monitoring.<domain> → tunnel
resource "cloudflare_dns_record" "monitoring" {
  zone_id = local.cf_zone_id
  name    = local.monitoring_fqdn
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.monitoring.id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
  comment = "DevOps bootcamp Grafana via Cloudflare Tunnel (Terraform)"
}

# docs.<domain> → GitHub Pages (must be DNS-only so GitHub can issue its certificate)
resource "cloudflare_dns_record" "docs" {
  zone_id = local.cf_zone_id
  name    = local.docs_fqdn
  type    = "CNAME"
  content = "${lower(var.github_owner)}.github.io"
  proxied = false
  ttl     = 1
  comment = "DevOps bootcamp README on GitHub Pages (Terraform)"
}

# ---------- SSL/TLS mode: Flexible (rubric) ----------
# Zone-wide: affects every hostname in the zone. Record the old value first (blueprint Phase 0)
# and set it back at teardown.
resource "cloudflare_zone_setting" "ssl" {
  zone_id    = local.cf_zone_id
  setting_id = "ssl"
  value      = "flexible"
}
