# ==============================================================================
# Compute: web server, Ansible controller, monitoring server
# ==============================================================================
# devops-web-server         10.0.0.5   public subnet + Elastic IP
# devops-ansible-controller 10.0.0.135 private subnet
# devops-monitoring-server  10.0.0.136 private subnet (no public IP)
# All three get their own SSM instance profile ("SSM instance profile pada
# ketiga-tiga server", IAM least privilege per server). Ansible connects over
# SSM (amazon.aws.aws_ssm), so the instances have no key pair and port 22 is
# never used (it stays in the SG because the rubric asks for the rule).
# Module: terraform-aws-modules/ec2-instance (lessons ansible1/prometheus/grafana).
# ==============================================================================

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# ---------- Web server (public subnet, 10.0.0.5, Elastic IP) ----------
module "web_server" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.0"

  name                   = "devops-web-server"
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.web_instance_type
  subnet_id              = module.vpc.public_subnets[0]
  private_ip             = "10.0.0.5"
  create_security_group  = false
  vpc_security_group_ids = [module.public_sg.id]
  iam_instance_profile   = module.web_iam.instance_profile_name
  key_name               = var.key_name
  root_block_device      = { size = 16 }
  create_eip             = true
  eip_tags               = { Name = "devops-web-eip" }

  depends_on = [module.vpc]
}

# ---------- Ansible controller (private subnet, 10.0.0.135) ----------
module "ansible_controller" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.0"

  name                   = "devops-ansible-controller"
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.controller_instance_type
  subnet_id              = module.vpc.private_subnets[0]
  private_ip             = "10.0.0.135"
  create_security_group  = false
  vpc_security_group_ids = [module.private_sg.id]
  iam_instance_profile   = module.controller_iam.instance_profile_name
  key_name               = var.key_name
  root_block_device      = { size = 16 }
  user_data = templatefile("${path.module}/templates/controller-userdata.sh.tftpl", {
    repo_url                  = "https://github.com/HaniffKamal/devops-bootcamp-project.git"
    ssh_private_key_parameter = "${var.ssm_prefix}/ssh-private-key"
    aws_region                = var.aws_region
  })
  user_data_replace_on_change = false

  depends_on = [module.vpc]
}

# ---------- Monitoring server (private subnet, 10.0.0.136) ----------
module "monitoring_server" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.0"

  name                   = "devops-monitoring-server"
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.monitoring_instance_type
  subnet_id              = module.vpc.private_subnets[0]
  private_ip             = "10.0.0.136"
  create_security_group  = false
  vpc_security_group_ids = [module.private_sg.id]
  iam_instance_profile   = module.monitoring_iam.instance_profile_name
  key_name               = var.key_name
  root_block_device      = { size = 16 }

  depends_on = [module.vpc]
}
