output "public_ip" {
  description = "Address for the DNS record and the home router's tunnel endpoint"
  value       = module.relay.public_ip
}

output "home_tunnel_ip" {
  description = "Address the home router uses inside the tunnel"
  value       = module.relay.home_tunnel_ip
}

output "relay_tunnel_ip" {
  description = "Address of the relay inside the tunnel, for administration over SSH"
  value       = module.relay.relay_tunnel_ip
}

output "wireguard_port" {
  description = "UDP port of the tunnel endpoint"
  value       = module.relay.wireguard_port
}
