# ==============================================================================
# IAM: one EC2 role shared by all three servers
# ==============================================================================
# Module: terraform-aws-modules/iam/aws//modules/iam-role (chatbot pattern).
#   - AmazonSSMManagedInstanceCore: SSM Session Manager on every server.
#   - AmazonEC2ContainerRegistryPowerUser: the controller pushes the image and
#     the web server pulls it ("IAM role pada instance", no access keys).
# ==============================================================================

data "aws_caller_identity" "current" {}

module "ec2_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "~> 6.11"

  name            = "devops-ec2-role-haniffkamal"
  description     = "SSM Session Manager + ECR push/pull for the three project servers"
  use_name_prefix = false

  create_instance_profile = true

  trust_policy_permissions = {
    AllowEc2ToAssumeRole = {
      actions = ["sts:AssumeRole"]
      principals = [{
        type        = "Service"
        identifiers = ["ec2.amazonaws.com"]
      }]
    }
  }

  policies = {
    ssm_managed_instance_core = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
    ecr_power_user            = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
  }

  create_inline_policy = true
  inline_policy_permissions = {
    ReadProjectSsmParameters = {
      actions = ["ssm:GetParameter"]
      resources = [
        "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter${var.ssm_prefix}/ssh-private-key",
        "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter${var.ssm_prefix}/tunnel-token",
      ]
    }
  }
}
