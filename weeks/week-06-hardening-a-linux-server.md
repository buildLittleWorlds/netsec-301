# Week 6: Hardening a Linux server

**Time:** about 9 hours (2 reading and video, 5.5 lab, 1.5 writing)
**Devices:** Hostinger VPS, then the Raspberry Pi; MacBook as the admin workstation and the outside scanner; HP laptop as the scanner inside your home network

Your VPS has a public address, and anything listening on it is being probed by automated scanners right now. This week you find out what is listening, reduce it to nothing, and move all administration onto the tailnet. It is the first lab where a mistake can cut you off, so half the work is preparation: a snapshot, a tested emergency entrance, and the habit of testing from a second session before closing the first.

## You will learn to

- List the services listening on a Linux host and say which addresses each is bound to.
- Manage and inspect services with `systemctl` and read their logs with `journalctl`.
- Explain attack surface and reduce it.
- Configure a default-deny host firewall with `ufw` and explain its relation to `nftables` and `iptables`.
- Harden `sshd` without breaking your provider's emergency console.
- Verify a firewall from the outside with a port scan.
- Explain why Docker-published ports bypass `ufw`.

## Concepts

**Attack surface** is everything an attacker can reach: every open port and the software behind it. You cannot be attacked through a port that does not answer. The most reliable hardening step is to reduce what listens publicly, and only then to harden what remains.

**Listening and binding.** A service listens on an address and a port. Bound to `0.0.0.0`, it answers on every interface, including the public one. Bound to `127.0.0.1`, it answers only programs on the same machine. Bound to the Tailscale address, it answers only the tailnet. `ss -tulpn` shows which is the case.

**Host firewalls.** The Linux kernel filters packets with netfilter. `nftables` is its current rule language and `iptables` the older one. `ufw` is a front end that writes those rules for you from short commands. A sound baseline is to deny all incoming traffic, allow all outgoing, and then add the few exceptions you need. Because the firewall is stateful, replies to connections the server itself starts are allowed back in.

**Defense in depth.** After this lab the VPS is protected at three layers: the tailnet policy from Week 5 decides which tailnet devices may connect; `ufw` decides which interfaces and ports accept traffic at all; and `sshd`'s configuration decides how a login may happen. Each layer covers mistakes in the others.

**Out-of-band access.** When you lock a remote machine down, you need a way in that does not depend on what you are changing. On Hostinger the Web Console plays that role, with a catch you found in Week 0: it is an SSH login as root from the internal address `169.254.0.1`, using a temporary key. Your firewall and `sshd` settings must keep permitting exactly that, or the emergency entrance is locked too.

## Readings and videos (about 2 hours)

| Item | Time | Why |
| --- | --- | --- |
| Tailscale docs, [Secure an Ubuntu server with UFW](https://tailscale.com/docs/how-to/secure-ubuntu-server-with-ufw) | 20 min | The vendor's version of this lab; note where ours differs and why |
| Tailscale, [Stop opening ports](https://www.youtube.com/watch?v=Evz_3YG0zIQ) | 15 min | The argument for closing everything |
| Ubuntu Server docs, [Firewall](https://documentation.ubuntu.com/server/how-to/security/firewalls/) | 20 min | `ufw` from the distribution's own documentation |
| William Shotts, [The Linux Command Line](https://linuxcommand.org/tlcl.php), chapter 10 (Processes) | 25 min | Processes and services |
| Hostinger, [How to back up or restore a VPS](https://www.hostinger.com/support/1583232-how-to-back-up-or-restore-a-vps-server/) | 5 min | Snapshots: one at a time, kept one day |
| Docker docs, [Packet filtering and firewalls](https://docs.docker.com/engine/network/packet-filtering-firewalls/), the section on `ufw` | 15 min | Why Part F happens |
| Tailscale docs, [What firewall ports should I open?](https://tailscale.com/docs/reference/faq/firewall-ports) (review) | 10 min | Why UDP 41641 gets a rule |

## Core lab: close every public door on the VPS

> **Recovery box.** Read this twice.
>
> 1. **Take a Hostinger snapshot today**, before Part C (hPanel, VPS, Backups & Monitoring, Snapshots & Backups). Only one snapshot is kept and it expires after a day, so take it the day you do the lab.
> 2. **Test the Web Console now** and leave its tab open through the whole lab.
> 3. **Keep one SSH session open at all times.** Test every change from a new terminal before closing the old one.
> 4. If you are cut off: use the Web Console and run `sudo ufw disable`. If the Web Console is cut off too, restore the snapshot.
> 5. Hostinger also offers a firewall in hPanel. This lab assumes it is off or allows everything. Check, and do not configure both at once.
> 6. For Part G on the Pi, the way back in is its keyboard and monitor. Keep one SSH session open to its LAN address while you work.

### Part A. What is listening? (45 min)

SSH to the VPS over the tailnet (`ssh <user>@<vps-hostname>`).

```bash
sudo ss -tulpn
```

For each line, record the protocol, the local address and port, and the process. Sort them into three groups: bound to all interfaces (`0.0.0.0` or `[::]` or `*`), bound to localhost, and bound to a Tailscale address. Then look at one service more closely:

```bash
systemctl status ssh
systemctl list-units --type=service --state=running
journalctl -u ssh --since "24 hours ago" | grep -c "Failed password"
journalctl -u ssh --since "24 hours ago" | grep "Failed password" | tail -5
```

The last two commands show how many times strangers tried to log in to your server in the past day, and with which usernames. Record the count. If the count is zero, look for `Invalid user` or `Connection closed by authenticating user` instead.

### Part B. The view from outside (30 min)

On the MacBook, install `nmap` (`brew install nmap`) and scan **your own VPS's public address**. Scan nothing you do not own.

```bash
nmap -Pn --top-ports 1000 <vps-public-ip>
```

Record the open ports and compare them with the all-interfaces group from Part A. This is your "before" evidence.

### Part C. Harden `sshd` without breaking the console (45 min)

The Web Console logs in as root with a key, so root login by key must stay possible. Passwords, which are what the strangers in Part A were guessing, can go.

1. Confirm your own key login works (it has since Week 0) and that you can use `sudo`.
2. Create a settings file that is read before the others:

   ```bash
   sudo nano /etc/ssh/sshd_config.d/00-netsec301.conf
   ```

   ```
   PasswordAuthentication no
   KbdInteractiveAuthentication no
   PermitRootLogin prohibit-password
   ```

3. Check the syntax, see the effective settings, and reload:

   ```bash
   sudo sshd -t
   sudo sshd -T | grep -Ei 'passwordauthentication|permitrootlogin|kbdinteractive'
   sudo systemctl reload ssh
   ```

   If the effective values do not match your file, another file in `sshd_config.d` is being read first; `sshd` uses the first value it finds.
4. Test from a **new** terminal: `ssh <user>@<vps-hostname>` works. Test the Web Console: it still logs in. Try a password login and confirm it is refused:

   ```bash
   ssh -o PreferredAuthentications=password -o PubkeyAuthentication=no <user>@<vps-public-ip>
   ```

### Part D. Default-deny with `ufw` (75 min)

Add every rule first and enable last. A temporary rule keeps public SSH open until you have proved the other paths work.

```bash
sudo ufw status verbose                 # expect: inactive
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 169.254.0.1 to any port 22 proto tcp comment 'Hostinger Web Console'
sudo ufw allow in on tailscale0 comment 'tailnet'
sudo ufw allow 41641/udp comment 'Tailscale direct connections'
sudo ufw allow 22/tcp comment 'TEMPORARY public SSH'
sudo ufw enable
sudo ufw status numbered
```

Now test each path from somewhere new, leaving your current session open:

1. New terminal, over the tailnet: `ssh <user>@<vps-hostname>`. Must work.
2. Web Console: open a fresh one. Must work.
3. New terminal, public address: `ssh <user>@<vps-public-ip>`. Works for now, through the temporary rule.

Only if 1 and 2 both work, remove the temporary rule:

```bash
sudo ufw status numbered
sudo ufw delete allow 22/tcp            # or delete by its number: sudo ufw delete <n>
sudo ufw status verbose
```

Check that the rule for `169.254.0.1` is still listed and the plain `22/tcp` rule is gone.

Test again: tailnet SSH works, the Web Console works, and SSH to the public address now times out. If the Web Console fails at this point, re-add the temporary rule from your open session and investigate: run `echo $SSH_CLIENT` in a console session to see the address it really comes from, and adjust the rule.

Finally, confirm direct tailnet connections survived: from the MacBook, `tailscale ping <vps-hostname>` should still report a direct path.

### Part E. The view from outside, again (30 min)

1. Repeat the scan from Part B. Every port should now show as `filtered`. Save the output next to the first scan.
2. Scan the VPS's **Tailscale** address from the MacBook and compare: `nmap -Pn --top-ports 100 <vps-tailscale-ip>`. Port 22 is open there, as intended.
3. Tomorrow, repeat the `journalctl` count from Part A for the hours since the firewall went on. Record both numbers.
4. Turn on automatic security updates, and look at when Tailscale itself was last updated:

   ```bash
   sudo apt install -y unattended-upgrades
   sudo dpkg-reconfigure -plow unattended-upgrades
   tailscale version
   sudo tailscale set --auto-update
   ```

### Part F. The Docker exception (60 min)

`ufw` says incoming traffic is denied. Docker can make that untrue without telling you.

1. Install Docker on the VPS from Ubuntu's package and start a small web server published in the usual way:

   ```bash
   sudo apt install -y docker.io
   sudo docker run -d --name demo -p 8080:80 nginx:alpine
   sudo ufw status verbose
   ```

   `ufw` lists no rule for 8080.
2. From the MacBook: `curl -m 5 -I http://<vps-public-ip>:8080` and `nmap -Pn -p 8080 <vps-public-ip>`. The port is open to the internet. Docker writes its own packet-filter rules for published ports, and they are consulted before `ufw`'s.
3. Remove the container and publish it bound to localhost instead:

   ```bash
   sudo docker rm -f demo
   sudo docker run -d --name demo -p 127.0.0.1:8080:80 nginx:alpine
   sudo ss -tlpn | grep 8080
   ```

4. Repeat the outside tests: closed. On the VPS, `curl -I http://127.0.0.1:8080` still works. In Week 13 you will publish services like this one to the tailnet properly.
5. Clean up: `sudo docker rm -f demo`. Leave Docker installed.

The rule to take away: after starting any container, check from outside. A firewall's own status output does not tell you whether a port is reachable.

### Part G. Audit the Pi against the same baseline (40 min)

The Pi sits behind your home router, so the internet's scanners cannot reach it, but every device in your household can. It has no Web Console: its emergency entrance is SSH from the home LAN, plus its keyboard. Some of this lab may already be done on your Pi, by you or by whoever set it up. **Verify each item before you change anything, and fix only what is missing.** Repeating a step that is already in place can leave two settings files that disagree.

1. **Listening services.** Run `sudo ss -tulpn` and sort the lines into the same three groups as Part A.
2. **`sshd`.** Look for existing hardening files and the effective settings:

   ```bash
   ls /etc/ssh/sshd_config.d/
   sudo sshd -T | grep -Ei 'passwordauthentication|permitrootlogin|kbdinteractive'
   ```

   Password and keyboard-interactive logins should be `no`. Unlike the VPS, `PermitRootLogin no` is safe here, because no console logs in as root. If something is missing, add it to the hardening file that already exists rather than creating a second one, then check and reload as in Part C, step 3.
3. **`ufw`.** Run `sudo ufw status verbose`. The target is: deny incoming, allow outgoing, SSH allowed from your home LAN (the emergency entrance), and everything allowed in on `tailscale0` (Week 2). If `ufw` is inactive, build that rule set the way you did in Part D, adding every rule before `ufw enable`:

   ```bash
   sudo ufw default deny incoming
   sudo ufw default allow outgoing
   sudo ufw allow from <lan-cidr> to any port 22 proto tcp comment 'LAN SSH: emergency entrance'
   sudo ufw allow in on tailscale0 comment 'tailnet'
   ```

   Then test from new terminals: SSH to the Pi's LAN address from the MacBook at home, and SSH over the tailnet by name. Both must work.
4. **Updates.** Check that automatic security updates are running and turn on Tailscale's auto-update:

   ```bash
   systemctl is-active unattended-upgrades
   sudo tailscale set --auto-update
   ```

5. **The view from inside the house.** From the HP laptop on home Wi-Fi, scan the Pi's LAN address: `nmap -Pn --top-ports 1000 <pi-lan-ip>`. Only port 22 should be open. This is the view any compromised device in your household would have.
6. In your report, make a table of every item above with three columns: already in place, changed today, or not applicable. A server's history matters when you inherit it, and you will inherit servers.

## Stretch

- List the rules `ufw` actually generated with `sudo nft list ruleset | less`, find your tailscale0 rule, and find Docker's chains. Explain in three sentences how the two sets of rules relate.
- Install `fail2ban`, then explain why it now has almost nothing to do on the VPS. Would it do more on the Pi? Consider who can reach the Pi's SSH port.

## Writing

**Lab 6 report.** Include the listening-services table, both outside scans, the Pi audit table and its inside scan, the failed-login counts before and after, the final `ufw status verbose`, the effective `sshd` settings, and the Docker demonstration with your explanation. The recovery plan section matters most this week: list each test you ran and when.

**Journal entry 6** (200 words). Before this lab your server was fielding login attempts from strangers every day, and nothing had told you. What else in your digital life might be in that state? How would you find out?

## Self-check

1. A database is bound to `127.0.0.1:5432`. Who can connect to it?
2. Why were the rules added before `ufw enable` instead of after?
3. Why does `PermitRootLogin no` endanger your recovery plan on this provider?
4. Outgoing traffic is allowed and incoming is denied. How do replies to the server's own `apt update` requests get in?
5. `ufw status` shows no rule for port 8080, yet the port answers from the internet. Give the most likely cause and the fix.
