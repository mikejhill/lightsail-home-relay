provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

module "deploy_access" {
  source = "../.."

  name              = "example-relay"
  region            = "us-east-1"
  oidc_provider_arn = data.aws_iam_openid_connect_provider.github.arn
  plan_subjects     = ["repo:example@1/lightsail-home-relay@2:environment:aws-plan"]
  apply_subjects    = ["repo:example@1/lightsail-home-relay@2:environment:aws-apply"]

  # Lets one person deploy from a workstation with the same narrow role.
  apply_operator_arns = [
    "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_Deploy_0123456789abcdef",
  ]

  state_bucket_arn = "arn:${data.aws_partition.current.partition}:s3:::example-terraform-state"
  budget_arn       = "arn:${data.aws_partition.current.partition}:budgets::${data.aws_caller_identity.current.account_id}:budget/home-relay"

  tags = {
    Example = "complete"
  }
}
