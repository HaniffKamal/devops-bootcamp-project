# ==============================================================================
# IAM: one role per server (bonus "IAM least privilege setiap server")
# ==============================================================================
# Each role gets AmazonSSMManagedInstanceCore (SSM Session Manager) plus ONLY
# what that server needs: web pulls one ECR repo, the controller starts SSM
# sessions on the two targets, reads the project secrets and pushes the image,
# monitoring gets nothing extra. Web and monitoring explicitly deny reading
# the project secrets.
# ==============================================================================

locals {
  server_roles = {
    web        = "devops-web-role-haniffkamal"
    controller = "devops-controller-role-haniffkamal"
    monitoring = "devops-monitoring-role-haniffkamal"
  }
  ecr_repo_arn = aws_ecr_repository.app.arn
  account_id   = data.aws_caller_identity.current.account_id
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  for_each = local.server_roles

  name               = each.value
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  for_each = local.server_roles

  role       = aws_iam_role.this[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "this" {
  for_each = local.server_roles

  name = "devops-${each.key}-profile-haniffkamal"
  role = aws_iam_role.this[each.key].name
}

# ---------- Web: pull-only from one ECR repo ----------
data "aws_iam_policy_document" "web" {
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"] # this action does not support resource-level permissions
  }
  statement {
    sid = "EcrPullOneRepo"
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchCheckLayerAvailability",
    ]
    resources = [local.ecr_repo_arn]
  }
}

resource "aws_iam_role_policy" "web" {
  name   = "web-ecr-pull"
  role   = aws_iam_role.this["web"].id
  policy = data.aws_iam_policy_document.web.json
}

# ---------- Controller: SSM sessions to the two targets, transfer bucket,
#            project secrets, ECR push/pull ----------
data "aws_iam_policy_document" "controller" {
  statement {
    sid     = "StartSessionToTargetsOnly"
    actions = ["ssm:StartSession"]
    resources = [
      module.web_server.arn,
      module.monitoring_server.arn,
      # default Session Manager document (account-scoped and AWS-owned form)
      "arn:aws:ssm:${var.aws_region}:${local.account_id}:document/SSM-SessionManagerRunShell",
      "arn:aws:ssm:${var.aws_region}::document/SSM-SessionManagerRunShell",
    ]
  }
  statement {
    sid       = "ManageOwnSessions"
    actions   = ["ssm:TerminateSession", "ssm:ResumeSession"]
    resources = ["arn:aws:ssm:${var.aws_region}:${local.account_id}:session/*"]
  }
  statement {
    sid       = "DescribeInstances"
    actions   = ["ssm:DescribeInstanceInformation"]
    resources = ["*"]
  }
  statement {
    sid       = "AnsibleTransferObjects"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${module.ansible_transfer_bucket.s3_bucket_arn}/*"]
  }
  statement {
    sid       = "AnsibleTransferBucket"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [module.ansible_transfer_bucket.s3_bucket_arn]
  }
  statement {
    sid     = "ReadProjectParameters"
    actions = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = [
      "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${var.ssm_prefix}",
      "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${var.ssm_prefix}/*",
    ]
  }
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    sid = "EcrPushPullOneRepo"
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

resource "aws_iam_role_policy" "controller" {
  name   = "controller-ansible-ssm"
  role   = aws_iam_role.this["controller"].id
  policy = data.aws_iam_policy_document.controller.json
}

# ---------- Monitoring: nothing extra (SSM core only) ----------

# ---------- Web + monitoring: explicit deny on the project secrets ----------
# AmazonSSMManagedInstanceCore allows ssm:GetParameter(s) on "*". Without this
# deny, the web and monitoring servers could read the project parameters.
locals {
  denied_param_paths = {
    web        = [var.ssm_prefix]
    monitoring = [var.ssm_prefix]
  }
}

data "aws_iam_policy_document" "deny_params" {
  for_each = local.denied_param_paths

  statement {
    sid     = "DenyReadParameters"
    effect  = "Deny"
    actions = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath", "ssm:GetParameterHistory"]
    resources = flatten([for p in each.value : [
      "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${p}",
      "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${p}/*",
    ]])
  }
  statement {
    sid       = "DenyDecryptParameters"
    effect    = "Deny"
    actions   = ["kms:Decrypt"]
    resources = ["*"]
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:PARAMETER_ARN"
      values   = [for p in each.value : "arn:aws:ssm:*:*:parameter${p}/*"]
    }
  }
}

resource "aws_iam_role_policy" "deny_params" {
  for_each = local.denied_param_paths

  name   = "deny-parameter-reads"
  role   = aws_iam_role.this[each.key].id
  policy = data.aws_iam_policy_document.deny_params[each.key].json
}
