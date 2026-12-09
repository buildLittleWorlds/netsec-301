# Appendix B: Terminal tooling: Ghostty and Rex

This appendix adds an optional track to the course. It covers two terminal programs and says where each fits in the weekly modules. Ghostty is a terminal emulator you can adopt in Week 0. Rex is a newer program that keeps terminal sessions running on a server and lets several devices attach to them, with Tailscale built in. Rex is worth learning here for a second reason: it is a small, readable example of software that takes its users' identity from the network, which is what Weeks 5, 7, 13, and 15 are about.

Facts in this appendix were read from the Ghostty and Rex documentation, and from the Rex beta invitation email, on 2026-11-30. Rex is in invite-only testing and changes quickly, so check its docs before each step. Rex for Mac is installed on the MacBook as of that date, with Full Disk Access granted; stage 0 below starts from there. None of the steps in this appendix has been run on the course kit yet.

## The two tools

| | Ghostty | Rex |
| --- | --- | --- |
| What it is | A terminal emulator: the window your shell runs in | A terminal plus a multiplexer: a background server owns your sessions, and apps attach to it |
| Who makes it | An open-source project, run as a nonprofit | Superlogical, a company; closed source, built on Ghostty's open terminal core |
| Maturity | Stable | Invite-only preview; downloads and install commands appear after signing in with Discord |
| Runs on | macOS (official), Linux (distribution packages) | App: macOS and iOS (App Store), with Windows for testers who enroll on Discord. Server: Linux (x86-64 and ARM64), FreeBSD, Windows; the Mac and Windows apps each run a server of their own |
| Sessions survive closing the window | No | Yes |
| Tailscale | None | Built in: the server can join your tailnet as a device of its own |

**Recommendation.** Use Ghostty from Week 0 on the MacBook and the HP laptop. Treat Rex as an optional track: audit the Mac install now (stage 0), then add machines after Week 7 and grow in three more stages. Do not make Rex a dependency of any lab, and never count it as a recovery path: it reaches a machine through SSH or the tailnet, so it fails when they do.

For the version of this course taught to students, Ghostty can be required. Rex cannot yet, because it needs an invitation and a Discord account, and its commands are still changing.

## Ghostty (Week 0 add-on, about 45 minutes)

**What it teaches.** The difference between a terminal and a shell; configuration as a text file kept in Git; and `TERM` and terminfo, the mechanism by which a program on a remote machine learns what your terminal can do.

1. Install. On the MacBook: `brew install --cask ghostty`. On the HP laptop, Ubuntu 26.04 and later carry it (`sudo apt install ghostty`); on older releases the docs list a Snap (`sudo snap install ghostty --classic`), maintained outside the project. Read the docs' note on community packages and decide.
2. Run it with no configuration first. Then look at what can be set: `ghostty +show-config --default --docs | less` and `ghostty +list-themes`.
3. Create the configuration file at `~/.config/ghostty/config.ghostty` (plain `config` on versions before 1.2.3). The format is `key = value`, one per line. Start small:

   ```
   theme = light:<a light theme>,dark:<a dark theme>
   font-size = 14
   shell-integration-features = ssh-env,ssh-terminfo
   ```

4. Keep the file in your lab notebook. Move it to `dotfiles/ghostty/config.ghostty` in the repository and link it back: `ln -s ~/netsec301/dotfiles/ghostty/config.ghostty ~/.config/ghostty/config.ghostty`. Commit. Your terminal's behavior is now versioned like your policy file will be.
5. **A diagnosis exercise, once you can SSH to the VPS and the Pi.** Ghostty sets `TERM=xterm-ghostty`. A remote machine that has no terminfo entry for that name cannot drive your screen properly. Turn the SSH features off for a moment (comment out the third line and open a new window), then:

   ```bash
   echo $TERM
   ssh <user>@<pi-hostname>
   echo $TERM; infocmp xterm-ghostty | head -3; nano /tmp/x
   ```

   Record the error, if there is one; newer systems already ship the entry. Then fix it in each of the three ways the docs give, and say what each changes and where: copy the entry over (`infocmp -x xterm-ghostty | ssh <user>@<pi-hostname> -- tic -x -`), let Ghostty's shell integration do it (restore the config line), or tell SSH to announce a plainer terminal (`SetEnv TERM=xterm-256color` for that host in `~/.ssh/config`). Try `sudo nano` on the remote machine as well and explain any difference.

## Rex

### What it is, in this course's terms

A Rex server is a process that owns shells. A client (the Mac app, the iPhone app, or the `rex` command) connects to a server and shows its sessions. Close the client and the programs keep running.

The part that matters for this course is in Rex's own documentation: "A connection to a server can do anything that server can," including starting programs as its account. Rex has no passwords or keys of its own yet. It decides who you are from how you connected:

| Transport | How Rex knows who you are | What listens on the network |
| --- | --- | --- |
| SSH (`ssh://user@host`) | Your SSH login | Nothing new; only `sshd` |
| Built-in Tailscale (`--tailscale`) | The Tailscale user or tag of the calling device | A new tailnet device, served over HTTPS |
| Tailscale Serve or a tailnet address | The machine's own Tailscale reports the caller | A socket behind Serve, or a port on the tailnet address |
| Plain HTTP (`--allow-anonymous`) | It does not | A TCP port; every caller has full access |

Each row is a decision you have already studied: Week 7 (identity from SSH and from the tailnet), Week 13 (a proxy telling a backend who is asking), Week 6 (what listens, and on which address).

### Before you install it

1. You need an invitation, and the downloads and install commands are shown only after signing in with Discord. The invitation link is personal and the email asks testers not to share access, so keep it out of the lab notebook and out of anything students will see.
2. The Linux install is a script piped to a shell. Do what Week 1 taught: download it, read it, and run it with `--dry-run` first.
3. Read Rex's [Privacy & Telemetry](https://www.superlogical.com/rex/docs/reference/privacy) page. It lists every outbound connection Rex makes. That is a testable claim, and stage 1 has you test it.
4. Rex can install a skill that lets AI coding agents drive your terminals (`rex skill setup`). Leave it off on the course machines until after the midterm, whose drills forbid AI diagnosis, and think about what an agent with that skill could reach.
5. The invitation also offers a "Community MCP" server that gives an AI coding agent the Rex docs, changelog, and Discord discussions. It is useful for looking things up. Discord posts are written by strangers, so an agent that reads them should treat them as text to weigh and never as steps to run. The midterm rule applies to it too.

### What the vendor says about exposure

The invitation email is direct: Superlogical does "not currently recommend hosting the Rex server publicly, on any public endpoint, or without the use of Tailscale," and says the default install accepts local connections only. Read that beside the transport table above. Three of the four rows are consistent with it. SSH adds no listener, and the two Tailscale rows keep the server on the tailnet. The plain HTTP row is the one the warning is about. On the VPS, which has a public address, never use `--allow-anonymous` or any listener on the public interface, and keep the Week 6 outside scan as your proof.

The email and the docs differ in emphasis: the email says to expose the server only through the built-in Tailscale integration, and the docs recommend SSH for reaching a remote server. They do not conflict, because SSH exposes nothing new. If you want to follow the email to the letter, skip to stage 2 for the MacBook and use SSH only for the VPS and the Pi.

### Stage 0, now: audit what the Mac install changed (about 30 minutes)

Rex for Mac is installed and has Full Disk Access. Before using it for coursework, find out what that means on this machine. This fits Week 0 or Week 1.

1. **What is Full Disk Access?** macOS keeps some folders closed even to programs running as you: Mail, Messages, Safari data, Time Machine backups, other apps' containers. Full Disk Access removes that barrier for one app, and for every program that app starts. In a terminal, that means every command you type and every script or agent you run inside it. Open **System Settings**, **Privacy & Security**, **Full Disk Access** and record which apps are on the list.
2. **See the difference.** Run `ls ~/Library/Mail ~/Library/Safari` in Rex, then in a terminal that is not on the list. One should print "Operation not permitted". If both succeed, both terminals have the grant; note that.
3. **Check "local connections only".** With Rex running:

   ```bash
   sudo lsof -nP -iTCP -sTCP:LISTEN | grep -i rex
   rex version
   rex whoami
   rex client ls
   ```

   An empty first result means no TCP listener, which is what the email and the docs claim. Record the output as your baseline. You will run the same commands again after stage 2.
4. **Decide, and write the decision down.** Terminals are often given Full Disk Access so that tools like `find` and backup scripts do not stop on protected folders. The cost appears in stage 2: once the Mac's Rex server is on the tailnet, a device that can attach gets a shell with the same reach. The Rex docs put it as "A connection to a server can do anything that server can." For this course you do not need the grant. A reasonable choice is to switch it off now (the same settings pane, one toggle, then restart Rex), work without it, and turn it back on only when a specific command fails for that reason. If you keep it, say why in your notes, and count it in the stage 2 threat note.
5. **Compare with the Privacy page** (item 3 above) from the Mac side as well: `sudo lsof -nP -i | grep -i rex` shows the app's open connections. Which of them does the page list?

### Stage 1, after Week 7: persistent sessions over SSH (about 90 minutes)

This is the transport Rex's docs recommend for remote servers, and it adds no listener anywhere. The Mac app already runs its own server; in this stage you add servers on the VPS and the Pi and reach them from the Mac.

1. On the VPS, record `sudo ss -tlpn` and install the Rex server using the Linux installation guide linked from your invitation (you need to be signed in with Discord to see the commands). Then, as your ordinary user:

   ```bash
   rex server install        # personal server, started at boot; no sudo
   loginctl enable-linger    # so logging out does not end your sessions
   sudo ss -tlpn             # compare with the first listing
   ```

   The docs say every mode listens only on Unix sockets by default. Confirm it, and repeat the Week 6 outside scan.
2. On the MacBook, where the app is already installed:

   ```bash
   cp ~/.ssh/config ~/.ssh/config.before-rex    # the next command edits this file
   rex terminfo setup
   ssh <user>@<vps-hostname> rex version
   rex hosts add vps ssh://<user>@<vps-hostname>
   rex -S vps ls
   ```

   Read what `rex terminfo setup` added to `~/.ssh/config`, and compare its approach with the three Ghostty fixes above. Add the same host in the app with **Add Remote Host**.
3. Test the claim that sessions persist. Start something long in a Rex session on the VPS (`ping 1.1.1.1` will do), quit the Mac app, put the MacBook to sleep for a minute, and reattach.
4. Find its limit. With the session attached, break the path under it: `sudo tailscale down` on the MacBook for thirty seconds, then `up`. The program on the VPS kept running, and you could not see it. In your notes, say why this makes Rex useful for long jobs and useless as a recovery path. The recovery boxes in Weeks 6 to 15 stand unchanged.
5. Check the privacy page against evidence. On the VPS, with a session idle: `sudo ss -tupn | grep rex` and a two-minute `sudo tcpdump -n -i <vps-public-interface> not port 22 and not udp port 41641`. Does anything leave that the page does not list?
6. Repeat on the Pi (ARM64 is supported). From now on, run the long steps of later labs, such as upgrades, timed transfers, and `journalctl -f` on the health check, inside a Rex session.
7. Compare three ways to reach a service bound to `127.0.0.1` on the VPS, once you have one (Week 6, Part F): `ssh -L`, `rex forward new -L 8080:127.0.0.1:8080`, and, in Week 13, `tailscale serve`. For each: who can reach the service, and what decided that?

### Stage 2, after Week 13: Rex as its own tailnet device, and the iPhone (about 90 minutes)

Here the MacBook's Rex server joins the tailnet itself, using Tailscale's library inside the program. Week 15's stretch task on `tsnet` describes that technique; this is a working example of it. Do this stage only after Weeks 11 and 13, because it depends on your policy and on HTTPS certificates.

> **Before you start.** This makes your MacBook a machine that another device can run commands on, as you. A device that can connect needs nothing else. If Rex still has Full Disk Access (stage 0), those commands can also read your mail, messages, and browser data. Decide whether you want that, and for which devices.

1. In Rex for Mac, open **Settings**, **Server**, sign in to Tailscale, and choose the device name with care: the server obtains an HTTPS certificate, so the name goes into the public Certificate Transparency logs (Week 13).
2. Predict what happens next, then look. With device approval on, the new device should wait in the admin console. Approve it and record: its name, its owner, its key expiry, and whether Tailscale on the Mac itself needed to be running.
3. Your Week 11 policy lets the iPhone start no connections to your devices, so pairing fails. Make the exception explicit. Add the new device to `hosts` (for example `rex-mac`), then:

   ```json
   // The phone may attach to Rex sessions on the MacBook.
   {"src": ["iphone"], "dst": ["rex-mac"], "ip": ["tcp:443"]},
   ```

   ```json
   {"src": "iphone", "accept": ["rex-mac:443"]},
   {"src": "winbox", "deny": ["rex-mac:443"]},
   {"src": "tag:vps", "deny": ["rex-mac:443"]},
   ```

   Save and commit.
4. Pair the iPhone: **Pair Device** in the Mac app, or `rex server tailscale pair`, shows a QR code. The docs say it holds only the address, not a credential. Explain in your notes what, then, lets the phone in.
5. Inspect. On the MacBook: repeat the stage 0 listener check and compare it with your baseline, then `rex whoami` and `rex client ls`; the `principal` column shows who each client is. From the HP laptop, `curl -sI -m 5 https://<rex-device-name>.<tailnet-name>.ts.net` should time out. Rex would have let the HP laptop in, since by default it admits the Tailscale user who owns the server, and that is you on every device. Only your policy tells your devices apart.
6. Write a short threat note. What does an unlocked, stolen iPhone give its holder now? Which control would you use first: removing the phone from the tailnet, deleting the grant, or turning Rex's Tailscale off? Time yourself doing one of them.
7. If you enable Tailnet Lock in Week 15, the Rex device is one more key that needs signing. Note it in your runbook.

### Stage 3, with Week 15: read the multi-user design (about 45 minutes, reading only)

Rex's Linux login server maps tailnet identities to operating-system accounts with a policy file. Read [Remote Access](https://www.superlogical.com/rex/docs/linux/remote-access) and [Login Server](https://www.superlogical.com/rex/docs/linux/login-server), and answer in your capstone reflection or journal:

1. The accounts file ships empty, "which lets nobody in by default." Which principle from Week 11's reading is that?
2. Compare `accounts.jsonc` with your Week 7 `ssh` rules. Both say which identity may act as which local user. Where does each file live, who can change it, and where would each change be logged?
3. The docs warn that the Serve socket must be given as `tailnet-serve://` and never `unix://`: with the wrong form the server starts without error and "treats every tailnet caller as the account that runs tailscaled, usually root." Explain the failure using Week 13: what information is lost, and why can the server not notice?
4. A tagged device never matches a person's login in the accounts file. Connect that to what tagging did in Week 5.
5. Rex is closed source and young, and you are granting it the ability to run commands as you. Apply the Week 7 question about replacing OpenSSH with a newer implementation: what are you trading, and what would change your mind?

## Where this track touches the weeks

| Week | Addition |
| --- | --- |
| 0 | Install Ghostty; put its configuration in the notebook. Rex stage 0: audit the Mac install |
| 2 or 3 | The `TERM` and terminfo exercise, once SSH to the Pi and VPS works |
| 7 | Rex stage 1. Do it after the core lab, since enabling Tailscale SSH interrupts existing sessions |
| 9 | Midterm drills: Rex sessions are allowed; the agent skill is not |
| 12 | Optional: Rex server on Windows (the Windows app needs enrollment on Discord; the server does not). Its docs describe a firewall prompt that silently blocks the port if cancelled, which is a good Part C comparison |
| 13 | Rex stage 2; compare `rex forward` with `tailscale serve` |
| 15 | Rex stage 3; add the Rex device to the final audit, the diagram, and the recovery runbook |

## Sources

- Ghostty documentation: https://ghostty.org/docs (installation, configuration, terminfo, SSH, shell integration)
- Rex documentation: https://www.superlogical.com/rex/docs (installation, server modes, remote access, login server, privacy, CLI reference). Appending `.md` to a docs URL returns plain Markdown.
- Superlogical beta invitation email, received 2026-11-29: platform availability and the vendor's exposure warning. The email itself stays out of the repository.
- Flavio Copes, [A deep dive into Rex](https://flaviocopes.com/rex/) (2026-11-30): a hands-on review of the preview; a secondary source, written the day this appendix was.
