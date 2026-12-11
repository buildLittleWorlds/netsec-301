# Lab safety and recovery

Several labs change how you reach a device. Each such lab opens with a recovery box. This appendix collects the recovery paths in one place so you can check them before the term starts and again before each risky lab.

## The rules

1. **Know your way back in before you change anything,** and test it the same day.
2. **Keep the old session open.** When changing SSH or firewall settings, leave your current session connected and test the new configuration from a second terminal. Close the first only after the second works.
3. **One change at a time.** Commit the working configuration to Git before each change so you can revert in one step.
4. **Back up first.** Take a VPS snapshot and copy the Pi's configuration off the device before Weeks 6, 8, 9, 11, and 15.
5. **Run reauthentication at the device's own keyboard.** `tailscale up --force-reauth` and `tailscale logout` drop remote sessions until you sign in again on that machine.
6. **No deliberately vulnerable machine on the household network.** A practice target (a privilege-escalation box, a vulnerable web app, a honeypot such as Cowrie) belongs on a network that cannot reach family devices. The Pi as built in this course is hardened and runs nothing vulnerable, so it may stay on the home LAN. See "Where a practice target can live" below before adding any practice target to it.
7. **A gateway is never a target.** A device that is a subnet router or an exit node (the Pi from Weeks 8 and 10) never runs anything deliberately vulnerable. A subnet route leads straight into your home LAN, around any lab firewall, and an exit node sees all the traffic you send through it. Put practice targets on a separate device or VM.

## Recovery paths by device

| Device | If remote access fails | Test before |
| --- | --- | --- |
| Hostinger VPS | Hostinger **Web Console** (hPanel, VPS, Manage, Web Console). It is an SSH session from `169.254.0.1`, so the firewall must always allow `22/tcp` from that address. Last resort: restore the snapshot (one kept, expires after 1 day) or the weekly backup. | Weeks 0, 6, 7, 9, 10, 15 |
| Raspberry Pi | SSH to its LAN address from a device at home (the firewall allows SSH from the LAN for this reason). Then keyboard and monitor, or pull the SD card and edit files on another computer. If its address is not reserved on the router, check that it has not changed before assuming the Pi is down. | Weeks 0, 6, 8, 9, 15 |
| Windows desktop | Sit at it. | Week 12 |
| MacBook, HP laptop | Sit at them. | Never remote-only |
| iPhone | Remove and re-add the VPN profile in the Tailscale app. | Week 4 |
| The tailnet's policy | The admin console's policy editor always works from a browser, whatever the policy says. Keep the last good policy in Git. | Weeks 5, 7, 11, 13 |
| Tailnet Lock (optional, Week 15) | Disablement secrets, stored in a password manager and on paper. Tailnet Lock and device approval cannot both be on. **If the signing devices and all disablement secrets are lost, the tailnet cannot be recovered.** | Week 15 |

## Known hazards

- **The Web Console uses SSH.** A `ufw` rule set that allows only `tailscale0` also blocks the Web Console. Week 6 adds the `169.254.0.1` rule first.
- **Docker bypasses `ufw`.** A container published with `-p 8080:80` is reachable from the internet even when `ufw status` says incoming traffic is denied, because Docker writes its own firewall rules. Bind published ports to `127.0.0.1` (`-p 127.0.0.1:8080:80`) or use Tailscale Serve.
- **A global DNS override with a single resolver.** If the only DNS server for the tailnet is the Pi and the Pi goes offline, name resolution fails on every device. Always configure a second resolver.
- **HTTPS certificates publish names.** When a tailnet device obtains a certificate (Week 13), its full name is recorded permanently in public Certificate Transparency logs. Rename any device whose name you would not make public before enabling HTTPS.
- **Funnel is public.** `tailscale funnel` exposes a service to the whole internet, outside the tailnet policy. Week 13 runs it in the foreground for a few minutes and then removes the node attribute that permits it.
- **Secrets in scripts.** The Week 14 health check needs an OAuth client secret. Keep it in a file readable only by root, never in Git, and know how to revoke it.
- **Exit nodes and a `ufw` default of deny.** A default-deny host firewall also denies forwarded traffic. Week 10 shows how to check and what rule to add.
- **Static routes on the home router.** A wrong route can break the household's internet. Photograph the router's settings before changing them.
- **`dd` erases disks.** Confirm the disk number with `diskutil list` before and after inserting the card.

## Case note: institutional sign-in alerts

**What happened.** During the course build, the instructor's institutional account recorded sign-ins from unexpected locations, and the institution's IT department reset the password for suspicious activity, suggesting that VPN experiments might explain it. The cause has not been established. It could be a VPN or exit node, another service that changes your apparent location, or someone else trying the password.

**Why it matters for this course.** Identity providers judge a sign-in partly by the location of the public address it comes from. Ordinary tailnet traffic between your own devices does not change that address. An exit node does: while one is selected, every website, including your institution's sign-in page, sees the exit node's public address and guesses a location from it. A VPS exit node may appear to be in another state or country. Phone hotspots and services such as iCloud Private Relay also change the address a website sees.

**Rules.**

1. Clear any exit node before signing in to institutional accounts (email, the learning management system, HR, library databases): `tailscale set --exit-node=`, or **None** in the Tailscale menu or app.
2. Do lab work with personal accounts. Do not use your institutional identity as the tailnet's identity provider unless your IT department has agreed.
3. Protect institutional accounts with multi-factor authentication and a password used nowhere else.
4. If you are locked out, ask IT two questions: were the flagged entries successful sign-ins or failed attempts, and what public addresses did they come from? Compare those addresses with your exit nodes' public addresses (`curl https://ifconfig.me` on each) and with any VPN you used that day. Successful sign-ins from an address you cannot account for mean the password is known to someone else; change it and tell IT.

## Where a practice target can live

The Pi is on the household network. Before any practice target goes on it, or anywhere at home, there has to be a separate network for it. The usual choices:

1. **Keep the Pi hardened on the home network and add nothing vulnerable** until a separate lab network exists. This needs no purchase and no router access.
2. **Build a separate lab network.** A small dedicated router (about $30 to $60) gives targets their own subnet, provided that router's firewall is set to block traffic from the lab subnet to the home range. Without that rule, NAT alone stops only connections in the other direction. A larger version is a firewall VM such as OPNsense on a hypervisor, behind the home router, with a lab VLAN.
3. **Use the home router's guest or isolation features,** if its wired ports support them. This needs the router's admin login.
4. **Move the Pi back to a direct cable from the Windows desktop.** Connection sharing stops household devices from starting connections to the Pi, but the Pi can still reach them through the desktop's NAT, so the isolation runs in one direction only. The Pi also goes offline whenever the desktop sleeps.

*Instructor's choice (2026-12-05):* option 2, an OPNsense VM on a Proxmox host with a lab VLAN. It is not built yet, so option 1 applies until it is.

Whichever you choose, rule 7 still applies: the Pi is this course's subnet router and exit node, so practice targets go on a different device or VM, not on the Pi. A target reachable through the Pi's subnet route is reachable from the whole tailnet, subject only to the policy.
