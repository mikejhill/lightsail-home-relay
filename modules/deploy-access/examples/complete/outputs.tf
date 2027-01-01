output "plan_role_arn" {
  description = "Store as the secret AWS_PLAN_ROLE_ARN"
  value       = module.deploy_access.plan_role_arn
}

output "apply_role_arn" {
  description = "Store as the secret AWS_APPLY_ROLE_ARN"
  value       = module.deploy_access.apply_role_arn
}
