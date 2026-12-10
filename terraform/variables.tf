# ==============================================================================
# Input Variables: DevOps Bootcamp Final Project
# ==============================================================================
# Everything has a default, so an empty terraform.tfvars is valid.
# Names, CIDRs and private IPs from the rubric are written in the .tf files.
# ==============================================================================

# ------------------------------------------------------------------------------
# Project identity
# ------------------------------------------------------------------------------

variable "aws_region" {
  description = "AWS region for every resource"
  type        = string
  default     = "ap-southeast-1"
}

variable "domain" {
  description = "Apex domain (DNS managed by hand in Cloudflare)"
  type        = string
  default     = "haniffkamal.my"
}

variable "ssm_prefix" {
  description = "SSM Parameter Store prefix for the project secrets"
  type        = string
  default     = "/devops-bootcamp/final-project-haniffkamal"
}

# ------------------------------------------------------------------------------
# Compute
# ------------------------------------------------------------------------------

variable "key_name" {
  description = "EC2 key pair imported by hand (aws ec2 import-key-pair)"
  type        = string
  default     = "devops-final-haniffkamal"
}

variable "web_instance_type" {
  description = "devops-web-server instance type"
  type        = string
  default     = "t3.micro"
}

variable "controller_instance_type" {
  description = "devops-ansible-controller instance type"
  type        = string
  default     = "t3.small"
}

variable "monitoring_instance_type" {
  description = "devops-monitoring-server instance type"
  type        = string
  default     = "t3.small"
}
