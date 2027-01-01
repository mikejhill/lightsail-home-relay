locals {
  create             = var.create
  create_plan_role   = local.create && var.create_plan_role
  create_apply_role  = local.create && var.create_apply_role
  state_object_arn   = "${var.state_bucket_arn}/${var.state_key}"
  saved_plan_objects = "${var.state_bucket_arn}/${var.saved_plan_prefix}*"
  lightsail_arn      = "arn:*:lightsail:${var.region}:*"
}

data "aws_iam_policy_document" "assume" {
  for_each = local.create ? {
    plan  = { subjects = var.plan_subjects, operators = var.plan_operator_arns }
    apply = { subjects = var.apply_subjects, operators = var.apply_operator_arns }
  } : {}

  dynamic "statement" {
    for_each = length(each.value.subjects) > 0 ? [each.value.subjects] : []

    content {
      sid     = "GitHubActions"
      actions = ["sts:AssumeRoleWithWebIdentity"]

      principals {
        type        = "Federated"
        identifiers = [var.oidc_provider_arn]
      }

      condition {
        test     = "StringEquals"
        variable = "token.actions.githubusercontent.com:aud"
        values   = ["sts.amazonaws.com"]
      }

      condition {
        test     = "StringEquals"
        variable = "token.actions.githubusercontent.com:sub"
        values   = statement.value
      }
    }
  }

  dynamic "statement" {
    for_each = length(each.value.operators) > 0 ? [each.value.operators] : []

    content {
      sid     = "Operators"
      actions = ["sts:AssumeRole"]

      principals {
        type        = "AWS"
        identifiers = statement.value
      }
    }
  }
}

# What both roles need: reading the relay and its Terraform state.
data "aws_iam_policy_document" "read" {
  count = local.create ? 1 : 0

  # These actions support no resource limits.
  statement {
    sid = "ReadRelay"
    actions = [
      "lightsail:GetInstance",
      "lightsail:GetInstancePortStates",
      "lightsail:GetKeyPair",
      "lightsail:GetOperation",
      "lightsail:GetStaticIp",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  statement {
    sid       = "FindState"
    actions   = ["s3:ListBucket"]
    resources = [var.state_bucket_arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = [var.state_key, "${var.saved_plan_prefix}*"]
    }
  }

  statement {
    sid       = "ReadState"
    actions   = ["s3:GetObject"]
    resources = [local.state_object_arn]
  }

  dynamic "statement" {
    for_each = var.state_kms_key_arn == null ? [] : [var.state_kms_key_arn]

    content {
      sid       = "UseStateKey"
      actions   = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"]
      resources = [statement.value]
    }
  }

  dynamic "statement" {
    for_each = var.budget_arn == null ? [] : [var.budget_arn]

    content {
      sid       = "ReadBudget"
      actions   = ["budgets:ListTagsForResource", "budgets:ViewBudget"]
      resources = [statement.value]
    }
  }
}

data "aws_iam_policy_document" "plan" {
  count = local.create_plan_role ? 1 : 0

  source_policy_documents = [data.aws_iam_policy_document.read[0].json]

  statement {
    sid       = "SavePlan"
    actions   = ["s3:PutObject"]
    resources = [local.saved_plan_objects]
  }
}

data "aws_iam_policy_document" "apply" {
  count = local.create_apply_role ? 1 : 0

  source_policy_documents = [data.aws_iam_policy_document.read[0].json]

  statement {
    sid       = "ReadSavedPlan"
    actions   = ["s3:GetObject"]
    resources = [local.saved_plan_objects]
  }

  statement {
    sid       = "WriteState"
    actions   = ["s3:PutObject"]
    resources = [local.state_object_arn]
  }

  statement {
    sid       = "LockState"
    actions   = ["s3:DeleteObject", "s3:GetObject", "s3:PutObject"]
    resources = ["${local.state_object_arn}.tflock"]
  }

  statement {
    sid       = "CreateTaggedInstance"
    actions   = ["lightsail:CreateInstances"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Project"
      values   = [var.project_tag]
    }
  }

  # AWS offers no resource or tag limit for these two.
  statement {
    sid       = "CreateUntaggable"
    actions   = ["lightsail:AllocateStaticIp", "lightsail:ImportKeyPair"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # Terraform cannot tag a Lightsail static IP, so this covers every one in the region.
  statement {
    sid       = "ManageStaticIps"
    actions   = ["lightsail:AttachStaticIp", "lightsail:DetachStaticIp", "lightsail:ReleaseStaticIp"]
    resources = ["${local.lightsail_arn}:StaticIp/*"]
  }

  statement {
    sid = "ManageTaggedRelay"
    actions = [
      "lightsail:AttachStaticIp",
      "lightsail:CloseInstancePublicPorts",
      "lightsail:DeleteInstance",
      "lightsail:DeleteKeyPair",
      "lightsail:PutInstancePublicPorts",
      "lightsail:SetIpAddressType",
      "lightsail:TagResource",
      "lightsail:UntagResource",
    ]
    resources = ["${local.lightsail_arn}:Instance/*", "${local.lightsail_arn}:KeyPair/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Project"
      values   = [var.project_tag]
    }
  }

  # A new resource gets its tags in a second step. Only one without a Project tag can be
  # claimed, so this does not reach another project's tagged resources.
  statement {
    sid       = "TagNewRelay"
    actions   = ["lightsail:TagResource"]
    resources = ["${local.lightsail_arn}:Instance/*", "${local.lightsail_arn}:KeyPair/*"]

    condition {
      test     = "Null"
      variable = "aws:ResourceTag/Project"
      values   = ["true"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Project"
      values   = [var.project_tag]
    }
  }

  dynamic "statement" {
    for_each = var.budget_arn == null ? [] : [var.budget_arn]

    content {
      sid       = "ManageBudget"
      actions   = ["budgets:ModifyBudget", "budgets:TagResource", "budgets:UntagResource"]
      resources = [statement.value]
    }
  }
}

resource "aws_iam_role" "plan" {
  count = local.create_plan_role ? 1 : 0

  name                 = "${var.name}-plan"
  description          = "Reads the relay and its Terraform state to plan changes"
  assume_role_policy   = data.aws_iam_policy_document.assume["plan"].json
  max_session_duration = 3600
  permissions_boundary = var.permissions_boundary_arn

  tags = var.tags

  lifecycle {
    precondition {
      condition     = length(var.plan_subjects) + length(var.plan_operator_arns) > 0
      error_message = "The plan role needs plan_subjects or plan_operator_arns, or nobody can use it."
    }
  }
}

resource "aws_iam_role_policy" "plan" {
  count = local.create_plan_role ? 1 : 0

  name   = "relay"
  role   = aws_iam_role.plan[0].name
  policy = data.aws_iam_policy_document.plan[0].json
}

resource "aws_iam_role" "apply" {
  count = local.create_apply_role ? 1 : 0

  name                 = "${var.name}-apply"
  description          = "Creates, changes, and deletes the relay through Terraform"
  assume_role_policy   = data.aws_iam_policy_document.assume["apply"].json
  max_session_duration = 3600
  permissions_boundary = var.permissions_boundary_arn

  tags = var.tags

  lifecycle {
    precondition {
      condition     = length(var.apply_subjects) + length(var.apply_operator_arns) > 0
      error_message = "The apply role needs apply_subjects or apply_operator_arns, or nobody can use it."
    }
  }
}

resource "aws_iam_role_policy" "apply" {
  count = local.create_apply_role ? 1 : 0

  name   = "relay"
  role   = aws_iam_role.apply[0].name
  policy = data.aws_iam_policy_document.apply[0].json
}
