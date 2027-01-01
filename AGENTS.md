# Agent Instructions

Read [docs/architecture.md](docs/architecture.md) before changing behavior and [CONTRIBUTING.md](CONTRIBUTING.md) for the checks.

- This repository is public. Never add account IDs, home addresses, ports of the home service, or keys.
- Never run `terraform apply` or `destroy`, or approve a deployment, without the owner's go-ahead on a reviewed plan.
- The relay must never hold a secret that reads traffic, and Terraform must never hold a private key.
- Keep `modules/deploy-access` as narrow as it is. A new AWS action needs a reason and a test.
