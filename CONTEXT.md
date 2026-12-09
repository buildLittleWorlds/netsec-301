# Context for anyone building on this course

This file holds what a collaborator (a person or another Claude project) would otherwise have to ask the instructor. Read it with `README.md` and `00-syllabus.md` before changing anything.

## What this is

NETSEC 301 is a 15-week, 3-credit course in networking, security, and IT administration, taught through Tailscale. The instructor is taking it first, on a six-device kit; a smaller-kit version for humanities students comes later. Nothing has been run end to end on real hardware yet, so the instructor's own pass is the first test, and fixes from that pass take priority over new material.

## The lab kit

MacBook Pro (admin workstation), HP laptop running Ubuntu, Windows desktop "MXZ", Raspberry Pi 4 ("pi-lab"), a Hostinger VPS, and an iPhone. The syllabus section "Your lab kit" gives each device's role.

## The Pi as built (as of 2026-12-04)

- Ubuntu Server 24.04 LTS (not Raspberry Pi OS), hostname `pi-lab`. The upgrade to 26.04 is deliberately deferred until the SD card has been imaged.
- **Router-first:** wired by Ethernet straight to the family's home router and addressed by DHCP. The address is not yet reserved, and there is no admin login to the router yet. No Windows Internet Connection Sharing and no jump through MXZ; the course was rewritten on 2026-12-04 to match.
- `ufw` on: incoming denied by default, SSH allowed from the home LAN only.
- SSH is keys-only, with root login off. unattended-upgrades and AppArmor are active.
- **Not done yet:** fail2ban, Tailscale, log forwarding (the planned `logs` VM on MXZ doesn't exist yet), router address reservation, and an image of the SD card.
- Details: `reference/pi-lab-current-setup.md` (LAN address, login name, and host-key fingerprint are placeholders in this repo).

Because the course has no-login fallbacks for the router (Weeks 0, 3, 8), labs should keep working even if router admin access never arrives.

## Open decision: nothing vulnerable on the family network

The Pi sits on the household network. The standing rule is that **no vulnerable practice target (privilege-escalation box, deliberately vulnerable apps, honeypots such as Cowrie) goes on the Pi or anywhere on the family network until a separate lab network exists**. The options (a small dedicated router or switch, router isolation features, or moving back to the MXZ cable) are listed in `reference/pi-lab-current-setup.md` and `appendices/lab-safety.md`. The choice is the instructor's; do not write labs that assume it has been made.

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
- Windows edition on MXZ is still unknown (Home can't host RDP); Week 12 carries a RustDesk alternate.

## Writing style

Plain, direct prose in full sentences, written to the student as "you". Concrete commands with the expected output. No hype. Match the voice of the existing weeks.
