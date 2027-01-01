mock_provider "aws" {}

variables {
  availability_zone = "us-east-1a"
  home_public_key   = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
}

run "defaults" {
  command = plan

  assert {
    condition = (
      length(aws_lightsail_instance.this) == 1 && length(aws_lightsail_static_ip.this) == 1
      && length(aws_lightsail_static_ip_attachment.this) == 1 && length(aws_lightsail_instance_public_ports.this) == 1
    )
    error_message = "Defaults must create the instance, its address, and its firewall."
  }

  assert {
    condition     = length(aws_lightsail_key_pair.this) == 0 && length(aws_budgets_budget.this) == 0
    error_message = "The key pair and the budget are opt-in."
  }

  assert {
    condition     = aws_lightsail_instance.this[0].ip_address_type == "ipv4"
    error_message = "The instance must have no IPv6 address, because only IPv4 is filtered here."
  }
}

run "opens_only_https_and_wireguard" {
  command = plan

  assert {
    condition = toset([
      for p in aws_lightsail_instance_public_ports.this[0].port_info : "${p.protocol}/${p.from_port}-${p.to_port}"
    ]) == toset(["tcp/443-443", "udp/51820-51820"])
    error_message = "Only TCP 443 and the WireGuard port may be open by default."
  }
}

run "console_ssh_opens_only_to_the_console" {
  command = plan

  variables {
    console_ssh_enabled = true
  }

  assert {
    condition = alltrue([
      for p in aws_lightsail_instance_public_ports.this[0].port_info :
      length(p.cidrs) == 0 && p.cidr_list_aliases == toset(["lightsail-connect"]) if p.from_port == 22
    ]) && length([for p in aws_lightsail_instance_public_ports.this[0].port_info : p if p.from_port == 22]) == 1
    error_message = "Port 22 must open to the Lightsail console only."
  }
}

run "settings_reach_the_setup_script" {
  command = plan

  variables {
    tunnel_cidr    = "10.99.0.4/30"
    wireguard_port = 40000
  }

  assert {
    condition = alltrue([
      for line in [
        "RELAY_TUNNEL_IP='10.99.0.5'", "HOME_TUNNEL_IP='10.99.0.6'", "TUNNEL_PREFIX='30'", "WIREGUARD_PORT='40000'",
        "HOME_PUBLIC_KEY='xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg='", "REBOOT_TIME='08:30'",
      ] : contains(split("\n", aws_lightsail_instance.this[0].user_data), line)
    ])
    error_message = "Every setting must be a line of its own in front of the setup script."
  }

  assert {
    condition     = output.relay_tunnel_ip == "10.99.0.5" && output.home_tunnel_ip == "10.99.0.6" && output.wireguard_port == 40000
    error_message = "The outputs must match what the relay uses."
  }

  assert {
    condition     = length(aws_lightsail_instance.this[0].user_data) < 16384
    error_message = "Launch scripts are limited to 16 KB."
  }
}

run "create_false_creates_nothing" {
  command = plan

  variables {
    create              = false
    create_key_pair     = true
    create_budget       = true
    ssh_public_key      = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample"
    budget_alert_emails = ["alerts@example.com"]
  }

  assert {
    condition = (
      length(aws_lightsail_instance.this) + length(aws_lightsail_static_ip.this) + length(aws_lightsail_static_ip_attachment.this)
      + length(aws_lightsail_instance_public_ports.this) + length(aws_lightsail_key_pair.this) + length(aws_budgets_budget.this) == 0
    )
    error_message = "create = false must create nothing."
  }

  assert {
    condition = alltrue([
      for value in [
        output.public_ip, output.instance_name, output.instance_arn, output.key_pair_name, output.budget_arn,
        output.relay_tunnel_ip, output.home_tunnel_ip, output.wireguard_port,
      ] : value == null
    ])
    error_message = "Outputs must be null when nothing is created."
  }
}

run "create_key_pair" {
  command = plan

  variables {
    create_key_pair = true
    ssh_public_key  = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample"
  }

  assert {
    condition     = length(aws_lightsail_key_pair.this) == 1 && aws_lightsail_instance.this[0].key_pair_name == "home-relay"
    error_message = "The instance must use the imported key pair."
  }

  assert {
    condition     = length(aws_budgets_budget.this) == 0
    error_message = "create_key_pair must not create the budget."
  }
}

run "existing_key_pair" {
  command = plan

  variables {
    key_pair_name = "existing"
  }

  assert {
    condition     = length(aws_lightsail_key_pair.this) == 0 && aws_lightsail_instance.this[0].key_pair_name == "existing"
    error_message = "The instance must use the key pair the caller names."
  }
}

run "create_budget" {
  command = plan

  variables {
    create_budget       = true
    budget_alert_emails = ["alerts@example.com"]
  }

  assert {
    condition     = length(aws_budgets_budget.this) == 1 && length(aws_budgets_budget.this[0].notification) == 2
    error_message = "The budget must warn about actual and forecasted spending."
  }

  assert {
    condition     = length(aws_lightsail_key_pair.this) == 0
    error_message = "create_budget must not create the key pair."
  }
}

run "rejects_bad_values" {
  command = plan

  variables {
    name              = "not a name"
    availability_zone = "us-east-1"
    blueprint_id      = "windows_server_2025"
    bundle_id         = "nano_ipv6_3_0"
    home_public_key   = "short="
    wireguard_port    = 443
    tunnel_cidr       = "8.8.8.0/30"
    reboot_time       = "3:30 AM"
    budget_limit_usd  = 0
  }

  expect_failures = [
    var.name, var.availability_zone, var.blueprint_id, var.bundle_id, var.home_public_key,
    var.wireguard_port, var.tunnel_cidr, var.reboot_time, var.budget_limit_usd,
  ]
}

run "rejects_a_wide_tunnel_network" {
  command = plan

  variables {
    tunnel_cidr = "10.77.0.0/24"
  }

  expect_failures = [var.tunnel_cidr]
}

run "key_pair_needs_a_key" {
  command = plan

  variables {
    create_key_pair = true
  }

  expect_failures = [var.ssh_public_key]
}

run "rejects_two_key_pairs" {
  command = plan

  variables {
    create_key_pair = true
    ssh_public_key  = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample"
    key_pair_name   = "existing"
  }

  expect_failures = [var.key_pair_name]
}

run "budget_needs_an_address" {
  command = plan

  variables {
    create_budget = true
  }

  expect_failures = [var.budget_alert_emails]
}

run "rejects_bad_email" {
  command = plan

  variables {
    budget_alert_emails = ["nobody"]
  }

  expect_failures = [var.budget_alert_emails]
}
