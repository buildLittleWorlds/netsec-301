# Week 10: Egress: exit nodes, MTU, and app connectors

**Time:** about 9 hours (2 reading and video, 5.5 lab, 1.5 writing)
**Devices:** Raspberry Pi and VPS as exit nodes; MacBook and iPhone as clients; HP laptop for the MTU tests

So far the tailnet has carried traffic between your own devices. This week it carries traffic to the rest of the internet. An exit node is a tailnet device that forwards all of another device's internet traffic, which is what most people mean by "a VPN." You will build two, one at home and one in the cloud, and compare what each hides and from whom. Routing everything through a tunnel also raises an old networking problem, packet size, so the week includes measuring the MTU of your paths. It ends with a narrower tool: an app connector that sends one website's traffic through the VPS and leaves the rest alone.

## You will learn to

- Explain the default route and what changes when it points into a tunnel.
- Configure, approve, and use an exit node, and write the grant that permits it.
- Say precisely who can observe your traffic with and without an exit node.
- Measure a path's MTU, explain fragmentation and the role of ICMP, and account for WireGuard's overhead.
- Distinguish full tunneling, split tunneling by address, and split tunneling by domain name.
- Configure an app connector for one domain and verify it.

## Concepts

**Egress and the default route.** Egress is traffic leaving a network. Every device has a default route, `0.0.0.0/0`, that catches any destination no more specific route matches. Normally it points at the local router. Choosing an exit node installs routes that cover the whole internet and point into the tunnel instead. The exit node then does for you what your home router does for your LAN: it forwards the packets and rewrites their source address to its own (source NAT, from Week 8).

**What an exit node changes.** Without one, the network you are sitting on (a café, a hotel, your phone carrier) sees which servers you contact, and those servers see that network's public address. With one, the local network sees only encrypted WireGuard packets going to your exit node, and the servers see the exit node's address. The exit node's own network now sees what the café used to see. You have moved your trust; you have not removed the need for it. HTTPS still protects the content of your connections in both cases.

**Split tunneling.** Sending everything through the tunnel is a full tunnel. Sending only some destinations is a split tunnel. Your Week 8 subnet route is a split tunnel chosen by address range. An app connector is a split tunnel chosen by domain name: you list domains, the connector looks up their addresses, and it advertises just those addresses as routes.

**MTU.** Every link has a maximum transmission unit, the largest packet it will carry. Ethernet's is 1500 bytes. A tunnel wraps each packet in another packet, and the wrapping takes room: WireGuard adds 60 bytes over IPv4 and 80 over IPv6. Tailscale sets its interface MTU to 1280, small enough that a wrapped packet fits almost any real path.

**Fragmentation and path MTU discovery.** When a packet is too large for the next link, a router either splits it (fragmentation) or, if the packet is marked "don't fragment," drops it and sends back an ICMP message naming the size that would fit. Senders use those messages to learn the path MTU. Firewalls that block all ICMP break this, and the result is a characteristic failure: small requests work, large transfers hang. You can find a path's MTU by hand with `ping` and the don't-fragment flag.

**TCP MSS.** When a TCP connection opens, each side announces the largest segment it can receive, the MSS, which is the MTU minus 40 bytes of IP and TCP headers. You can read it in the first packet of any connection.

## Readings and videos (about 2 hours)

| Item | Time | Why |
| --- | --- | --- |
| Tailscale, [Exit Nodes, Tailscale Explained](https://www.youtube.com/watch?v=Ad7D2pkFNdA) | 15 min | Overview and demo |
| Tailscale docs, [Exit nodes](https://tailscale.com/docs/features/exit-nodes), including the quick guide and the page on using an exit node | 25 min | The procedure for each platform |
| Cloudflare Learning Center, [What is MTU?](https://www.cloudflare.com/learning/network-layer/what-is-mtu/) and [What is MSS?](https://www.cloudflare.com/learning/network-layer/what-is-mss/) | 20 min | Packet size and fragmentation from a neutral source |
| Tailscale, [App Connectors: Split DNS for any website, Tailscale Explained](https://www.youtube.com/watch?v=z1vBMMQzCEk) | 15 min | Routing by domain name |
| Tailscale docs, [App connectors](https://tailscale.com/docs/features/app-connectors): how they work, and the setup steps | 25 min | The policy sections you will write |
| Tailscale docs, [Targets and selectors](https://tailscale.com/docs/reference/targets-and-selectors): the entry for `autogroup:internet` | 5 min | What "the internet" means in a policy |
| Tailscale docs, [TunnelVision](https://tailscale.com/docs/concepts/tunnel-vision) | 10 min | A 2024 attack on VPN routing through DHCP; a reminder that a route table can be changed by others |

## Core lab: two ways out, measured

> **Recovery box.**
>
> - If the internet stops working on a client while an exit node is selected, clear the selection: `tailscale set --exit-node=` on the MacBook, or choose **None** in the Tailscale menu or the iPhone app.
> - Part C adds one forwarding rule to `ufw` on the VPS and does not touch its incoming rules. Have the Hostinger Web Console tab open anyway.
> - **Clear the exit node before you sign in to any institutional account.** While an exit node is selected, your university's sign-in page sees the exit node's address and location, which can trigger a lockout for suspicious activity. See the case note in `appendices/lab-safety.md`.
> - Commit the policy file before Part B and again after each policy change.
> - The Pi is already forwarding (Week 8). If you turned forwarding off during the midterm and did not restore it, fix that first: `sysctl net.ipv4.ip_forward` should print 1. If the Pi runs `ufw`, the forwarding rule from Week 8 also covers exit traffic, since both leave by the same interface.

### Part A. Baseline: how you leave today (30 min)

On the MacBook at home, record:

```bash
curl -4 -s https://ifconfig.me; echo
route -n get default | grep -E 'gateway|interface'
traceroute -n -m 6 1.1.1.1
networkQuality
```

`ifconfig.me` is a public service that replies with the address your request came from. `networkQuality` is built into macOS and reports download and upload capacity.

Tether the MacBook to the iPhone's hotspot and record all four again. Keep both sets; they are the first two rows of this week's table.

### Part B. The Pi as an exit node (60 min)

1. On the Pi:

   ```bash
   sudo tailscale set --advertise-exit-node
   ```

2. In the admin console's Machines page, open the Pi's menu, choose **Edit route settings**, and tick **Use as exit node**. The subnet route from Week 8 stays approved beside it.
3. On the MacBook, still tethered, list the exit nodes on offer and select the Pi before changing the policy:

   ```bash
   tailscale exit-node list
   tailscale set --exit-node=<pi-hostname> --exit-node-allow-lan-access=true
   curl -4 -s -m 10 https://ifconfig.me; echo
   ```

   Record what happens. Your Week 5 grant lets your devices reach `*`, and in a policy `*` means the tailnet and its approved subnets. The internet is a separate target.
4. Clear the exit node (`tailscale set --exit-node=`), add this grant to the policy file, save it in the console, and commit:

   ```json
   // People's devices may use any approved exit node.
   {"src": ["autogroup:member"], "dst": ["autogroup:internet"], "ip": ["*"]},
   ```

5. Select the Pi again and repeat the four commands from Part A. Your public address is now your home's, although the MacBook is on the cellular network. Find the evidence for each of these in the output:
   - the default route now uses a `utun` interface;
   - the first hop in `traceroute` is the Pi's Tailscale address, and the second is your home router.
6. Check where name lookups go while the exit node is in use: `tailscale dns status`, then `dig +short whoami.akamai.net` (this name answers with the address of the resolver that asked). Compare with the same lookup after clearing the exit node.
7. On the iPhone, on cellular, choose the Pi as exit node in the app and open `https://ifconfig.me` in a browser. Then clear it.

### Part C. The VPS as an exit node (45 min)

1. On the VPS, turn on forwarding and advertise:

   ```bash
   echo 'net.ipv4.ip_forward = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
   echo 'net.ipv6.conf.all.forwarding = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
   sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
   sudo tailscale set --advertise-exit-node
   ```

2. Approve it in the console as you did for the Pi.
3. From the MacBook, select the VPS as exit node and run the Part A commands.
4. If the address check times out, the VPS is receiving your packets and not forwarding them. In Week 6 you set `ufw` to deny by default, and that default covers forwarded traffic too. Look at the order of the forwarding rules:

   ```bash
   sudo iptables -L FORWARD -n -v --line-numbers | head -20
   ```

   Tailscale adds its own chain, `ts-forward`. If the `ufw` chains come first and their packet counters rise while you test, add a rule that lets tailnet traffic be forwarded out of the public interface (find its name with `ip -br addr`):

   ```bash
   sudo ufw route allow in on tailscale0 out on <vps-public-interface> comment 'exit node'
   ```

   If it worked the first time, run the `iptables` command anyway and explain in your report why it worked.
5. Run the outside scan from Week 6 again (`nmap -Pn --top-ports 1000 <vps-public-ip>`). Becoming an exit node should have opened nothing.
6. Fill in the table:

   | | No exit node (hotspot) | Pi | VPS |
   | --- | --- | --- | --- |
   | Public address seen by websites | | | |
   | Who can see which sites you visit | | | |
   | First two hops | | | |
   | Download and upload capacity | | | |
   | Round-trip time to 1.1.1.1 | | | |

   For the second row, name organizations: your carrier, your home ISP, Hostinger.

### Part D. Packet size (60 min)

1. Read the tunnel's MTU on the HP laptop and on the Pi: `ip link show tailscale0`. On the MacBook, `ifconfig | grep -B1 -A3 'inet 100\.'` shows the `utun` interface with its MTU.
2. On the HP laptop, with no exit node, find the largest packet your ordinary path will carry unfragmented. The `-s` value is the payload; add 28 bytes of IP and ICMP headers to get the packet size.

   ```bash
   ping -M do -c 3 -s 1472 1.1.1.1      # 1500-byte packets
   ping -M do -c 3 -s 1473 1.1.1.1      # one byte too many
   ```

   Read the error from the second command. It comes from your own machine, which knows its interface's MTU. On macOS the equivalent is `ping -D -s 1472`, and on Windows `ping -f -l 1472`.
3. Do the same across the tunnel:

   ```bash
   ping -M do -c 3 -s 1252 <vps-tailscale-ip>     # 1280-byte packets
   ping -M do -c 3 -s 1253 <vps-tailscale-ip>
   ```

4. Now find a path MTU you do not already know. Tether the MacBook to the hotspot and search for the largest payload that reaches the VPS's public address: start with `ping -D -c 2 -s 1472 <vps-public-ip>` and step down until replies come back. Cellular paths are often smaller than 1500. Record the number.
5. Do the arithmetic in your report. A full 1280-byte tunnel packet becomes how many bytes on the wire over IPv4? Over IPv6? Does it fit the cellular path you just measured? What would happen to large transfers if the tunnel's MTU were 1500 instead?
6. See the MSS. On the VPS run `sudo tcpdump -n -i tailscale0 'tcp[tcpflags] & tcp-syn != 0'`, then from the MacBook open any connection to it (`ssh <user>@<vps-hostname> exit`). Read the `mss` value in the first packet and explain where the number comes from.

### Part E. One domain through the VPS (75 min)

You will route a single website through the VPS and leave everything else on its normal path. The website is `ifconfig.me`, because its answer shows at once which way you went.

1. Clear any exit node on the MacBook.
2. Add two sections to the policy file. The grants you already have let your devices reach the VPS on port 53, which a connector needs, so no new grant is required.

   ```json
   "autoApprovers": {
     // Routes the connector discovers are approved without a click.
     "routes": {
       "0.0.0.0/0": ["tag:vps"],
       "::/0": ["tag:vps"],
     },
   },

   "nodeAttrs": [
     {
       "target": ["*"],
       "app": {
         "tailscale.com/app-connectors": [
           {
             "name": "ipcheck",
             "connectors": ["tag:vps"],
             "domains": ["ifconfig.me"],
           },
         ],
       },
     },
   ],
   ```

   Save and commit. Note what the auto-approver also does: any route the VPS advertises is now approved automatically, including its exit-node routes. Say in your report whether you accept that.
3. On the VPS: `sudo tailscale set --advertise-connector`.
4. From the MacBook, compare two address-reporting sites:

   ```bash
   curl -4 -s https://ifconfig.me; echo
   curl -4 -s https://api.ipify.org; echo
   ```

   The first should print the VPS's public address, the second your current network's.
5. Find the mechanism. On the VPS, `tailscale appc-routes` lists the domains and the addresses learned for them. On the MacBook, look up the site's address and ask the routing table about it:

   ```bash
   dig +short ifconfig.me
   route -n get <one-of-those-addresses>
   ```

   The route for that address uses the tunnel; your default route does not.
6. On the HP laptop the first command still shows your home address, because Linux clients ignore advertised routes unless told to accept them (Week 8, Part D). Leave it that way and note it.
7. Decide what stays. Keep both exit nodes. Keep the connector if you will use it; if not, remove the `nodeAttrs` entry and run `sudo tailscale set --advertise-connector=false`. Commit the policy either way.

## Stretch

- **A commercial exit.** Read [Mullvad exit nodes](https://tailscale.com/docs/features/exit-nodes/mullvad-exit-nodes), a paid add-on; you do not need to buy it. Add a fourth column to your table from the documentation alone. Who sees your traffic then, and what do you know about them?
- **Untrusted Wi-Fi.** On a public network, use the Pi as exit node from the iPhone. The video [You can now use iOS devices as Exit nodes!](https://www.youtube.com/watch?v=vrUuqey4Q-U) shows the reverse, a phone serving as the exit. Try `tailscale exit-node suggest` on the MacBook and explain its choice.
- **Break path MTU discovery.** On the HP laptop, block incoming ICMP "fragmentation needed" messages with a temporary `iptables` rule, lower a test interface's MTU, and reproduce a transfer that hangs. Remove the rule afterward.

## Writing

**Lab 10 report.** Include the completed comparison table, the before-and-after route evidence from Part B, your `FORWARD` chain reading from Part C, the MTU measurements and arithmetic, and the two-site comparison from Part E with the route lookup that explains it.

**Journal entry 10** (200 words). You now have three ways out to the internet, each observed by a different organization. For one ordinary activity of yours (reading the news, banking, research on a sensitive topic), say which exit you would choose and why. What would you need to know about each observer to be confident?

## Self-check

1. With the Pi as exit node, a website logs your visit. Which address does it record, and which organization could link that address to you?
2. Why did selecting an exit node fail before you added a grant, when your policy already allowed `*`?
3. A `ping -M do -s 1400` to a host succeeds, and `-s 1460` fails with no error message, only silence. What does the silence suggest about a firewall on the path?
4. Tailscale's interface MTU is 1280. Give two reasons for that number.
5. An app connector and a subnet router both advertise routes. What is the difference in how the routes are chosen?
