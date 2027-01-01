# Lightsail Home Relay

[![CI](https://github.com/mikejhill/lightsail-home-relay/actions/workflows/ci.yml/badge.svg)](https://github.com/mikejhill/lightsail-home-relay/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Reach one HTTPS service at home from anywhere, even when your internet provider gives you no public address. Terraform runs a small AWS Lightsail server that passes encrypted traffic to your home router and cannot read it.

```mermaid
flowchart LR
    phone["Phone or laptop"] -->|"HTTPS, TCP 443"| relay["Lightsail relay<br/>static address"]
    relay -->|"WireGuard tunnel"| router["Home router"]
    router -->|"one address and port"| service["HTTPS service at home"]
    router -.->|"opens the tunnel outward"| relay
```

- **Unread.** TLS ends at home. The relay holds no certificate, password, or private home address.
- **Nothing open at home.** The router opens the tunnel, so it works behind carrier-grade NAT (CGNAT).
- **Small.** One server from $5 a month, with TCP 443 and one UDP port open.
- **Replaceable.** The server installs its own security updates. To fix anything else, rebuild it from code.
- **No stored AWS keys.** GitHub Actions signs in for minutes at a time, with separate roles to plan and to apply.

The relay makes a service reachable; it does not decide who may use it. Protect the service itself, for example with client certificates.

## Get Started

1. Create the two roles from the account's own Terraform project: [Authorization](docs/authorization.md).
2. Deploy the relay and connect the router: [Deployment](docs/deployment.md).

## Layout

| Path | Contents |
| --- | --- |
| [modules/relay](modules/relay) | Server, static address, firewall, and optional budget alert |
| [modules/deploy-access](modules/deploy-access) | The IAM roles that deploy it, for the project that manages the AWS account |
| [live/relay](live/relay) | The deployed configuration |
| [tests/e2e](tests/e2e) | Runs the real setup script and sends HTTPS through it |

## Documentation

- [Architecture](docs/architecture.md): how traffic flows, what each part can see, and the limits
- [Authorization](docs/authorization.md): how Terraform signs in to AWS
- [Deployment](docs/deployment.md): set up, rebuild, and remove the relay
- [Contributing](CONTRIBUTING.md) and [Security](SECURITY.md)
