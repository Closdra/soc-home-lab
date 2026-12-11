#!/usr/bin/env bash
# Set a static lab IP on the Kali attacker with NetworkManager.
# Find the connection name first: nmcli -t -f NAME,DEVICE connection show
# Then pass it as the first argument (default "Wired connection 1").

set -euo pipefail

CONN="${1:-Wired connection 1}"

sudo nmcli connection modify "$CONN" \
  ipv4.method manual \
  ipv4.addresses 10.0.50.30/24 \
  ipv4.gateway 10.0.50.2 \
  ipv4.dns "8.8.8.8 8.8.4.4" \
  ipv4.ignore-auto-dns yes \
  ipv6.method disabled

sudo nmcli connection up "$CONN"

ip -br address
ip route
getent ahostsv4 http.kali.org

# Note: if nmcli reports "method=shared", the connection is set to share the
# host's connection instead of acting as a client. The command above switches it
# back to manual.
