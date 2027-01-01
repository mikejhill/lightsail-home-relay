# Deploy Access Module

Creates two IAM roles for this project: one that can only plan, and one that can apply. Neither has a password or an access key. Call it from the Terraform project that manages the AWS account, not from this repository: a role that could edit its own permissions would limit nothing. [Authorization](../../docs/authorization.md) explains the choices.

```hcl
module "relay_deploy_access" {
  source = "git::https://github.com/mikejhill/lightsail-home-relay.git//modules/deploy-access?ref=<commit>"

  region            = "us-east-1"
  oidc_provider_arn = aws_iam_openid_connect_provider.github.arn
  plan_subjects     = ["repo:<owner>@<owner id>/<repository>@<repository id>:environment:aws-plan"]
  apply_subjects    = ["repo:<owner>@<owner id>/<repository>@<repository id>:environment:aws-apply"]
  state_bucket_arn  = aws_s3_bucket.terraform_state.arn
}
```

See [examples/complete](examples/complete) for every kind of access.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.11 |
| aws | >= 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| aws | >= 6.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_iam_role.apply](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.plan](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.apply](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.plan](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_policy_document.apply](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.assume](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.plan](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.read](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| region | The only region the roles may use Lightsail in | `string` | n/a | yes |
| state\_bucket\_arn | ARN of the private S3 bucket that holds the Terraform state | `string` | n/a | yes |
| apply\_operator\_arns | IAM role ARNs, such as an IAM Identity Center role, that may assume the apply role from a workstation | `set(string)` | `[]` | no |
| apply\_subjects | Exact GitHub token subjects that may apply. Use a subject that ends in an environment with a required reviewer | `set(string)` | `[]` | no |
| budget\_arn | ARN of the relay's budget, when this project manages one. Null grants no access to budgets | `string` | `null` | no |
| create | Controls whether any resource in this module is created | `bool` | `true` | no |
| create\_apply\_role | Controls whether the role for applying is created | `bool` | `true` | no |
| create\_plan\_role | Controls whether the read-only role for planning is created | `bool` | `true` | no |
| name | Prefix of the role names, which end in -plan and -apply | `string` | `"lightsail-home-relay"` | no |
| oidc\_provider\_arn | ARN of the account's IAM OIDC provider for token.actions.githubusercontent.com. Required when a role has GitHub subjects | `string` | `null` | no |
| permissions\_boundary\_arn | Permissions boundary for both roles, when the account requires one | `string` | `null` | no |
| plan\_operator\_arns | IAM role ARNs, such as an IAM Identity Center role, that may assume the plan role from a workstation | `set(string)` | `[]` | no |
| plan\_subjects | Exact GitHub token subjects that may plan. Use a subject that ends in a protected environment | `set(string)` | `[]` | no |
| project\_tag | Value of the Project tag that marks the relay's resources. The apply role can change only Lightsail instances and key pairs that carry it | `string` | `"lightsail-home-relay"` | no |
| saved\_plan\_prefix | Key prefix for saved plans between the plan and apply jobs. Expire it after a day with a lifecycle rule on the bucket | `string` | `"lightsail-home-relay/plans/"` | no |
| state\_key | Object key of the relay's state in the bucket | `string` | `"lightsail-home-relay/terraform.tfstate"` | no |
| state\_kms\_key\_arn | Customer managed KMS key that encrypts the bucket. Null when it uses S3 or AWS managed keys | `string` | `null` | no |
| tags | Tags added to both roles | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| apply\_role\_arn | ARN of the apply role, or null when not created |
| plan\_role\_arn | ARN of the plan role, or null when not created |
<!-- END_TF_DOCS -->
