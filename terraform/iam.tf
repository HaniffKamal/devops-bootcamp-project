# One role + instance profile per server. Each gets AmazonSSMManagedInstanceCore
# (so SSM Session Manager works) plus ONLY what that server needs (bonus: least privilege).
locals {
  server_roles = {
    web        = "devops-web-role-${var.nama}"
    controller = "devops-controller-role-${var.nama}"
    monitoring = "devops-monitoring-role-${var.nama}"
  }
  ecr_repo_arn = "arn:aws:ecr:${var.aws_region}:${local.account_id}:repository/${local.ecr_repo_name}"
}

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

  name = "devops-${each.key}-profile-${var.nama}"
  role = aws_iam_role.this[each.key].name
}

# ---------- Web: pull-only from ONE ECR repo ----------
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

# ---------- Controller: SSM sessions to the 2 targets, transfer bucket, own params, ECR push ----------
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
    resources = ["${aws_s3_bucket.ansible_transfer.arn}/*"]
  }
  statement {
    sid       = "AnsibleTransferBucket"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [aws_s3_bucket.ansible_transfer.arn]
  }
  statement {
    sid     = "ReadProjectParameters"
    actions = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = [
      "arn:aws:ssm:${var.aws_region}:${local.account_id}:parameter${local.ssm_prefix}/*",
    ]
  }
  statement {
    sid       = "DecryptSecureStringViaSsm"
    actions   = ["kms:Decrypt"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["ssm.${var.aws_region}.amazonaws.com"]
    }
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

# ---------- Monitoring: nothing extra (SSM core only). Secrets are pushed in by Ansible. ----------

# ---------- Web + monitoring: explicit deny on the project secrets ----------
# AmazonSSMManagedInstanceCore allows ssm:GetParameter(s) on "*", and the AWS-managed aws/ssm
# key lets any principal in the account decrypt through SSM. Without this deny, the web and
# monitoring servers could read the tunnel token and Grafana password. Only the controller
# (Ansible) may read /devops-bootcamp/final-project-<nama>/* (bonus: "IAM least privilege setiap server").
locals {
  denied_param_paths = {
    web        = [local.ssm_prefix]
    monitoring = [local.ssm_prefix]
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
