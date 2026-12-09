# Context for anyone building on this course

This file holds what a collaborator (a person or another Claude project) would otherwise have to ask the instructor. Read it with `README.md` and `00-syllabus.md` before changing anything.

## What this is

NETSEC 301 is a 15-week, 3-credit course in networking, security, and IT administration, taught through Tailscale. The instructor is taking it first, on a six-device kit; a smaller-kit version for humanities students comes later. Nothing has been run end to end on real hardware yet, so the instructor's own pass is the first test, and fixes from that pass take priority over new material.

## The lab kit

MacBook Pro (admin workstation), HP laptop running Ubuntu, Windows desktop "MXZ", Raspberry Pi 4 ("pi-lab"), a Hostinger VPS, and an iPhone. The syllabus section "Your lab kit" gives each device's role.

**The instructor's pass (decided 2026-12-09).** The instructor takes this course before the offensive stages of a separate self-study security plan, which pause until the course is done. Two kit roles differ from the syllabus for this pass:

- **Windows desktop.** MXZ is being rebuilt as an offline, LAN-only machine with no Tailscale and Remote Desktop off, so it stays out of the tailnet. A Windows VM stands in as the course's "Windows desktop" in Weeks 2 to 15. Write Windows steps so they work on either a physical desktop or a VM.
- **The Pi** is the tailnet's gateway (subnet router, exit node, small services) for the whole course and is never a practice target while it holds that role. See "Lab network" below.

## The Pi as built (as of 2026-12-04)

- Ubuntu Server 24.04 LTS (not Raspberry Pi OS), hostname `pi-lab`. The upgrade to 26.04 is deliberately deferred until the SD card has been imaged.
- **Router-first:** wired by Ethernet straight to the family's home router and addressed by DHCP. The address is not yet reserved, and there is no admin login to the router yet. No Windows Internet Connection Sharing and no jump through MXZ; the course was rewritten on 2026-12-04 to match.
- `ufw` on: incoming denied by default, SSH allowed from the home LAN only.
- SSH is keys-only, with root login off. unattended-upgrades and AppArmor are active.
- **Not done yet:** fail2ban, Tailscale, log forwarding (the planned `logs` VM doesn't exist yet; it is now planned for the lab network below, not MXZ), router address reservation, and an image of the SD card.
- Details: `reference/pi-lab-current-setup.md` (LAN address, login name, and host-key fingerprint are placeholders in this repo).

Because the course has no-login fallbacks for the router (Weeks 0, 3, 8), labs should keep working even if router admin access never arrives.

## Lab network: nothing vulnerable on the family network

The Pi sits on the household network. The standing rule is that **no vulnerable practice target (privilege-escalation box, deliberately vulnerable apps, honeypots such as Cowrie) goes on the Pi or anywhere on the family network until a separate lab network exists**.

**Decided (2026-12-05):** the separate lab network will be an OPNsense VM on a Proxmox host, behind the home router, with its own lab VLAN that cannot reach the home range. It has not been built yet, so the rule above still holds, and labs must not assume the lab network exists.

**A gateway is never a target (added 2026-12-09).** In this course the Pi advertises the home LAN as a subnet route (Week 8) and serves as an exit node (Week 10). A device in either role is never a practice target, even after the lab network exists, because the subnet route leads around the lab firewall into the family LAN and an exit node sees all the traffic sent through it. Practice targets go on VMs in the lab VLAN or on a separate device. If the Pi ever changes to a target role, it leaves the tailnet first (`tailscale logout`, then remove it in the admin console) and is restored from its image. Details: `appendices/lab-safety.md`.

## Lab safety rule for institutional accounts

During the build, the instructor's institutional account was flagged for sign-ins from unexpected locations and its password was reset. The cause was never established; do not state one. The rules that came out of it, which every module must respect:

1. Turn off any exit node before signing in to institutional accounts (`tailscale set --exit-node=`).
2. Keep lab work on personal accounts; don't use an institutional identity for the tailnet.
3. Tell campus IT before students use Tailscale.

These appear in `appendices/lab-safety.md` (case note), the Week 10 caution, and syllabus rule 5.

## Facts already verified (don't re-check unless something looks wrong)

- Tailscale docs live under `tailscale.com/docs/...`; appending `.md` to a docs URL returns its Markdown source, and `tailscale.com/docs/llms.txt` lists every page.
- Video IDs and titles in `reference/tailscale-youtube-catalogue.md` were verified on 2026-11-29. Use them rather than searching again.
- Tailnet Lock and device approval are mutually exclusive. Using an exit node needs a grant to `autogroup:internet`.
- The Hostinger VPS Web Console is an SSH session from `169.254.0.1`, not out-of-band access. Any `ufw` lockdown on the VPS must allow 22/tcp from that address. VPS snapshots expire after one day, and one is kept.
- MXZ runs Windows Pro Education (checked 2026-12-07), so it could host RDP, but it is off the tailnet for the instructor's pass (see "The lab kit"). Students on Windows Home still need Week 12's RustDesk alternate.

## Writing style

Plain, direct prose in full sentences, written to the student as "you". Concrete commands with the expected output. No hype. Match the voice of the existing weeks.
