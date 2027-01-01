# Architecture

## Path of a Request

1. A client resolves the service's name to the relay's static address and connects to TCP 443.
2. The relay rewrites only the destination address and sends the packets into the WireGuard tunnel. It also replaces the source address, so that replies return the same way.
3. The home router passes that one port to the service and blocks everything else that comes from the tunnel.
4. The service completes the TLS handshake with the client. The relay sees encrypted data only.

## What Each Part Holds

| Part | Holds | Does Not Hold |
| --- | --- | --- |
| Relay | Its own WireGuard private key, the router's public key | TLS keys, passwords, home addresses |
| Home router | Its own WireGuard private key, the relay's public key | AWS access |
| Terraform state | Resource names and the public address, public keys, alert email addresses | Any private key |
| This repository | Code | Account IDs, addresses, keys |

## If the Relay Is Taken Over

An attacker who controls the relay can see who connects and when, stop the service, and connect to the one service port. They cannot read the traffic or reach anything else at home, as long as the router blocks the rest.

They could also try to get a certificate for your name, because the name points to their server. Prevent that with a DNS CAA record that allows your certificate authority only through DNS validation:

```text
example.com. CAA 0 issue "letsencrypt.org; validationmethods=dns-01"
```

## Decisions

| Decision | Reason |
| --- | --- |
| Packet forwarding instead of a reverse proxy | A proxy would be one more program to update, and would invite ending TLS on the relay |
| IPv4 only | Lightsail has a separate IPv6 firewall, which Terraform would have to keep in step. Networks that are IPv6 only reach IPv4 through their provider |
| The server makes its own WireGuard key | A key made by Terraform would be stored in the state and in the launch script. The cost: after a rebuild, the router needs the new public key |
| Port 22 closed to the internet | Administration goes through the tunnel. The Lightsail console is the way in when the tunnel is down, and only while `console_ssh_enabled` is true |
| Firewall rules in Lightsail and on the server | A rebuilt server starts with ports 22 and 80 open in Lightsail until Terraform applies its rules |

## Limits

- **The service sees one client address.** All connections appear to come from the router's tunnel, so address-based bans affect everyone at once.
- **Transfer counts twice.** Each byte enters and leaves the relay, and Lightsail counts both toward the plan's allowance. Above it, outbound traffic costs extra.
- **A budget warns, but never stops spending.** AWS has no fixed spending cap.
- **One server.** When it restarts for an update, access from outside stops for about a minute.
