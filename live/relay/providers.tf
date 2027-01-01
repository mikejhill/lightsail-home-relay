# Credentials come from the environment: GitHub's short-lived sign-in in Actions, or an
# AWS profile on a workstation. None are configured here.
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "lightsail-home-relay"
      ManagedBy = "terraform"
    }
  }
}
