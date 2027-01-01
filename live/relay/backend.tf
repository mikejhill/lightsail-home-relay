# The bucket belongs to the account's central setup. Name it at init:
#   terraform init -backend-config="bucket=<state bucket>"
terraform {
  backend "s3" {
    key          = "lightsail-home-relay/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
