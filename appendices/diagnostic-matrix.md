# Appendix A: Layered diagnostic method

When a connection fails, work up from the bottom. Stop at the first layer where the answer is "no"; the fault is there or below. Record each check in your lab report.

| Layer | Question | Standard tools | Tailscale tools |
| --- | --- | --- | --- |
| Interface | Is the interface up, and is the daemon running? | `ip link`, `ifconfig`, `Get-NetAdapter`; `systemctl status tailscaled` | `tailscale status` |
| Addressing and routing | Does the OS send this destination into the right interface? | `ip route get <ip>`, `route -n get <ip>`, `Find-NetRoute -RemoteIPAddress <ip>`; `ip route show table 52` | `tailscale ip`, `tailscale status` (subnet and exit-node routes) |
| Path | Can the two devices reach each other, and how: direct, peer relay, or DERP? Is UDP blocked? | `ping`, `traceroute`, `mtr`, `tcpdump -n udp port 41641` | `tailscale ping <peer>`, `tailscale netcheck` |
| Name resolution | Does the name resolve, and to the right address? | `dig`, `resolvectl query`, `scutil --dns`, `Resolve-DnsName` | `tailscale dns status`, `tailscale dns query <name>` |
| Ports and policy | Is the service listening on the right address, and do the host firewall and tailnet policy allow it? | `ss -tulpn`, `lsof -i`, `ufw status verbose`, `Get-NetFirewallRule`, `Test-NetConnection -Port` | Policy file `tests`; `tailscale get` (local preferences); `tailscale whois <ip>` |
| Application | Does the service answer correctly, with a valid certificate? | `curl -vI`, `openssl s_client -connect <host>:443` | `tailscale serve status`, `tailscale service list` |

Two habits make this method work. First, test from both ends: a failure from A to B with success from B to A points to a firewall or policy on one side. Second, change one thing at a time and re-test from the bottom.
