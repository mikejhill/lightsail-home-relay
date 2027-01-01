provider "aws" {
  region = var.region
}

module "relay" {
  source = "../.."

  create_key_pair = true
  create_budget   = true

  name              = "example-relay"
  availability_zone = "${var.region}a"
  # An example key. Use the public key of your own router.
  home_public_key = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
  wireguard_port  = 51821
  tunnel_cidr     = "10.99.0.0/30"
  reboot_time     = "03:15"

  # An example key. Use your own.
  ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExampleExampleExampleExampleExampleExampleExam example"

  budget_limit_usd    = 10
  budget_alert_emails = ["alerts@example.com"]

  tags = {
    Example = "complete"
  }
}
