data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  # Shared hardening for all three servers: IMDSv2 only, encrypted gp3 root disk.
  # No key_name anywhere — access is only through SSM Session Manager.
  instance_metadata = {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
  instance_root_disk = {
    size      = 16
    type      = "gp3"
    encrypted = true
  }
}

# ---------- Web server (public subnet, 10.0.0.5, Elastic IP) ----------
module "web_server" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.4"

  name          = "devops-web-server"
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.web_instance_type

  subnet_id              = module.vpc.public_subnets[0]
  private_ip             = local.web_ip
  vpc_security_group_ids = [module.public_sg.id]
  create_security_group  = false
  iam_instance_profile   = aws_iam_instance_profile.this["web"].name

  ignore_ami_changes = true
  metadata_options   = local.instance_metadata
  root_block_device  = local.instance_root_disk

  depends_on = [aws_nat_gateway.ngw]
}

resource "aws_eip" "web" {
  domain   = "vpc"
  instance = module.web_server.id
  tags     = { Name = "devops-web-eip" }

  depends_on = [module.vpc]
}

# ---------- Ansible controller (private subnet, 10.0.0.135) ----------
module "ansible_controller" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.4"

  name          = "devops-ansible-controller"
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.controller_instance_type

  subnet_id              = module.vpc.private_subnets[0]
  private_ip             = local.controller_ip
  vpc_security_group_ids = [module.private_sg.id]
  create_security_group  = false
  iam_instance_profile   = aws_iam_instance_profile.this["controller"].name

  user_data = templatefile("${path.module}/templates/controller-userdata.sh.tftpl", {
    repo_url = local.repo_url
  })
  user_data_replace_on_change = false

  ignore_ami_changes = true
  metadata_options   = local.instance_metadata
  root_block_device  = local.instance_root_disk

  # Needs the NAT route to download packages during first boot
  depends_on = [aws_route.private_nat]
}

# ---------- Monitoring server (private subnet, 10.0.0.136) ----------
module "monitoring_server" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.4"

  name          = "devops-monitoring-server"
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.monitoring_instance_type

  subnet_id              = module.vpc.private_subnets[0]
  private_ip             = local.monitoring_ip
  vpc_security_group_ids = [module.private_sg.id]
  create_security_group  = false
  iam_instance_profile   = aws_iam_instance_profile.this["monitoring"].name

  ignore_ami_changes = true
  metadata_options   = local.instance_metadata
  root_block_device  = local.instance_root_disk

  depends_on = [aws_route.private_nat]
}
