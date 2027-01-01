# Relay Module

Creates the Lightsail server, its static address, and its firewall, and sets the server up to pass TCP 443 to a home router through WireGuard. The server cannot decrypt what it passes. The [architecture](../../docs/architecture.md) explains the design.

```hcl
module "relay" {
  source = "git::https://github.com/mikejhill/lightsail-home-relay.git//modules/relay?ref=<commit>"

  availability_zone = "us-east-1a"
  home_public_key   = "<the router's WireGuard public key>"
}
```

- Changing any setting that reaches the setup script (`home_public_key`, `wireguard_port`, `tunnel_cidr`, `reboot_time`) or the script itself replaces the server. The static address stays, but the server makes a new WireGuard key, which the home router then needs.
- The WireGuard private key is made on the server. It is never in Terraform's state.

See [examples/complete](examples/complete) for every option.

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
| [aws_budgets_budget.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/budgets_budget) | resource |
| [aws_lightsail_instance.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lightsail_instance) | resource |
| [aws_lightsail_instance_public_ports.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lightsail_instance_public_ports) | resource |
| [aws_lightsail_key_pair.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lightsail_key_pair) | resource |
| [aws_lightsail_static_ip.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lightsail_static_ip) | resource |
| [aws_lightsail_static_ip_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lightsail_static_ip_attachment) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| availability\_zone | Availability Zone of the instance, such as us-east-1a. Choose the region closest to home, because all traffic passes through both | `string` | n/a | yes |
| home\_public\_key | WireGuard public key of the home router | `string` | n/a | yes |
| blueprint\_id | Lightsail operating system image. The setup script supports Debian 13 | `string` | `"debian_13"` | no |
| budget\_alert\_emails | Addresses the budget warns. Required when create\_budget is true. They are stored in the Terraform state | `set(string)` | `[]` | no |
| budget\_limit\_usd | Monthly Lightsail spending, in US dollars, above which the budget warns | `number` | `7` | no |
| bundle\_id | Lightsail plan. nano\_3\_0 is the smallest Linux plan with a public IPv4 address | `string` | `"nano_3_0"` | no |
| console\_ssh\_enabled | Opens port 22 to the Lightsail console's browser terminal only. Turn it on to read the relay's public key or for an emergency, then off | `bool` | `false` | no |
| create | Controls whether any resource in this module is created | `bool` | `true` | no |
| create\_budget | Controls whether a monthly budget for Lightsail spending is created. It warns by email; it does not stop spending | `bool` | `false` | no |
| create\_key\_pair | Controls whether ssh\_public\_key is imported as a Lightsail key pair. When false, key\_pair\_name or the region's default key pair is used | `bool` | `false` | no |
| key\_pair\_name | Existing Lightsail key pair to use when create\_key\_pair is false. Null uses the region's default key pair | `string` | `null` | no |
| name | Name of the instance, static IP, key pair, and budget | `string` | `"home-relay"` | no |
| reboot\_time | Time of day, in UTC, when the relay may restart to finish a security update | `string` | `"08:30"` | no |
| ssh\_public\_key | OpenSSH public key for administration through the tunnel. Required when create\_key\_pair is true | `string` | `null` | no |
| tags | Tags added to every resource that supports them. Lightsail static IPs take none through Terraform | `map(string)` | `{}` | no |
| tunnel\_cidr | Private /30 network of the tunnel. The relay takes the first address and the home router the second. It must not overlap a network at home | `string` | `"10.77.0.0/30"` | no |
| wireguard\_port | Public UDP port the relay listens on for the home router's tunnel | `number` | `51820` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| budget\_arn | ARN of the budget, or null when not created |
| home\_tunnel\_ip | Address the home router must use inside the tunnel, or null when not created |
| instance\_arn | ARN of the instance, or null when not created |
| instance\_name | Name of the instance, or null when not created |
| key\_pair\_name | Name of the imported key pair, or null when not created |
| public\_ip | Static public IPv4 address for the DNS record and the home router's tunnel endpoint, or null when not created |
| relay\_tunnel\_ip | Address of the relay inside the tunnel, or null when not created |
| wireguard\_port | Public UDP port of the tunnel, or null when not created |
<!-- END_TF_DOCS -->
