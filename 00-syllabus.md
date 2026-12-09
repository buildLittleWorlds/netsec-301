# NETSEC 301: Applied Networking, Security, and IT Administration

**Credits:** 3 (15 weeks plus a pre-term Week 0)
**Workload:** about 9 hours a week, typically 2.5 hours of reading and video, 5 hours of lab work, and 1.5 hours of writing. Weeks with a memo shift an hour from lab to writing, and the capstone week runs to about 10.
**Prerequisites:** none beyond comfort installing software. Week 0 teaches the command line from the beginning.
**Platform:** Tailscale (free Personal plan) on six devices, with standard Linux, macOS, and Windows networking tools

Version 0.2, completed 2026-11-29. Links and plan limits were checked on that date.

## Course description

This course teaches computer networking, systems administration, and security by having you build and defend a small private network of your own devices. The network is a *tailnet*, created with Tailscale, a mesh VPN built on the WireGuard protocol. Tailscale makes the network quick to set up, which leaves time to take it apart: you will watch packets with `tcpdump`, trace name lookups with `dig`, read routing tables, write firewall rules, and break things on purpose so you can learn to diagnose them.

Tailscale is the subject matter, and it is also a case study. Each week pairs a Tailscale feature with the general idea underneath it (NAT traversal, DNS, routing, access control, TLS), and the readings include neutral sources so you can tell what is particular to one vendor and what is true of networks in general. Several weeks ask you to question the vendor: what you are trusting when you trust a company's coordination server, and what you would do if it failed.

The course also asks you to write. Each lab ends with a short write-up, and four memos ask you to explain a protocol, analyze an incident, or argue for a design. Writing about a system clearly is part of administering it.

## Learning outcomes

By the end of the course you will be able to:

1. Explain how data moves across a network in terms of layers, addresses, and routes, and show it with packet captures and routing tables from your own devices.
2. Diagnose connectivity failures using a layered method, from interface to application, with standard tools on Linux, macOS, and Windows.
3. Explain how NAT and firewalls block direct connections and how hole-punching and relays work around them.
4. Harden a public Linux server so it exposes no services to the internet while remaining manageable, and plan a recovery path before every risky change.
5. Write, version, and test access-control policy as code, applying least privilege and default-deny.
6. Publish private services over HTTPS and explain the trust model of TLS certificates.
7. Automate checks of network health with a script that uses an API and runs on a schedule.
8. Write clear technical explanations, incident analyses, and design arguments for both technical and non-technical readers.

## Your lab kit

| Device | Role in the course |
| --- | --- |
| MacBook Pro (macOS) | Main admin workstation |
| HP laptop (Ubuntu Desktop) | Linux workstation and packet-analysis box |
| Windows desktop "MXZ" | Windows administration and remote-desktop host |
| Raspberry Pi 4 | Always-on home gateway: subnet router, exit node, small services |
| Hostinger VPS (Ubuntu Server) | Public cloud server to harden; cloud exit node and app connector |
| iPhone | Test device on an untrusted network (cellular) |

You also need a free Tailscale account, a GitHub account, and a password manager. Nothing else costs money.

**Before Week 1, check two facts.** If the Windows desktop runs Windows 10 or 11 Home, it cannot host Remote Desktop (RDP); Week 12 will use RustDesk instead. If no cable reaches from your home router to the Raspberry Pi, put the Pi on your home Wi-Fi; Week 0 shows how.

## Weekly rhythm

Each week's module file lists, in order: what you will learn, the readings and videos with time estimates, the core lab, an optional stretch task, the writing prompt, and a short self-check. Do the readings before the lab. Every lab that can cut you off from a device opens with a **recovery box**; read it and confirm your recovery path works before you start.

## Schedule

| Week | Topic | Core lab | Writing due |
| --- | --- | --- | --- |
| 0 | The command line and lab safety | Terminal basics on three OSes; connect the Pi to the home router and back it up; test the Hostinger Web Console | Journal entry 0 |
| 1 | Networks you already have: layers, IP, CIDR | Baseline every device; build a three-device tailnet; turn on device approval | Lab 1 report |
| 2 | Cryptography and WireGuard | Join the remaining three devices; inspect keys and expiry; measure tunnel overhead | Lab 2 report |
| 3 | NAT, firewalls, and relays | Compare `netcheck` on three networks; watch a DERP-to-direct upgrade; capture WireGuard on the VPS | Lab 3 report; Memo 1 |
| 4 | DNS | Trace resolver chains; query MagicDNS; set a filtering global resolver | Lab 4 report |
| 5 | Policy as code I: tags, Git, audit logs | Put the policy file in Git; tag the servers; write first policy tests; read the audit log | Lab 5 report |
| 6 | Hardening a Linux server | Snapshot; inventory listening services; default-deny `ufw`; close public SSH safely; audit the Pi against the same baseline | Lab 6 report |
| 7 | Identity and Tailscale SSH | Tailscale SSH with check mode; SSH policy tests | Lab 7 report; Memo 2 (Tailworm incident) |
| 8 | Routing and subnet routers | Trace paths into the home LAN from outside; advertise it through the Pi; measure what depends on the Pi | Lab 8 report |
| 9 | Midterm practical | Topology diagram; three break-and-diagnose drills | Midterm report |
| 10 | Egress: exit nodes, MTU, app connectors | Compare two exit nodes; find the path MTU; route one domain through the VPS | Lab 10 report |
| 11 | Policy as code II: grants and segmentation | Remove allow-all; grant by role; add deny tests; add a peer relay | Lab 11 report |
| 12 | Windows administration and remote desktop | Scope Defender firewall rules; unattended mode; RustDesk and RDP over the tailnet | Lab 12 report; capstone proposal |
| 13 | TLS and private services | HTTPS certificates; `tailscale serve`; one Tailscale Service from a container | Lab 13 report; Memo 3 (Funnel risk) |
| 14 | Automation and observability | Health-check script on a timer; client metrics | Lab 14 report |
| 15 | Capstone: trust and recovery | Final architecture; disaster-recovery drill; optional Tailnet Lock | Capstone report; Memo 4 (reflection) |

## Assessment

| Component | Weight | Notes |
| --- | --- | --- |
| Lab reports (14) | 35% | Lowest one dropped. Graded with the lab rubric. |
| Lab journal and memos | 20% | Weekly journal entries (5%) and four memos (15%). |
| Midterm practical | 15% | Week 9. Diagram, drills, written analysis. |
| Capstone | 30% | Proposal (5%, Week 12), disaster-recovery drill (10%), final report and architecture (15%). |

Rubrics are in `appendices/rubrics.md`. Lab reports use the template in `appendices/lab-report-template.md`.

A lab that fails can still earn full marks. What is graded is whether you planned the recovery, gathered evidence, reasoned about the cause, and documented what happened. A report that says "the subnet route never worked, and here is how I narrowed it down" is better work than one that says "it worked" with no evidence.

## The lab notebook

Keep all lab work in a private Git repository named `netsec301-lab-notebook`. Commit your policy file, configuration files, scripts, and lab reports. Never commit secrets: auth keys, OAuth client secrets, passwords, or Tailnet Lock disablement secrets. Week 0 sets up a `.gitignore` that excludes the common cases, and Week 5 shows how GitHub secret scanning catches Tailscale keys.

## Rules for working safely and ethically

1. **Scan and capture only what you own.** `nmap`, `tcpdump`, and Wireshark are used here only against your own devices and your own VPS. Scanning other people's systems can violate law and your hosting provider's terms.
2. **Plan recovery before risky changes.** Before any lab that touches SSH, firewalls, routing, DNS, or Tailnet Lock, write down how you would get back in, and test that path. The details are in `appendices/lab-safety.md`.
3. **Change one thing at a time** and test after each change, keeping the previous working configuration in Git.
4. **Keep secrets out of chat tools, screenshots, and commits.**
5. **Keep exit nodes away from institutional sign-ins.** Clear any exit node before signing in to university accounts, and do lab work with personal accounts. The reason is in the case note in `appendices/lab-safety.md`.

**For instructors.** Tell your campus IT department before the term starts that students will run Tailscale and exit nodes, including exit nodes on cloud servers in other regions. Sign-ins from unexpected locations can then be recognized rather than treated as account compromise, and IT can say whether any campus policy applies.

## Using AI assistants

You may use AI assistants to explain error messages, commands, and concepts. Two rules apply. First, read and understand every command before you run it, especially anything with `sudo`, `curl | sh`, firewall changes, or `dd`. Second, your lab reports and memos are your own writing; if an assistant helped you diagnose a problem, say so in the report and describe what you checked yourself.

## Core readings

All free.

- Tailscale documentation, https://tailscale.com/docs, and blog, https://tailscale.com/blog
- Tailscale YouTube channel, https://www.youtube.com/@Tailscale
- Larry Peterson and Bruce Davie, *Computer Networks: A Systems Approach*, https://book.systemsapproach.org/
- William Shotts, *The Linux Command Line*, https://linuxcommand.org/tlcl.php
- MIT, *The Missing Semester of Your CS Education*, https://missing.csail.mit.edu/
- Cloudflare Learning Center, https://www.cloudflare.com/learning/
- Jason Donenfeld, *WireGuard: Next Generation Kernel Network Tunnel*, https://www.wireguard.com/papers/wireguard.pdf
- NIST SP 800-207, *Zero Trust Architecture*, https://csrc.nist.gov/pubs/sp/800/207/final
- Jerome Saltzer and Michael Schroeder, *The Protection of Information in Computer Systems*, https://www.cs.virginia.edu/~evans/cs551/saltzer/
- Betsy Beyer et al., *Site Reliability Engineering*, https://sre.google/sre-book/table-of-contents/

## Course files

| Path | Contents |
| --- | --- |
| `00-syllabus.md` | This document |
| `weeks/` | One module per week, Week 0 to Week 15 |
| `appendices/` | Lab safety, the lab report template, rubrics, and the layered diagnostic method |
| `appendices/terminal-tooling.md` | Optional track: the Ghostty terminal from Week 0, and Rex (persistent sessions with built-in Tailscale) from Week 7 |
| `scripts/midterm-fault.sh` | Injects a hidden fault on the subnet router for the Week 9 drills |
| `scripts/whoami-server.py` | A small web server that shows request headers, for Week 13 |
| `scripts/tailnet-health.sh` | The health check you schedule and extend in Week 14 |
| `reference/tailscale-youtube-catalogue.md` | Every Tailscale video cited, with its verified ID |

Read each script before you run it. They are short and commented for that purpose.
