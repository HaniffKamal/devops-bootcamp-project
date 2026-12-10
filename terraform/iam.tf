# ==============================================================================
# IAM: one role per server (bonus "IAM least privilege setiap server")
# ==============================================================================
# Module: terraform-aws-modules/iam/aws//modules/iam-role (pinned). Each role
# gets AmazonSSMManagedInstanceCore plus ONLY what that server needs: web pulls
# one ECR repo, the controller starts SSM sessions to the two targets, reads
# the project secrets and pushes the image, monitoring gets nothing extra.
# Web and monitoring explicitly deny reading the project secrets.
# ==============================================================================

locals {
  account_id   = data.aws_caller_identity.current.account_id
  ecr_repo_arn = aws_ecr_repository.app.arn
}

data "aws_caller_identity" "current" {}

# ---------- Web: pull-only from one ECR repo, deny project secrets ----------
module "web_iam" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "~> 6.12"

  name                    = "devops-web-iam-haniffkamal"
  description             = "Web server: SSM Session Manager + ECR pull only"
  use_name_prefix         = false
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
  }

  create_inline_policy = true
  inline_policy_permissions = {
    EcrAuth = {
      actions   = ["ecr:GetAuthorizationToken"]
      resources = ["*"] # this action does not support resource-level permissions
    }
    EcrPullOneRepo = {
      actions = [
        "ecr:BatchGetImage",
        "ecr:GetDownloadUrlForLayer",
        "ecr:BatchCheckLayerAvailability",
      ]
      resources = [local.ecr_repo_arn]
    }
    DenyReadParameters = {
      effect  = "Deny"
      actions = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath", "ssm:GetParameterHistory"]
      resources = [
        "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${var.ssm_prefix}",
        "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${var.ssm_prefix}/*",
      ]
    }
    DenyDecryptParameters = {
      effect    = "Deny"
      actions   = ["kms:Decrypt"]
      resources = ["*"]
      condition = [{
        test     = "StringLike"
        variable = "kms:EncryptionContext:PARAMETER_ARN"
        values   = ["arn:aws:ssm:*:*:parameter${var.ssm_prefix}/*"]
      }]
    }
  }
}

# ---------- Controller: SSM sessions to the two targets, project secrets, ECR push/pull ----------
module "controller_iam" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "~> 6.12"

  name                    = "devops-controller-iam-haniffkamal"
  description             = "Ansible controller: SSM sessions, project secrets and ECR push/pull"
  use_name_prefix         = false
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
  }

  create_inline_policy = true
  inline_policy_permissions = {
    StartSessionToTargetsOnly = {
      actions = ["ssm:StartSession"]
      resources = [
        module.web_server.arn,
        module.monitoring_server.arn,
        # Session Manager documents: the SSM shell and the SSH tunnel used by
        # ansible.cfg's ProxyCommand (AWS-StartSSHSession)
        "arn:aws:ssm:${var.aws_region}:${local.account_id}:document/SSM-SessionManagerRunShell",
        "arn:aws:ssm:${var.aws_region}::document/SSM-SessionManagerRunShell",
        "arn:aws:ssm:${var.aws_region}::document/AWS-StartSSHSession",
      ]
    }
    ManageOwnSessions = {
      actions   = ["ssm:TerminateSession", "ssm:ResumeSession"]
      resources = ["arn:aws:ssm:${var.aws_region}:${local.account_id}:session/*"]
    }
    DescribeInstances = {
      actions   = ["ssm:DescribeInstanceInformation"]
      resources = ["*"]
    }
    ReadProjectParameters = {
      actions = ["ssm:GetParameter", "ssm:GetParameters"]
      resources = [
        "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${var.ssm_prefix}",
        "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${var.ssm_prefix}/*",
      ]
    }
    EcrAuth = {
      actions   = ["ecr:GetAuthorizationToken"]
      resources = ["*"]
    }
    EcrPushPullOneRepo = {
      actions = [
        "ecr:BatchCheckLayerAvailability",
        "ecr:BatchGetImage",
        "ecr:CompleteLayerUpload",
        "ecr:DescribeImages",
        "ecr:GetDownloadUrlForLayer",
        "ecr:InitiateLayerUpload",
        "ecr:PutImage",
        "ecr:UploadLayerPart",
      ]
      resources = [local.ecr_repo_arn]
    }
  }
}

# ---------- Monitoring: SSM core only, deny project secrets ----------
module "monitoring_iam" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "~> 6.12"

  name                    = "devops-monitoring-iam-haniffkamal"
  description             = "Monitoring server: SSM Session Manager only"
  use_name_prefix         = false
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
  }

  create_inline_policy = true
  inline_policy_permissions = {
    DenyReadParameters = {
      effect  = "Deny"
      actions = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath", "ssm:GetParameterHistory"]
      resources = [
        "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${var.ssm_prefix}",
        "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${var.ssm_prefix}/*",
      ]
    }
    DenyDecryptParameters = {
      effect    = "Deny"
      actions   = ["kms:Decrypt"]
      resources = ["*"]
      condition = [{
        test     = "StringLike"
        variable = "kms:EncryptionContext:PARAMETER_ARN"
        values   = ["arn:aws:ssm:*:*:parameter${var.ssm_prefix}/*"]
      }]
    }
  }
}
