variable "create" {
  description = "Controls whether any resource in this module is created"
  type        = bool
  default     = true
  nullable    = false
}

variable "create_plan_role" {
  description = "Controls whether the read-only role for planning is created"
  type        = bool
  default     = true
  nullable    = false
}

variable "create_apply_role" {
  description = "Controls whether the role for applying is created"
  type        = bool
  default     = true
  nullable    = false
}

variable "name" {
  description = "Prefix of the role names, which end in -plan and -apply"
  type        = string
  default     = "lightsail-home-relay"
  nullable    = false

  validation {
    condition     = can(regex("^[A-Za-z0-9+=,.@_-]{1,58}$", var.name))
    error_message = "name must be 1-58 characters of letters, digits, and +=,.@_-."
  }
}

variable "region" {
  description = "The only region the roles may use Lightsail in"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.region))
    error_message = "region must look like us-east-1."
  }
}

variable "oidc_provider_arn" {
  description = "ARN of the account's IAM OIDC provider for token.actions.githubusercontent.com. Required when a role has GitHub subjects"
  type        = string
  default     = null

  validation {
    condition     = length(var.plan_subjects) + length(var.apply_subjects) == 0 || can(regex("^arn:[a-z-]+:iam::[0-9]{12}:oidc-provider/token\\.actions\\.githubusercontent\\.com$", var.oidc_provider_arn))
    error_message = "oidc_provider_arn must be the ARN of the GitHub Actions OIDC provider when a role has GitHub subjects."
  }
}

variable "plan_subjects" {
  description = "Exact GitHub token subjects that may plan. Use a subject that ends in a protected environment"
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for s in var.plan_subjects : can(regex("^repo:[^*?]+/[^*?]+:environment:[^*?:]+$", s))])
    error_message = "plan_subjects must be exact environment subjects, without wildcards, such as repo:owner@1/repo@2:environment:aws-plan."
  }
}

variable "apply_subjects" {
  description = "Exact GitHub token subjects that may apply. Use a subject that ends in an environment with a required reviewer"
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for s in var.apply_subjects : can(regex("^repo:[^*?]+/[^*?]+:environment:[^*?:]+$", s))])
    error_message = "apply_subjects must be exact environment subjects, without wildcards, such as repo:owner@1/repo@2:environment:aws-apply."
  }
}

variable "plan_operator_arns" {
  description = "IAM role ARNs, such as an IAM Identity Center role, that may assume the plan role from a workstation"
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for arn in var.plan_operator_arns : can(regex("^arn:[a-z-]+:iam::[0-9]{12}:role/[^*]+$", arn))])
    error_message = "plan_operator_arns must be exact IAM role ARNs. IAM users and whole accounts are not accepted."
  }
}

variable "apply_operator_arns" {
  description = "IAM role ARNs, such as an IAM Identity Center role, that may assume the apply role from a workstation"
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for arn in var.apply_operator_arns : can(regex("^arn:[a-z-]+:iam::[0-9]{12}:role/[^*]+$", arn))])
    error_message = "apply_operator_arns must be exact IAM role ARNs. IAM users and whole accounts are not accepted."
  }
}

variable "permissions_boundary_arn" {
  description = "Permissions boundary for both roles, when the account requires one"
  type        = string
  default     = null
}

variable "state_bucket_arn" {
  description = "ARN of the private S3 bucket that holds the Terraform state"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^arn:[a-z-]+:s3:::[a-z0-9.-]{3,63}$", var.state_bucket_arn))
    error_message = "state_bucket_arn must be the ARN of a bucket, without a path."
  }
}

variable "state_key" {
  description = "Object key of the relay's state in the bucket"
  type        = string
  default     = "lightsail-home-relay/terraform.tfstate"
  nullable    = false

  validation {
    condition     = can(regex("^[^/*?][^*?]*$", var.state_key))
    error_message = "state_key must be an exact key without a leading slash or wildcards."
  }
}

variable "saved_plan_prefix" {
  description = "Key prefix for saved plans between the plan and apply jobs. Expire it after a day with a lifecycle rule on the bucket"
  type        = string
  default     = "lightsail-home-relay/plans/"
  nullable    = false

  validation {
    condition     = can(regex("^[^/*?][^*?]*/$", var.saved_plan_prefix))
    error_message = "saved_plan_prefix must end in a slash and hold no wildcards."
  }
}

variable "state_kms_key_arn" {
  description = "Customer managed KMS key that encrypts the bucket. Null when it uses S3 or AWS managed keys"
  type        = string
  default     = null
}

variable "budget_arn" {
  description = "ARN of the relay's budget, when this project manages one. Null grants no access to budgets"
  type        = string
  default     = null
}

variable "project_tag" {
  description = "Value of the Project tag that marks the relay's resources. The apply role can change only Lightsail instances and key pairs that carry it"
  type        = string
  default     = "lightsail-home-relay"
  nullable    = false
}

variable "tags" {
  description = "Tags added to both roles"
  type        = map(string)
  default     = {}
  nullable    = false
}
