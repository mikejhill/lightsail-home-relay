# Strict TFLint config. Run from the repository root:
#   tflint --init
#   tflint --recursive --config "$(pwd)/.tflint.hcl" --minimum-failure-severity=notice --format=compact

config {
  call_module_type = "local"
  format           = "compact"
}

plugin "terraform" {
  enabled = true
  preset  = "all"
}

# Design rules no other tool covers. The globs are relative to the folder TFLint starts in.
plugin "best-practices" {
  enabled   = true
  version   = "0.2.1"
  source    = "github.com/mikejhill/tflint-ruleset-best-practices"
  signature = "attestation" # refuse a release that does not verify; needs TFLint 0.62+

  shared_modules = ["modules/*"]
  root_modules   = ["live/*"]
}

plugin "aws" {
  enabled    = true
  version    = "0.50.0"
  source     = "github.com/terraform-linters/tflint-ruleset-aws"
  deep_check = false # true calls AWS APIs and needs credentials
}

rule "terraform_naming_convention" {
  enabled = true
  format  = "snake_case"
}

# Root configurations pin registry modules exactly; shared modules use the same rule.
rule "terraform_module_version" {
  enabled = true
  exact   = true
}
