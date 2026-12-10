# ==============================================================================
# GitHub Actions -> AWS without long-lived keys (OIDC)
# ==============================================================================
# Module: terraform-aws-modules/iam/aws (iam-oidc-provider + iam-role).
# The deploy role pushes the image to the one ECR repo and triggers
# deploy.yaml on the Ansible controller through SSM Run Command
# (bonus CI/CD). Its trust is pinned to this repo on the main branch only.
# ==============================================================================

module "github_oidc_provider" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-oidc-provider"
  version = "~> 6.12"

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

module "github_deploy_iam" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "~> 6.12"

  name                    = "devops-github-deploy-role-haniffkamal"
  description             = "GitHub Actions: push one ECR repo and trigger Ansible on the controller"
  use_name_prefix         = false
  create_instance_profile = false

  enable_github_oidc = true
  # GitHub sends the immutable subject form with the owner/repo numeric IDs:
  # repo:HaniffKamal@129153396/devops-bootcamp-project@1488674599:ref:refs/heads/main
  # Keep the plain form too, so the trust survives either token format.
  oidc_subjects = [
    "HaniffKamal@129153396/devops-bootcamp-project@1488674599:ref:refs/heads/main",
    "HaniffKamal/devops-bootcamp-project:ref:refs/heads/main",
  ]
  oidc_audiences = ["sts.amazonaws.com"]

  create_inline_policy = true
  inline_policy_permissions = {
    EcrAuth = {
      actions   = ["ecr:GetAuthorizationToken"]
      resources = ["*"]
    }
    EcrPushOneRepo = {
      actions = [
        "ecr:BatchCheckLayerAvailability",
        "ecr:BatchGetImage",
        "ecr:CompleteLayerUpload",
        "ecr:GetDownloadUrlForLayer",
        "ecr:InitiateLayerUpload",
        "ecr:PutImage",
        "ecr:UploadLayerPart",
      ]
      resources = [local.ecr_repo_arn]
    }
    RunAnsibleOnControllerOnly = {
      actions = ["ssm:SendCommand"]
      resources = [
        module.ansible_controller.arn,
        "arn:aws:ssm:${var.aws_region}::document/AWS-RunShellScript",
      ]
    }
    ReadCommandResult = {
      actions   = ["ssm:GetCommandInvocation", "ssm:ListCommandInvocations"]
      resources = ["*"]
    }
  }

  depends_on = [module.github_oidc_provider]
}

# ---------- Plan role: terraform plan on pull requests (read-only) ----------
module "github_plan_iam" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "~> 6.12"

  name                    = "devops-github-plan-role-haniffkamal"
  description             = "GitHub Actions: terraform plan on pull requests (read-only)"
  use_name_prefix         = false
  create_instance_profile = false

  enable_github_oidc = true
  oidc_subjects = [
    "HaniffKamal@129153396/devops-bootcamp-project@1488674599:pull_request",
    "HaniffKamal/devops-bootcamp-project:pull_request",
  ]
  oidc_audiences = ["sts.amazonaws.com"]

  policies = {
    readonly = "arn:aws:iam::aws:policy/ReadOnlyAccess"
  }

  depends_on = [module.github_oidc_provider]
}
