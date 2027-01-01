locals {
  create = var.create

  key_pair_name = var.create_key_pair ? try(aws_lightsail_key_pair.this[0].name, null) : var.key_pair_name

  # The tunnel holds exactly two hosts: the relay and the home router.
  relay_tunnel_ip = cidrhost(var.tunnel_cidr, 1)
  home_tunnel_ip  = cidrhost(var.tunnel_cidr, 2)

  # Settings first, then the same script the end-to-end test runs. It holds no secret:
  # the relay generates its WireGuard private key itself, and only public keys are here.
  user_data = join("\n", [
    "RELAY_TUNNEL_IP='${local.relay_tunnel_ip}'",
    "HOME_TUNNEL_IP='${local.home_tunnel_ip}'",
    "TUNNEL_PREFIX='${split("/", var.tunnel_cidr)[1]}'",
    "WIREGUARD_PORT='${var.wireguard_port}'",
    "HOME_PUBLIC_KEY='${var.home_public_key}'",
    "REBOOT_TIME='${var.reboot_time}'",
    file("${path.module}/files/bootstrap.sh"),
  ])

  # Everything not listed here is closed. Lightsail opens 22 and 80 on a new instance;
  # applying this list closes both.
  public_ports = merge(
    {
      https     = { protocol = "tcp", port = 443, cidrs = ["0.0.0.0/0"], aliases = [] }
      wireguard = { protocol = "udp", port = var.wireguard_port, cidrs = ["0.0.0.0/0"], aliases = [] }
    },
    var.console_ssh_enabled ? {
      console_ssh = { protocol = "tcp", port = 22, cidrs = [], aliases = ["lightsail-connect"] }
    } : {},
  )
}

resource "aws_lightsail_key_pair" "this" {
  count = local.create && var.create_key_pair ? 1 : 0

  name       = var.name
  public_key = var.ssh_public_key

  tags = var.tags
}

resource "aws_lightsail_instance" "this" {
  count = local.create ? 1 : 0

  name              = var.name
  availability_zone = var.availability_zone
  blueprint_id      = var.blueprint_id
  bundle_id         = var.bundle_id
  ip_address_type   = "ipv4"
  key_pair_name     = local.key_pair_name
  user_data         = local.user_data

  tags = var.tags
}

resource "aws_lightsail_instance_public_ports" "this" {
  count = local.create ? 1 : 0

  instance_name = aws_lightsail_instance.this[0].name

  dynamic "port_info" {
    for_each = local.public_ports

    content {
      protocol          = port_info.value.protocol
      from_port         = port_info.value.port
      to_port           = port_info.value.port
      cidrs             = port_info.value.cidrs
      cidr_list_aliases = port_info.value.aliases
    }
  }

  lifecycle {
    # A rebuilt instance keeps its name but starts with Lightsail's default open ports.
    replace_triggered_by = [aws_lightsail_instance.this[0].arn]
  }
}

resource "aws_lightsail_static_ip" "this" {
  count = local.create ? 1 : 0

  name = var.name
}

resource "aws_lightsail_static_ip_attachment" "this" {
  count = local.create ? 1 : 0

  instance_name  = aws_lightsail_instance.this[0].name
  static_ip_name = aws_lightsail_static_ip.this[0].name

  lifecycle {
    # A rebuilt instance keeps its name, so only this trigger attaches the address again.
    replace_triggered_by = [aws_lightsail_instance.this[0].arn]
  }
}

resource "aws_budgets_budget" "this" {
  count = local.create && var.create_budget ? 1 : 0

  name         = var.name
  budget_type  = "COST"
  limit_amount = tostring(var.budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "Service"
    values = ["Amazon Lightsail"]
  }

  dynamic "notification" {
    for_each = toset(["ACTUAL", "FORECASTED"])

    content {
      notification_type          = notification.value
      comparison_operator        = "GREATER_THAN"
      threshold                  = 100
      threshold_type             = "PERCENTAGE"
      subscriber_email_addresses = var.budget_alert_emails
    }
  }

  tags = var.tags
}
