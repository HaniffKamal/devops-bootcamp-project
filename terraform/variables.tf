variable "aws_region" {
  description = "AWS region for every resource"
  type        = string
  default     = "ap-southeast-1"
}

variable "availability_zone" {
  description = "Single AZ used by both subnets"
  type        = string
  default     = "ap-southeast-1a"
}

variable "nama" {
  description = "Your name (lowercase, no spaces) — used in bucket/ECR/IAM names"
  type        = string
}

variable "domain" {
  description = "Apex domain you own (its DNS is managed by hand in Cloudflare)"
  type        = string
}

variable "github_owner" {
  description = "GitHub user/org that owns the project repo"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name"
  type        = string
  default     = "devops-bootcamp-project"
}

variable "create_github_oidc_provider" {
  description = "false if token.actions.githubusercontent.com already exists in this AWS account"
  type        = bool
  default     = true
}

variable "web_instance_type" {
  type    = string
  default = "t3.micro"
}

variable "controller_instance_type" {
  type    = string
  default = "t3.micro"
}

variable "monitoring_instance_type" {
  type    = string
  default = "t3.small"
}
