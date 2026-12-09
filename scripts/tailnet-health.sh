#!/usr/bin/env bash
# tailnet-health.sh: hourly health check for the NETSEC 301 tailnet (Week 14).
#
# Runs a list of checks and prints one line for each: OK, WARN, or FAIL.
# Exit status: 0 if every check passed, 1 if any warned, 2 if any failed.
#
# Written to run on the Raspberry Pi as root, from a systemd timer.
# Settings come from a file of NAME=value lines (default
# /etc/netsec301/health.env). Every setting is optional: a check whose
# setting is missing is skipped, and says so.
#
#   EXPECT_FORWARDING=1          this host should forward packets (subnet router)
#   EXPECT_ROUTES=1              number of subnet routes that should be approved
#   EXPECT_NO_FORWARD_DROP=1     the FORWARD chain should contain no DROP rules
#   DIRECT_PEERS="vps"           peers that should be reachable without a relay
#   OUTSIDE_HOST=203.0.113.10    a public address that should expose nothing...
#   CLOSED_PORTS="22 80 443"     ...on these TCP ports
#   TS_OAUTH_CLIENT_ID=...       OAuth client with read-only access to devices
#   TS_OAUTH_CLIENT_SECRET=...   (keep this file mode 600 and out of Git)
#   KEY_WARN_DAYS=14             warn when a device key expires within this many days
#   OFFLINE_HOURS=24             warn when a tagged device has been unseen this long
#
# Usage: tailnet-health.sh [path-to-settings-file]

set -u

CONF="${1:-${TAILNET_HEALTH_CONF:-/etc/netsec301/health.env}}"
if [ -r "$CONF" ]; then
  # shellcheck disable=SC1090
  . "$CONF"
fi

KEY_WARN_DAYS="${KEY_WARN_DAYS:-14}"
OFFLINE_HOURS="${OFFLINE_HOURS:-24}"

worst=0
ok()   { echo "OK    $*"; }
skip() { echo "SKIP  $*"; }
warn() { echo "WARN  $*"; [ "$worst" -lt 1 ] && worst=1; return 0; }
fail() { echo "FAIL  $*"; worst=2; }

need() { command -v "$1" >/dev/null 2>&1; }

for tool in tailscale jq; do
  if ! need "$tool"; then
    fail "required tool not installed: $tool"
    exit 2
  fi
done

# --- 1. Is the client running and connected? --------------------------------
status_json="$(tailscale status --json 2>/dev/null)"
state="$(printf '%s' "$status_json" | jq -r '.BackendState // "unknown"' 2>/dev/null)"
if [ "$state" = "Running" ]; then
  ok "tailscaled is running and connected"
else
  fail "tailscaled state is '${state:-unknown}' (expected Running)"
fi

# --- 2. Does the client report health warnings? -----------------------------
n_health="$(printf '%s' "$status_json" | jq -r '(.Health // []) | length' 2>/dev/null)"
if [ "${n_health:-0}" -eq 0 ] 2>/dev/null; then
  ok "client reports no health warnings"
else
  first="$(printf '%s' "$status_json" | jq -r '.Health[0]' 2>/dev/null)"
  warn "client reports ${n_health} health warning(s); first: ${first}"
fi

# --- 3. Is packet forwarding on? (midterm fault 1) --------------------------
if [ "${EXPECT_FORWARDING:-0}" = "1" ]; then
  fwd="$(sysctl -n net.ipv4.ip_forward 2>/dev/null)"
  if [ "$fwd" = "1" ]; then
    ok "IPv4 forwarding is on"
  else
    fail "IPv4 forwarding is off; the subnet route and exit node cannot work"
  fi
else
  skip "forwarding check (EXPECT_FORWARDING not set)"
fi

# --- 4. Are the subnet routes advertised and approved? (midterm fault 2) ----
metric() {  # print the value of a metric that has no labels
  tailscale metrics print 2>/dev/null | awk -v m="$1" '$1 == m { print int($2); found=1 } END { if (!found) print "" }'
}
if [ -n "${EXPECT_ROUTES:-}" ]; then
  adv="$(metric tailscaled_advertised_routes)"
  app="$(metric tailscaled_approved_routes)"
  if [ -z "$adv" ] || [ -z "$app" ]; then
    warn "could not read route metrics (client older than 1.78?)"
  elif [ "$adv" -lt "$EXPECT_ROUTES" ]; then
    fail "advertising ${adv} subnet route(s), expected ${EXPECT_ROUTES}"
  elif [ "$app" -lt "$EXPECT_ROUTES" ]; then
    fail "${app} of ${adv} advertised route(s) approved, expected ${EXPECT_ROUTES}; approve in the admin console"
  else
    ok "${app} subnet route(s) advertised and approved"
  fi
else
  skip "route check (EXPECT_ROUTES not set)"
fi

# --- 5. Any leftover DROP rules in the forwarding path? (midterm fault 3) ---
if [ "${EXPECT_NO_FORWARD_DROP:-0}" = "1" ]; then
  if need iptables; then
    drops="$(iptables -S FORWARD 2>/dev/null | grep -c -- '-j DROP')"
    if [ "${drops:-0}" -eq 0 ]; then
      ok "no DROP rules in the FORWARD chain"
    else
      fail "${drops} DROP rule(s) in the FORWARD chain: $(iptables -S FORWARD | grep -- '-j DROP' | head -1)"
    fi
  else
    skip "forward-chain check (iptables not installed)"
  fi
else
  skip "forward-chain check (EXPECT_NO_FORWARD_DROP not set)"
fi

# --- 6. Are important peers reachable directly? (midterm drill 3) -----------
if [ -n "${DIRECT_PEERS:-}" ]; then
  for peer in $DIRECT_PEERS; do
    out="$(tailscale ping -c 5 "$peer" 2>&1 | tail -1)"
    case "$out" in
      *"via DERP"*)    warn "path to ${peer} is relayed through DERP: ${out}" ;;
      *"peer-relay"*)  warn "path to ${peer} uses a peer relay: ${out}" ;;
      *pong*)          ok "path to ${peer} is direct" ;;
      *)               fail "no reply from ${peer}: ${out}" ;;
    esac
  done
else
  skip "direct-path check (DIRECT_PEERS not set)"
fi

# --- 7. Does the public server expose anything? (Week 6) --------------------
if [ -n "${OUTSIDE_HOST:-}" ] && [ -n "${CLOSED_PORTS:-}" ]; then
  if need nc; then
    open=""
    for port in $CLOSED_PORTS; do
      if nc -z -w 3 "$OUTSIDE_HOST" "$port" >/dev/null 2>&1; then
        open="$open $port"
      fi
    done
    if [ -z "$open" ]; then
      ok "${OUTSIDE_HOST} answers on none of: ${CLOSED_PORTS}"
    else
      fail "${OUTSIDE_HOST} is answering on public TCP port(s):${open}"
    fi
  else
    skip "outside-port check (nc not installed)"
  fi
else
  skip "outside-port check (OUTSIDE_HOST or CLOSED_PORTS not set)"
fi

# --- 8. Tailnet-wide checks through the API ---------------------------------
if [ -n "${TS_OAUTH_CLIENT_ID:-}" ] && [ -n "${TS_OAUTH_CLIENT_SECRET:-}" ]; then
  if ! need curl; then
    skip "API checks (curl not installed)"
  else
    token="$(curl -s -m 15 \
      -d "client_id=${TS_OAUTH_CLIENT_ID}" \
      -d "client_secret=${TS_OAUTH_CLIENT_SECRET}" \
      https://api.tailscale.com/api/v2/oauth/token | jq -r '.access_token // empty' 2>/dev/null)"
    if [ -z "$token" ]; then
      fail "could not get an API token; check the OAuth client and its secret"
    else
      devices="$(curl -s -m 15 -H "Authorization: Bearer ${token}" \
        https://api.tailscale.com/api/v2/tailnet/-/devices)"
      count="$(printf '%s' "$devices" | jq -r '.devices | length' 2>/dev/null)"
      if [ -z "$count" ] || [ "$count" = "null" ]; then
        fail "API did not return a device list"
      else
        ok "API lists ${count} device(s)"

        # Keys expiring soon.
        expiring="$(printf '%s' "$devices" | jq -r --argjson days "$KEY_WARN_DAYS" '
          .devices[]
          | select(.keyExpiryDisabled != true and (.expires // "") != "")
          | (.expires | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) as $t
          | select($t > 0 and $t - now < ($days * 86400))
          | "\(.hostname) (\(.expires))"' 2>/dev/null)"
        if [ -z "$expiring" ]; then
          ok "no device key expires within ${KEY_WARN_DAYS} days"
        else
          warn "device key(s) expiring within ${KEY_WARN_DAYS} days: $(echo "$expiring" | paste -sd, -)"
        fi

        # Tagged devices (servers) not seen recently.
        stale="$(printf '%s' "$devices" | jq -r --argjson hours "$OFFLINE_HOURS" '
          .devices[]
          | select((.tags // []) | length > 0)
          | select((.lastSeen // "") != "")
          | (.lastSeen | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) as $t
          | select(now - $t > ($hours * 3600))
          | "\(.hostname) (last seen \(.lastSeen))"' 2>/dev/null)"
        if [ -z "$stale" ]; then
          ok "every tagged device was seen within ${OFFLINE_HOURS} hours"
        else
          warn "tagged device(s) offline: $(echo "$stale" | paste -sd, -)"
        fi

        # Clients with an update waiting.
        outdated="$(printf '%s' "$devices" | jq -r '
          .devices[] | select(.updateAvailable == true) | "\(.hostname) (\(.clientVersion))"' 2>/dev/null)"
        if [ -z "$outdated" ]; then
          ok "no device has a client update waiting"
        else
          warn "client update available on: $(echo "$outdated" | paste -sd, -)"
        fi
      fi
    fi
  fi
else
  skip "API checks (TS_OAUTH_CLIENT_ID and TS_OAUTH_CLIENT_SECRET not set)"
fi

# --- 9. Your own check goes here (Week 14, Part E) --------------------------
# Add one check from the list you made in the midterm. Follow the pattern:
# test something, then call ok, warn, or fail with a message a tired person
# could act on.

case "$worst" in
  0) echo "RESULT all checks passed" ;;
  1) echo "RESULT warnings present" ;;
  2) echo "RESULT failures present" ;;
esac
exit "$worst"
