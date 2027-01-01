# Contributing

## Checks

`python scripts/check.py` runs every Terraform check. It needs no AWS account. Name checks to run only those, such as `python scripts/check.py fmt tflint test`.

It uses Terraform 1.17, [TFLint](https://github.com/terraform-linters/tflint), [Trivy](https://trivy.dev), [Checkov](https://www.checkov.io), and [terraform-docs](https://terraform-docs.io). A check whose tool is missing reports `NOT RUN`; CI runs them all.

`sudo tests/e2e/run.sh` needs Linux, Docker, and the WireGuard kernel module. It runs the real setup script in a container and sends HTTPS through it.

After you change a module's variables or outputs, run `terraform-docs --config .terraform-docs.yml <module>`.

## Pull Requests

- Titles follow [Conventional Commits](https://www.conventionalcommits.org/). The title becomes the commit message.
- Never commit account IDs, home addresses, or keys, in examples too.
- A change to `modules/relay/files/bootstrap.sh` replaces the running server. Say so in the description.
