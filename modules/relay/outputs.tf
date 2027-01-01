output "public_ip" {
  description = "Static public IPv4 address for the DNS record and the home router's tunnel endpoint, or null when not created"
  value       = try(aws_lightsail_static_ip.this[0].ip_address, null)
}

output "instance_name" {
  description = "Name of the instance, or null when not created"
  value       = try(aws_lightsail_instance.this[0].name, null)
}

output "instance_arn" {
  description = "ARN of the instance, or null when not created"
  value       = try(aws_lightsail_instance.this[0].arn, null)
}

output "key_pair_name" {
  description = "Name of the imported key pair, or null when not created"
  value       = try(aws_lightsail_key_pair.this[0].name, null)
}

output "budget_arn" {
  description = "ARN of the budget, or null when not created"
  value       = try(aws_budgets_budget.this[0].arn, null)
}

output "relay_tunnel_ip" {
  description = "Address of the relay inside the tunnel, or null when not created"
  value       = local.create ? local.relay_tunnel_ip : null
}

output "home_tunnel_ip" {
  description = "Address the home router must use inside the tunnel, or null when not created"
  value       = local.create ? local.home_tunnel_ip : null
}

output "wireguard_port" {
  description = "Public UDP port of the tunnel, or null when not created"
  value       = local.create ? var.wireguard_port : null
}
