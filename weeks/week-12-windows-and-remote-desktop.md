# Week 12: Windows administration and remote desktop

**Time:** about 9 hours (2 reading and video, 4.5 lab, 2.5 writing; the capstone proposal is due)
**Devices:** Windows desktop; MacBook as the client; HP laptop and iPhone for testing

Most of this course has been about Linux servers. Most desks have Windows on them, and the commonest remote-access request anyone gets is "I need to reach my office PC." Remote desktop is also one of the commonest ways organizations are broken into, because the usual way of providing it is to expose a login screen to the internet. This week you administer the Windows desktop from PowerShell, give it a remote-desktop service that only your MacBook can reach over the tailnet, and prove from three vantage points that nobody else can. The capstone proposal is due at the end of the week.

## You will learn to

- Inspect interfaces, listening ports, services, and firewall rules on Windows with PowerShell.
- Explain Windows network profiles and how Defender Firewall rules are scoped.
- Restrict a service to the tailnet's address range with a firewall rule.
- Keep a Windows machine reachable when nobody is signed in, and say what that costs.
- Set up remote desktop over the tailnet with RDP or RustDesk and add the grant for it.
- Find a remote login in the Windows event log.

## Concepts

**The same ideas, different names.** Everything you did on the VPS in Week 6 has a Windows equivalent. `ss -tlpn` becomes `Get-NetTCPConnection -State Listen`. `systemctl` becomes `Get-Service`. `ufw` becomes Windows Defender Firewall, managed with the `NetSecurity` PowerShell cmdlets. `journalctl` becomes the event log and `Get-WinEvent`.

**Network profiles.** Windows labels each network Public, Private, or Domain and keeps a separate set of firewall rules for each. Inbound connections are blocked by default on all three unless a rule allows them. Many built-in rules allow a service on Private networks from any address, which on a home LAN means every device in the house.

**Scoping a rule.** A firewall rule can be limited by remote address. Tailscale addresses all fall inside `100.64.0.0/10`, a range reserved for carrier-grade NAT (Week 1). A rule that allows a port only from that range admits tailnet devices and refuses the LAN. The tailnet policy then decides which tailnet devices. This is the same layering as on the VPS: the host firewall says "tailnet only," and the policy says "this device only."

**Remote Desktop Protocol.** RDP is built into Windows Pro, Enterprise, and Education, and listens on port 3389. Windows Home can connect to other machines but cannot host a session. An RDP port open to the internet is found by scanners within hours and attacked with stolen and guessed passwords, which is why "never expose 3389" is standard advice. Over the tailnet the port is reachable only by devices your policy names.

**RustDesk.** RustDesk is an open-source remote-desktop program that runs on every edition of Windows. Normally it finds the other machine through a public rendezvous server. With "direct IP access" turned on it also listens on TCP port 21118, so a tailnet address is enough.

**Unattended mode.** On Windows the Tailscale client normally runs inside your login session and disconnects when you sign out. Unattended mode keeps it connected when nobody is signed in, including after a restart. The machine is then on the tailnet under your identity whether or not you are present, so its key expiry and its policy rules matter more.

## Readings and videos (about 2 hours)

| Item | Time | Why |
| --- | --- | --- |
| Cloudflare Learning Center, [What is the Remote Desktop Protocol?](https://www.cloudflare.com/learning/access-management/what-is-the-remote-desktop-protocol/) and [RDP security risks](https://www.cloudflare.com/learning/access-management/rdp-security-risks/) | 20 min | The protocol and why exposing it is dangerous |
| Tailscale, [How to install Tailscale on Windows and configure Remote Desktop](https://www.youtube.com/watch?v=dVCOY_Z-5bs) | 15 min | RDP over the tailnet |
| Tailscale, [Rustdesk and Tailscale is a remote desktop access dream team](https://www.youtube.com/watch?v=27apZcZrwks) | 15 min | The path for Windows Home |
| Tailscale docs, [Access remote desktops using Windows RDP](https://tailscale.com/docs/solutions/access-remote-desktops-using-windows-rdp) or [using RustDesk](https://tailscale.com/docs/solutions/access-remote-desktops-with-rustdesk), whichever you will use | 20 min | The procedure |
| Tailscale docs, [Keep Tailscale running when I'm not logged in](https://tailscale.com/docs/how-to/run-unattended) | 10 min | Unattended mode |
| Microsoft Learn, [Windows Firewall overview](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/) | 20 min | Profiles and rules from the vendor |
| Microsoft Learn, [`New-NetFirewallRule`](https://learn.microsoft.com/en-us/powershell/module/netsecurity/new-netfirewallrule): skim the parameters `-RemoteAddress`, `-Profile`, `-LocalPort` | 10 min | Reference for Part B |
| Tailscale docs, [Taildrop](https://tailscale.com/docs/features/taildrop) | 10 min | File transfer between your own devices |

## Core lab: a Windows machine only your MacBook can reach

> **Recovery box.**
>
> - You are sitting at the Windows desktop for Parts A to C, so nothing here can lock you out. Before Part D, confirm you can sign in at its own keyboard with your password.
> - Changing firewall rules can break file sharing or other things you rely on. Export the current rules first: `netsh advfirewall export C:\firewall-before-week12.wfw` from an administrator PowerShell. To restore, `netsh advfirewall import` the same file.
> - Commit the policy file before Part D.
> - If you use a Microsoft account to sign in to Windows, remote desktop needs that account's password, not your PIN. Check that you know it.

Open PowerShell as administrator for every part: right-click the Start button and choose **Terminal (Admin)**.

### Part A. Inventory (45 min)

1. Find out which edition you have, since it decides Part D:

   ```powershell
   (Get-ComputerInfo).OsName
   ```

2. Interfaces, addresses, and profiles:

   ```powershell
   Get-NetIPAddress -AddressFamily IPv4 | Format-Table InterfaceAlias,IPAddress,PrefixLength
   Get-NetConnectionProfile | Format-Table InterfaceAlias,NetworkCategory
   Get-NetRoute -AddressFamily IPv4 | Sort-Object RouteMetric | Select-Object -First 12
   ```

   Find the Tailscale interface and its `100.x` address. Note which category Windows gave each network.
3. What is listening:

   ```powershell
   Get-NetTCPConnection -State Listen |
     Sort-Object LocalPort |
     Format-Table LocalAddress,LocalPort,@{n='Process';e={(Get-Process -Id $_.OwningProcess).ProcessName}}
   ```

   Sort the list into the same three groups as Week 6: all interfaces, localhost, and a specific address. Windows listens on more ports out of the box than your VPS did. Pick two you do not recognize and find out what they are.
4. The firewall's defaults and the Tailscale service:

   ```powershell
   Get-NetFirewallProfile | Format-Table Name,Enabled,DefaultInboundAction,DefaultOutboundAction
   Get-Service Tailscale | Format-List Name,Status,StartType
   tailscale status
   ```

   `NotConfigured` for the inbound action means the built-in default, which is to block.
5. From the HP laptop on the home LAN, scan the desktop's LAN address: `nmap -Pn --top-ports 100 <windows-lan-ip>`. This is the "before" picture of what your household network can reach.

### Part B. Stay reachable (40 min)

1. Sign out of Windows (do not shut down). From the MacBook: `tailscale ping -c 3 <windows-hostname>`. Record the result, then sign back in.
2. Turn on unattended mode and confirm:

   ```powershell
   tailscale set --unattended=true
   tailscale get unattended
   ```

3. Sign out again and repeat the ping. Then restart the desktop, leave it at the sign-in screen, and ping once more.
4. A desktop that sleeps is unreachable whatever Tailscale does. Check and set the sleep timer while on mains power (0 means never):

   ```powershell
   powercfg /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE
   powercfg /change standby-timeout-ac 0
   ```

5. In the admin console, find the desktop's key expiry date. When that date passes, an unattended machine drops off the tailnet until someone signs in at its keyboard and reauthenticates. You have three options: leave expiry on and put the date in your calendar; disable expiry for this device; or tag the device as you did the servers. Choose one, write down what each would cost you, and act on your choice.

### Part C. Remote desktop, scoped to the tailnet (75 min)

Follow path 1 if Part A showed Pro, Enterprise, or Education. Follow path 2 for Home.

**Path 1: RDP.**

1. Turn it on: **Settings**, **System**, **Remote Desktop**, switch **On**. Leave "Require devices to use Network Level Authentication" ticked.
2. Turning it on enabled a group of firewall rules that admit any address on a Private network. Look at them, then restrict them to the tailnet's range:

   ```powershell
   Get-NetFirewallRule -DisplayGroup "Remote Desktop" |
     Format-Table DisplayName,Enabled,Profile
   Get-NetFirewallRule -DisplayGroup "Remote Desktop" |
     Set-NetFirewallRule -RemoteAddress 100.64.0.0/10
   Get-NetFirewallRule -DisplayGroup "Remote Desktop" |
     Get-NetFirewallAddressFilter | Format-Table RemoteAddress
   ```

3. Your remote-desktop port is 3389. On the MacBook, install Microsoft's free **Windows App** from the Mac App Store (it replaced "Microsoft Remote Desktop").

**Path 2: RustDesk.**

1. Install RustDesk from [rustdesk.com](https://rustdesk.com/) on the Windows desktop and on the MacBook. In the desktop's RustDesk settings, under **Security**, unlock the settings, enable **Direct IP access**, and set a long permanent password stored in your password manager.
2. Find the firewall rules the installer created and restrict them to the tailnet's range:

   ```powershell
   Get-NetFirewallRule -DisplayName "*RustDesk*" |
     Format-Table DisplayName,Enabled,Profile,Direction
   Get-NetFirewallRule -DisplayName "*RustDesk*" |
     Where-Object Direction -eq Inbound |
     Set-NetFirewallRule -RemoteAddress 100.64.0.0/10
   ```

3. Your remote-desktop port is 21118.
4. One thing the firewall rule does not cover. RustDesk also keeps an outgoing connection to its public rendezvous servers, and a connection arranged through them needs only the machine's ID and password. Look for it:

   ```powershell
   Get-NetTCPConnection -OwningProcess (Get-Process rustdesk | Select-Object -First 1).Id -ErrorAction SilentlyContinue |
     Where-Object State -eq Established |
     Format-Table RemoteAddress,RemotePort
   ```

   Decide what to do about it and defend the decision in your report. A strong permanent password is the minimum. People who want RustDesk to work over the tailnet only point its **ID server** setting at an address that does not answer, such as `127.0.0.1`; check RustDesk's documentation for where that setting lives in your version.

**Both paths.**

1. Add a grant and tests to the policy file, using your port in place of `<rd-port>`. RDP also uses UDP on the same port for smoother video; RustDesk needs only TCP.

   ```json
   // The MacBook may open a remote desktop on the Windows desktop.
   {"src": ["macbook"], "dst": ["winbox"], "ip": ["tcp:<rd-port>", "udp:<rd-port>"]},
   ```

   ```json
   {"src": "macbook", "accept": ["winbox:<rd-port>"]},
   {"src": "iphone", "deny": ["winbox:<rd-port>"]},
   {"src": "hp", "deny": ["winbox:<rd-port>"]},
   ```

   If you chose path 2, also change `winbox:3389` to `winbox:21118` in the Week 11 server tests. Save and commit.
2. Connect from the MacBook to `<windows-hostname>` (RDP) or to the desktop's Tailscale address (RustDesk). Then tether the MacBook to the iPhone's hotspot and connect again from outside your home.
3. Sign out of Windows, and connect once more. You are now using Part B.

### Part D. Three vantage points (40 min)

Check the remote-desktop port from three places and fill in the table. Use `nmap -Pn -p <rd-port> <address>` on the laptops.

| From | Target address | Result | Which layer decided |
| --- | --- | --- | --- |
| MacBook, over the tailnet | Windows Tailscale address | | |
| HP laptop, over the tailnet | Windows Tailscale address | | |
| HP laptop, on the home LAN | Windows LAN address | | |

Then run the full LAN scan from Part A again and compare with the "before" picture. Explain each row: one is allowed by both layers, one is stopped by the tailnet policy before it reaches Windows, and one is stopped by Defender Firewall. For the second row, prove it is the policy and not the firewall: both sources are inside `100.64.0.0/10`.

### Part E. The record, and moving a file (40 min)

1. Find your own remote logins in the event log. For RDP:

   ```powershell
   Get-WinEvent -LogName 'Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational' -MaxEvents 5 |
     Format-List TimeCreated,Message
   ```

   Each entry names the user and the source address. Whose address is it? For RustDesk, Windows records nothing comparable; find where RustDesk itself logs connections, and note the difference in what you could reconstruct after an incident.
2. Failed sign-ins are recorded in the Security log as event 4625:

   ```powershell
   Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625} -MaxEvents 5 -ErrorAction SilentlyContinue |
     Format-List TimeCreated,Message
   ```

   Make one on purpose with a wrong password and find it. Compare with what you saw in the VPS's SSH log in Week 6 before you closed it to the internet.
3. Send a file from the MacBook to the Windows desktop with Taildrop (the Share menu on macOS; the file arrives in Downloads). Then look for the Pi and the VPS in the Taildrop list. They are missing. Explain why from Week 5.
4. Commit this week's work: the policy file, the exported firewall rules' filename and date in your notes, and the commands you ran.

## Stretch

- **Wake-on-LAN through the Pi.** Let the desktop sleep, and wake it remotely: enable Wake-on-LAN in its firmware and network adapter settings, install `wakeonlan` on the Pi, and send the magic packet from there. Explain why the packet has to come from a device on the LAN.
- **File sharing, scoped.** Share a folder over SMB and restrict the "File and Printer Sharing" firewall rules to `100.64.0.0/10` in the same way. Add a grant for TCP 445 from the MacBook only, and mount the share in Finder using the Tailscale name.
- **OpenSSH on Windows.** Install the OpenSSH Server optional feature, scope its firewall rule to the tailnet, and administer the desktop from the MacBook with `ssh`. Compare with Tailscale SSH on the Linux hosts: which login does the policy govern here?

## Writing

**Lab 12 report.** Include the listening-ports inventory, the three reachability tests from Part B, the firewall rules before and after scoping, the policy changes, the completed three-vantage table with explanations, and the event-log entries from Part E.

**Capstone proposal** (two pages; 50 points; rubric in `appendices/rubrics.md`). Describe the network you will present in Week 15:

1. The services and access patterns it supports, as a flow table like Week 11's.
2. Its trust zones: which devices you trust most and least, and why.
3. The threats you are designing against. Reread your journal from Week 0 onward and name three specific ones; for each, say which control answers it and what remains unanswered.
4. The disaster-recovery scenario you will drill in Week 15, chosen from the list in that week's module, and why that one matters most for your setup.
5. Any stretch work you will include.

**Journal entry 12** (150 words). You administered two operating systems this term with different words for the same things. Which concept transferred most easily from Linux to Windows, and which was hardest to find?

## Self-check

1. A Defender Firewall rule allows TCP 3389 from `100.64.0.0/10`. The HP laptop is on the tailnet. Why can it still not connect?
2. Why is `100.64.0.0/10` a safe range to use for "the tailnet" in a firewall rule on a home network, and when would it not be?
3. What does unattended mode change about when the desktop is on the tailnet, and why does that make key expiry a decision instead of a default?
4. RustDesk's direct port is closed to your LAN by the firewall. Name the other way a stranger could reach a RustDesk machine, and one control against it.
5. After an incident you need to know who opened a remote desktop on this machine last Tuesday. Which records would you consult, on which systems?
