#!/usr/bin/env bash
# Runs the relay's real setup script, as Terraform renders it, in a Debian container. Then
# sends HTTPS from a client, through the relay and its WireGuard tunnel, to a service at
# "home" that requires a client certificate. Needs Linux, Docker, WireGuard, and Terraform.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
module="$here/../../modules/relay"
id="relay-e2e-$$"
relay="$id-relay" home="$id-home" client="$id-client"
work=$(mktemp -d)
relay_ip=10.88.0.10
failures=0

cleanup() {
  docker rm -f "$relay" "$home" "$client" > /dev/null 2>&1 || true
  docker network rm "$id" > /dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

check() {
  local name=$1
  shift
  if "$@" > "$work/check.log" 2>&1; then
    echo "ok      $name"
  else
    echo "FAILED  $name"
    sed 's/^/        /' "$work/check.log"
    failures=$((failures + 1))
  fi
}
refuses() { ! "$@"; }
request() {
  docker exec "$client" curl --silent --show-error --fail --max-time 15 --cacert /tls/ca.crt \
    --resolve "home.test:443:$relay_ip" --output /dev/null --write-out '%{size_download}' "$@"
}
with_certificate() { request --cert /tls/client.crt --key /tls/client.key "$@"; }
downloads_whole_file() { test "$(with_certificate https://home.test/large)" = 5000000; }
refused_for_missing_certificate() {
  test "$(docker exec "$client" curl --silent --max-time 15 --cacert /tls/ca.crt \
    --resolve "home.test:443:$relay_ip" --output /dev/null --write-out '%{http_code}' https://home.test/)" = 400
}
connects() { docker exec "$client" timeout 3 bash -c "exec 3<>/dev/tcp/$1/$2"; }
relay_is_up() { docker exec "$relay" wg show wg0 > /dev/null 2>&1; }

docker build --quiet --target relay --tag "$id:relay" "$here" > /dev/null
docker build --quiet --target peer --tag "$id:peer" "$here" > /dev/null
docker network create --subnet 10.88.0.0/24 "$id" > /dev/null
docker run --detach --name "$relay" --network "$id" --ip "$relay_ip" --privileged --cgroupns=host \
  --volume /sys/fs/cgroup:/sys/fs/cgroup:rw --tmpfs /run --tmpfs /tmp "$id:relay" > /dev/null
for name in "$home" "$client"; do
  docker run --detach --name "$name" --network "$id" --cap-add NET_ADMIN "$id:peer" > /dev/null
  docker exec "$name" mkdir -p /tls
done

# Home: a WireGuard key, and a service with its own certificate authority.
home_key=$(docker exec "$home" sh -c 'umask 077; wg genkey > /etc/wireguard/home.key; wg pubkey < /etc/wireguard/home.key')
docker exec "$home" sh -euc '
  cd /tls
  openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=test-ca -keyout ca.key -out ca.crt 2> /dev/null
  for who in home.test client; do
    openssl req -newkey rsa:2048 -nodes -subj "/CN=$who" -keyout "$who.key" -out "$who.csr" 2> /dev/null
    printf "subjectAltName=DNS:%s\n" "$who" > "$who.ext"
    openssl x509 -req -days 1 -in "$who.csr" -CA ca.crt -CAkey ca.key -CAcreateserial -extfile "$who.ext" -out "$who.crt" 2> /dev/null
  done
  head -c 5000000 /dev/urandom > /var/www/html/large
  echo home > /var/www/html/index.html
  cat > /etc/nginx/sites-enabled/default <<EOF
server {
  listen 443 ssl;
  listen 8443 ssl;
  root /var/www/html;
  ssl_certificate /tls/home.test.crt;
  ssl_certificate_key /tls/home.test.key;
  ssl_client_certificate /tls/ca.crt;
  ssl_verify_client on;
}
EOF
  nginx'
for file in ca.crt client.crt client.key; do
  docker cp --quiet "$home:/tls/$file" "$work/$file"
  docker cp --quiet "$work/$file" "$client:/tls/$file"
done

# Relay: exactly what Terraform would pass to Lightsail.
TF_DATA_DIR="$work/terraform" terraform -chdir="$module" init -backend=false -input=false > /dev/null
echo 'base64encode(local.user_data)' |
  TF_DATA_DIR="$work/terraform" terraform -chdir="$module" console \
    -var availability_zone=us-east-1a -var "home_public_key=$home_key" |
  tr -d '"\r\n' | base64 -d > "$work/user-data"
docker cp --quiet "$work/user-data" "$relay:/root/user-data"
docker exec "$relay" sh -c 'systemctl is-system-running --wait' > /dev/null || true
docker exec "$relay" /bin/sh /root/user-data > "$work/setup.log" 2>&1 || {
  cat "$work/setup.log"
  exit 1
}

# The router's side of the tunnel, as docs/deployment.md describes it.
relay_key=$(docker exec "$relay" wg show wg0 public-key)
docker exec "$home" sh -euc "
  ip link add wg0 type wireguard
  wg set wg0 private-key /etc/wireguard/home.key peer '$relay_key' endpoint $relay_ip:51820 \
    persistent-keepalive 1 allowed-ips 10.77.0.1/32
  ip address add 10.77.0.2/30 dev wg0
  ip link set wg0 mtu 1420 up"
# A route the client could use to get past the relay's one allowed port.
docker exec "$client" ip route add 10.77.0.0/30 via "$relay_ip"
sleep 3

check "HTTPS reaches home with a client certificate" with_certificate https://home.test/
check "Large downloads arrive whole" downloads_whole_file
check "Home refuses a client without a certificate" refused_for_missing_certificate
check "Port 80 is closed" refuses connects "$relay_ip" 80
check "Port 8443 is closed" refuses connects "$relay_ip" 8443
check "Home's port 8443 answers on the tunnel itself" docker exec "$home" timeout 3 bash -c 'exec 3<>/dev/tcp/10.77.0.2/8443'
check "No other port at home can be reached through the relay" refuses connects 10.77.0.2 8443
# shellcheck disable=SC2016 # expanded inside the container
check "The private key is readable by root only" docker exec "$relay" sh -c 'test "$(stat -c %a:%U /etc/wireguard/wg0.key)" = 600:root'
check "The setup log does not hold the private key" refuses grep -qF "$(docker exec "$relay" cat /etc/wireguard/wg0.key)" "$work/setup.log"
check "Security updates may restart the server" docker exec "$relay" sh -c \
  'apt-config dump | grep -q "Automatic-Reboot \"true\"" && apt-config dump | grep -q "Automatic-Reboot-Time \"08:30\"" && apt-config dump | grep -q "Periodic::Unattended-Upgrade \"1\""'
check "Passwords cannot be used over SSH" docker exec "$relay" sh -c 'mkdir -p /run/sshd && sshd -T | grep -qx "passwordauthentication no"'

docker restart "$relay" > /dev/null
for _ in $(seq 30); do
  relay_is_up && break
  sleep 1
done
sleep 7 # WireGuard retries a lost handshake every five seconds
check "The relay works again after a restart" with_certificate https://home.test/
check "The firewall is back after a restart" refuses connects 10.77.0.2 8443

if [ "$failures" -gt 0 ]; then
  echo "$failures check(s) failed"
  docker exec "$relay" sh -c 'wg show; nft list ruleset; systemctl --failed --no-pager' || true
  exit 1
fi
