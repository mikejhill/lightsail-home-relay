# The real provider renders the policies, so the tests read the JSON that IAM would get.
# Rendering calls no API, and the roles are only planned.
provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
}

variables {
  region            = "us-east-1"
  oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
  plan_subjects     = ["repo:example@1/relay@2:environment:aws-plan"]
  apply_subjects    = ["repo:example@1/relay@2:environment:aws-apply"]
  state_bucket_arn  = "arn:aws:s3:::example-state"
}

run "defaults" {
  command = plan

  assert {
    condition = (
      length(aws_iam_role.plan) == 1 && length(aws_iam_role.apply) == 1
      && length(aws_iam_role_policy.plan) == 1 && length(aws_iam_role_policy.apply) == 1
    )
    error_message = "Defaults must create both roles with one policy each."
  }
}

run "each_role_trusts_only_its_own_environment" {
  command = plan

  assert {
    condition = alltrue([
      for role, subject in { plan = "repo:example@1/relay@2:environment:aws-plan", apply = "repo:example@1/relay@2:environment:aws-apply" } :
      length(jsondecode(data.aws_iam_policy_document.assume[role].json).Statement) == 1
      && jsondecode(data.aws_iam_policy_document.assume[role].json).Statement[0].Condition.StringEquals == {
        "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub" = subject
      }
    ])
    error_message = "Each role must accept exactly one audience and its own subject."
  }
}

run "plan_role_changes_nothing" {
  command = plan

  variables {
    budget_arn = "arn:aws:budgets::123456789012:budget/home-relay"
  }

  assert {
    condition = toset([
      for action in flatten([for s in jsondecode(data.aws_iam_policy_document.plan[0].json).Statement : s.Action]) :
      action if !can(regex(":(Get|List|View)", action))
    ]) == toset(["s3:PutObject"])
    error_message = "The plan role may only read, and save its plan."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(data.aws_iam_policy_document.plan[0].json).Statement :
      s.Resource == "arn:aws:s3:::example-state/lightsail-home-relay/plans/*" if s.Action == "s3:PutObject"
    ])
    error_message = "The plan role must not write the state."
  }
}

run "apply_role_stays_in_scope" {
  command = plan

  variables {
    budget_arn = "arn:aws:budgets::123456789012:budget/home-relay"
  }

  assert {
    condition = alltrue([
      for s in jsondecode(data.aws_iam_policy_document.apply[0].json).Statement :
      try(s.Condition.StringEquals["aws:RequestedRegion"], "") == "us-east-1" if s.Resource == "*"
    ])
    error_message = "A statement for every resource must be limited to the region."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(data.aws_iam_policy_document.apply[0].json).Statement :
      try(s.Condition.StringEquals["aws:ResourceTag/Project"], "") == "lightsail-home-relay"
      if contains(flatten([s.Action]), "lightsail:DeleteInstance")
    ])
    error_message = "Only the relay's own instance may be deleted."
  }

  assert {
    condition = alltrue([
      for action in flatten([for s in jsondecode(data.aws_iam_policy_document.apply[0].json).Statement : s.Action]) :
      can(regex("^(lightsail|s3|budgets):[A-Z][A-Za-z]+$", action))
    ])
    error_message = "The apply role must not use wildcards in actions, or reach IAM and other services."
  }
}

run "no_budget_access_by_default" {
  command = plan

  assert {
    condition     = !strcontains(data.aws_iam_policy_document.apply[0].json, "budgets:") && !strcontains(data.aws_iam_policy_document.apply[0].json, "kms:")
    error_message = "Budget and KMS access are opt-in."
  }
}

run "state_kms_key" {
  command = plan

  variables {
    state_kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/example"
  }

  assert {
    condition     = strcontains(data.aws_iam_policy_document.plan[0].json, "key/example") && strcontains(data.aws_iam_policy_document.apply[0].json, "key/example")
    error_message = "Both roles need the key that encrypts the state."
  }
}

run "create_false_creates_nothing" {
  command = plan

  variables {
    create = false
  }

  assert {
    condition = (
      length(aws_iam_role.plan) + length(aws_iam_role.apply) + length(aws_iam_role_policy.plan) + length(aws_iam_role_policy.apply)
      + length(data.aws_iam_policy_document.assume) + length(data.aws_iam_policy_document.read)
      + length(data.aws_iam_policy_document.plan) + length(data.aws_iam_policy_document.apply) == 0
    )
    error_message = "create = false must create and read nothing."
  }

  assert {
    condition     = output.plan_role_arn == null && output.apply_role_arn == null
    error_message = "Outputs must be null when nothing is created."
  }
}

run "without_plan_role" {
  command = plan

  variables {
    create_plan_role = false
  }

  assert {
    condition     = length(aws_iam_role.plan) + length(aws_iam_role_policy.plan) == 0 && length(aws_iam_role.apply) == 1
    error_message = "create_plan_role = false must leave only the apply role."
  }
}

run "without_apply_role" {
  command = plan

  variables {
    create_apply_role = false
  }

  assert {
    condition     = length(aws_iam_role.apply) + length(aws_iam_role_policy.apply) == 0 && length(aws_iam_role.plan) == 1
    error_message = "create_apply_role = false must leave only the plan role."
  }
}

run "operators_only" {
  command = plan

  variables {
    oidc_provider_arn   = null
    plan_subjects       = []
    apply_subjects      = []
    plan_operator_arns  = ["arn:aws:iam::123456789012:role/operator"]
    apply_operator_arns = ["arn:aws:iam::123456789012:role/operator"]
  }

  assert {
    condition     = jsondecode(data.aws_iam_policy_document.assume["apply"].json).Statement[0].Principal == { AWS = "arn:aws:iam::123456789012:role/operator" }
    error_message = "The role must trust exactly the operator role."
  }
}

run "roles_need_someone_to_trust" {
  command = plan

  variables {
    plan_subjects  = []
    apply_subjects = []
  }

  expect_failures = [aws_iam_role.plan, aws_iam_role.apply]
}

run "rejects_loose_trust" {
  command = plan

  variables {
    plan_subjects       = ["repo:example/relay:*"]
    apply_subjects      = ["repo:example/relay:ref:refs/heads/main"]
    plan_operator_arns  = ["arn:aws:iam::123456789012:root"]
    apply_operator_arns = ["arn:aws:iam::123456789012:user/someone"]
  }

  expect_failures = [var.plan_subjects, var.apply_subjects, var.plan_operator_arns, var.apply_operator_arns]
}

run "rejects_bad_values" {
  command = plan

  variables {
    name              = "not a name"
    region            = "us-east-1a"
    oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/example.com"
    state_bucket_arn  = "arn:aws:s3:::example-state/path"
    state_key         = "*"
    saved_plan_prefix = "plans"
  }

  expect_failures = [
    var.name, var.region, var.oidc_provider_arn, var.state_bucket_arn, var.state_key, var.saved_plan_prefix,
  ]
}
