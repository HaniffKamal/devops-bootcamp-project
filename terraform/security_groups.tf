# ==============================================================================
# Security Groups: devops-public-sg and devops-private-sg
# ==============================================================================
# Rules exactly as the rubric table. Port 22 from 10.0.0.0/24 lets the Ansible
# controller (10.0.0.135) SSH to the web and monitoring servers. 9100 is open
# to the monitoring server (10.0.0.136/32) only.
# ==============================================================================

module "public_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 6.0"

  name            = "devops-public-sg"
  description     = "Web server: HTTP from anywhere, node_exporter from monitoring only"
  vpc_id          = module.vpc.vpc_id
  use_name_prefix = false

  ingress_rules = {
    http = {
      description = "HTTP from internet"
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "tcp"
      from_port   = 80
      to_port     = 80
    }
    node_exporter = {
      description = "node_exporter from monitoring server only"
      cidr_ipv4   = "10.0.0.136/32"
      ip_protocol = "tcp"
      from_port   = 9100
      to_port     = 9100
    }
    ssh_vpc = {
      description = "SSH from inside VPC (rubric)"
      cidr_ipv4   = module.vpc.vpc_cidr_block
      ip_protocol = "tcp"
      from_port   = 22
      to_port     = 22
    }
  }

  egress_rules = {
    all = {
      description = "All outbound"
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "-1"
    }
  }
}

module "private_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 6.0"

  name            = "devops-private-sg"
  description     = "Controller + monitoring: SSH from inside VPC only"
  vpc_id          = module.vpc.vpc_id
  use_name_prefix = false

  ingress_rules = {
    ssh_vpc = {
      description = "SSH from inside VPC (rubric)"
      cidr_ipv4   = module.vpc.vpc_cidr_block
      ip_protocol = "tcp"
      from_port   = 22
      to_port     = 22
    }
  }

  egress_rules = {
    all = {
      description = "All outbound"
      cidr_ipv4   = "0.0.0.0/0"
      ip_protocol = "-1"
    }
  }
}
