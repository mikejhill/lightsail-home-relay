# shellcheck shell=sh
# Sets up the relay on its first boot. Lightsail runs launch scripts once, as root, with
# /bin/sh. Terraform puts the settings checked below in front of this file.
#
# The relay passes TCP 443 to the home router through WireGuard without decrypting it.
# It holds no certificate, password, or home address, so it is replaced, never repaired.
set -eu

: "${RELAY_TUNNEL_IP:?}" "${HOME_TUNNEL_IP:?}" "${TUNNEL_PREFIX:?}"
: "${WIREGUARD_PORT:?}" "${HOME_PUBLIC_KEY:?}" "${REBOOT_TIME:?}"

export DEBIAN_FRONTEND=noninteractive
apt-get -o DPkg::Lock::Timeout=300 -o Acquire::Retries=5 update
apt-get -o DPkg::Lock::Timeout=300 -o Acquire::Retries=5 install -y --no-install-recommends \
  nftables unattended-upgrades wireguard-tools

# Firewall. The Lightsail firewall decides who reaches port 22; this one drops the rest
# again and limits forwarding to the one allowed path.
cat > /etc/nftables.conf <<EOF
#!/usr/sbin/nft -f
flush ruleset

table inet relay {
  chain input {
    type filter hook input priority filter; policy drop;
    iif "lo" accept
    ct state established,related accept
    ct state invalid drop
    icmp type echo-request limit rate 10/second accept
    udp sport 67 udp dport 68 accept
    udp dport $WIREGUARD_PORT accept
    tcp dport 22 accept
  }

  chain forward {
    type filter hook forward priority filter; policy drop;
    # The tunnel's packets are smaller than the internet's.
    tcp flags syn tcp option maxseg size set rt mtu
    ct state established,related accept
    iifname != "wg0" oifname "wg0" ip daddr $HOME_TUNNEL_IP tcp dport 443 ct status dnat accept
  }

  chain prerouting {
    type nat hook prerouting priority dstnat; policy accept;
    iifname != "wg0" tcp dport 443 dnat ip to $HOME_TUNNEL_IP
  }

  chain postrouting {
    type nat hook postrouting priority srcnat; policy accept;
    # Replies must come back through the tunnel.
    oifname "wg0" masquerade
  }
}
EOF
systemctl enable nftables.service
systemctl restart nftables.service

printf 'net.ipv4.ip_forward = 1\n' > /etc/sysctl.d/60-relay.conf
sysctl -p /etc/sysctl.d/60-relay.conf

# Tunnel. The private key is made here and never leaves the server.
(
  umask 077
  wg genkey > /etc/wireguard/wg0.key
  cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
Address = $RELAY_TUNNEL_IP/$TUNNEL_PREFIX
ListenPort = $WIREGUARD_PORT
PostUp = wg set %i private-key /etc/wireguard/wg0.key

[Peer]
PublicKey = $HOME_PUBLIC_KEY
AllowedIPs = $HOME_TUNNEL_IP/32
EOF
)
systemctl enable --now wg-quick@wg0.service

# Sign-in by key only.
mkdir -p /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/10-relay.conf <<EOF
PasswordAuthentication no
KbdInteractiveAuthentication no
X11Forwarding no
AllowTcpForwarding no
EOF
if systemctl is-active --quiet ssh.service; then
  systemctl reload ssh.service
fi

# Security updates install by themselves, and the server restarts when one needs it.
cat > /etc/apt/apt.conf.d/52-relay <<EOF
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-WithUsers "true";
Unattended-Upgrade::Automatic-Reboot-Time "$REBOOT_TIME";
EOF

echo "Relay ready. WireGuard public key: $(wg show wg0 public-key)"
