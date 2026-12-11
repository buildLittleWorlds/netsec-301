# pi-lab: current setup (as of 2026-12-04)

> Repository copy: the Pi's LAN address, login name, and host-key fingerprint are replaced with placeholders. The full notes stay with the instructor.

Hand this to any conversation that will work with the Raspberry Pi 4. It replaces the older notes in `pi-lab-ssh-from-mac.md`, which describe the setup before the move.

## Where it is and how to reach it

- **Location:** living room, wired by Ethernet straight into the home router. It is no longer cabled to the Windows PC (MXZ) and no longer uses Windows Internet Connection Sharing.
- **Address:** <pi-address> on the home network (192.168.1.0/24). The router hands it out automatically (DHCP) and has **not** reserved it, so it could change. If `ssh pi-lab` stops working, check this address first.
- **Router:** 192.168.1.1, an EXOS ("The Experience OS") box from Conxxus. The admin page opens in Safari (there's a self-signed certificate warning, which is expected). Chrome on the Mac can't reach it until Chrome is allowed under Privacy & Security, then Local Network. Admin login not yet sorted.
- **From the Mac:** `ssh pi-lab` logs straight in as `<pi-user>` with the Mac's ed25519 key. There's no longer a jump through MXZ.

Mac `~/.ssh/config` entry now reads:
```
Host pi-lab
  HostName <pi-address>
  User <pi-user>
  IdentityFile ~/.ssh/id_ed25519
  IdentitiesOnly yes
```
Check the Pi's host key fingerprint against the one recorded in your own notes on first connection.

## System

- Raspberry Pi 4 Model B, 8 GB, 128 GB microSD, hostname `pi-lab`, user `<pi-user>`.
- Ubuntu Server 24.04.5 LTS (arm64), fully updated on 2026-12-04, no reboot pending. Ubuntu offers an upgrade to 26.04.1. **Deliberately not taken yet.** 24.04 is supported to 2029. Upgrade later on purpose, after imaging the SD card.
- Healthy at the check: about 35 °C, 2–3% RAM, 2% disk used, clock synced (time zone CST), internet working.

## Network config on the Pi

- `/etc/netplan/60-lab-static.yaml` now only says `dhcp4: true` for eth0. The old fixed address 192.168.137.23 was removed. Backup of the old file: `~/60-lab-static.yaml.bak`.
- `/etc/netplan/50-cloud-init.yaml` still holds the Wi-Fi block from Raspberry Pi Imager. Wi-Fi (`wlan0`) is down and unused. Optional tidy-up: remove that block.

## Security state

- **Firewall (ufw): ON.** Incoming traffic is denied by default, outgoing allowed. The only opening is SSH (22/tcp) from the home network (192.168.1.0/24).
- **SSH: keys only.** `/etc/ssh/sshd_config.d/00-hardening.conf` sets `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `PermitRootLogin no`. Verified with `sshd -T`. Authorized keys: the Mac's and MXZ's.
- unattended-upgrades and AppArmor active. fail2ban not installed or running yet.
- No vulnerable services, Docker, Cowrie or Tailscale on it yet.

## Logs

Nothing is forwarded yet. `/etc/rsyslog.d/` holds only Ubuntu's defaults. The planned `logs` VM doesn't exist yet (since 2026-12-05 it is planned for the lab network, not MXZ). When it does, the Pi will need a forwarding rule pointing at it, plus a route the VM can actually be reached on from 192.168.1.x.

## Open decision: a practice target on the family network

The lab rule is that vulnerable machines never sit on the household network. Today the Pi is hardened and runs nothing vulnerable, so it's fine as it is. **Before putting any practice target (privesc box, vulnerable apps, Cowrie) on it**, Daniel needs to pick one of these:

1. Keep it hardened on the home network, and add nothing vulnerable until a separate lab network exists (recommended for now).
2. Build a separate lab network: a small dedicated router or switch (about $30–60) so the Pi gets its own subnet that can't reach family devices.
3. Use the EXOS router's guest or isolation features, if its wired ports support them (needs the router admin login).
4. Move it back to the MXZ cable in the office.

**Update 2026-12-09.** Option 2 was chosen on 2026-12-05, as an OPNsense VM with a lab VLAN behind the home router (not built yet). Also, because the course makes the Pi the tailnet's subnet router and exit node, the Pi itself stays a non-target for the whole course; practice targets go on VMs in the lab VLAN or a separate device. See `CONTEXT.md` and `appendices/lab-safety.md`, rule 7.

## Nice-to-haves still open

- Reserve <pi-address> for the Pi in the router (needs the router login).
- Install fail2ban.
- Image the SD card (`pi-lab-hardened.img`) now that it's in a clean, hardened state.
