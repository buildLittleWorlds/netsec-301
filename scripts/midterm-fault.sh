#!/usr/bin/env bash
# midterm-fault.sh: introduce one hidden fault on the Raspberry Pi subnet router
# for the Week 9 midterm, and undo it afterward.
#
# Read this script before running it. It changes only settings that the
# "undo" command restores, and none of them affect SSH access to the Pi.
#
# Usage (on the Pi):
#   sudo ./midterm-fault.sh break <lan-cidr> <router-lan-ip>
#   sudo ./midterm-fault.sh reveal
#   sudo ./midterm-fault.sh undo  <lan-cidr> <router-lan-ip>
#
# Example:
#   sudo ./midterm-fault.sh break 192.168.1.0/24 192.168.1.1

set -euo pipefail

STATE=/root/.midterm-fault
cmd=${1:-}
lan_cidr=${2:-}
router_ip=${3:-}

need_root() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "Run with sudo." >&2
    exit 1
  fi
}

need_args() {
  if [ -z "$lan_cidr" ] || [ -z "$router_ip" ]; then
    echo "Give the LAN range and the router's LAN address, for example:" >&2
    echo "  sudo $0 $cmd 192.168.1.0/24 192.168.1.1" >&2
    exit 1
  fi
}

undo_all() {
  # Restore every setting any fault could have changed. Safe to run twice.
  sysctl -q -w net.ipv4.ip_forward=1
  tailscale set --advertise-routes="$lan_cidr"
  while iptables -C FORWARD -d "$router_ip" -p tcp --dport 80 -j DROP 2>/dev/null; do
    iptables -D FORWARD -d "$router_ip" -p tcp --dport 80 -j DROP
  done
  while iptables -C FORWARD -d "$router_ip" -p tcp --dport 443 -j DROP 2>/dev/null; do
    iptables -D FORWARD -d "$router_ip" -p tcp --dport 443 -j DROP
  done
}

case "$cmd" in
  break)
    need_root; need_args
    if [ -f "$STATE" ]; then
      echo "A fault is already active. Run 'undo' first." >&2
      exit 1
    fi
    fault=$(( (RANDOM % 3) + 1 ))
    case "$fault" in
      1) sysctl -q -w net.ipv4.ip_forward=0
         desc="Kernel IP forwarding was turned off (net.ipv4.ip_forward=0)." ;;
      2) tailscale set --advertise-routes=
         desc="The Pi stopped advertising the subnet route ($lan_cidr)." ;;
      3) iptables -I FORWARD 1 -d "$router_ip" -p tcp --dport 80 -j DROP
         iptables -I FORWARD 1 -d "$router_ip" -p tcp --dport 443 -j DROP
         desc="A firewall rule drops forwarded TCP 80 and 443 to $router_ip." ;;
    esac
    printf '%s\n' "$desc" > "$STATE"
    chmod 600 "$STATE"
    echo "A fault is now active. Diagnose it from another device before running 'reveal'."
    ;;
  reveal)
    need_root
    if [ -f "$STATE" ]; then cat "$STATE"; else echo "No fault is recorded."; fi
    ;;
  undo)
    need_root; need_args
    undo_all
    rm -f "$STATE"
    echo "All midterm faults undone. Check: sysctl net.ipv4.ip_forward; tailscale status; sudo iptables -L FORWARD -n | head"
    echo "If the route shows as unapproved in the admin console, approve it again."
    ;;
  *)
    echo "Usage: sudo $0 {break|undo} <lan-cidr> <router-lan-ip>  |  sudo $0 reveal" >&2
    exit 1
    ;;
esac
