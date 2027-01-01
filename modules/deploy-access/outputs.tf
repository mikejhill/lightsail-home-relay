output "plan_role_arn" {
  description = "ARN of the plan role, or null when not created"
  value       = try(aws_iam_role.plan[0].arn, null)
}

output "apply_role_arn" {
  description = "ARN of the apply role, or null when not created"
  value       = try(aws_iam_role.apply[0].arn, null)
}
