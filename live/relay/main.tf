module "relay" {
  source = "../../modules/relay"

  create_key_pair = var.ssh_public_key != null
  create_budget   = length(var.budget_alert_emails) > 0

  availability_zone   = "${var.region}a"
  home_public_key     = var.home_public_key
  console_ssh_enabled = var.console_ssh_enabled
  ssh_public_key      = var.ssh_public_key
  budget_alert_emails = var.budget_alert_emails

  # The deploy role's permissions depend on this tag, so it must be on the request itself.
  tags = {
    Project = "lightsail-home-relay"
  }
}
