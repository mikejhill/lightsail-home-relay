# The relay: plain Debian with systemd and an SSH server, as on Lightsail. The setup script
# must install everything else itself.
FROM debian:trixie-slim AS relay
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates iproute2 openssh-server procps systemd systemd-sysv \
  && rm -rf /var/lib/apt/lists/*
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]

# The home router with an HTTPS service behind it, and the client outside.
FROM debian:trixie-slim AS peer
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl iproute2 nginx-light openssl wireguard-tools \
  && rm -rf /var/lib/apt/lists/*
CMD ["sleep", "infinity"]
