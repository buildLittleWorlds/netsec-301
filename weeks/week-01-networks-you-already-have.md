# Week 1: Networks you already have

**Time:** about 9 hours (2.5 reading and video, 5 lab, 1.5 writing)
**Devices:** all six for the baseline; MacBook, HP laptop, and iPhone join the tailnet

Before you build a new network, you need to describe the ones you already use. This week you record how each device is connected today (its addresses, its gateway, its neighbors) and then add a Tailscale interface to three of them, so you can see exactly what changes. The key idea is layering: the same ping is an IP packet, then an encrypted UDP datagram, then an Ethernet or Wi-Fi frame, depending on where you watch it.

## You will learn to

- Describe a network in terms of the TCP/IP layers and map them to the OSI model.
- Read an IPv4 address in CIDR notation and calculate its network, broadcast address, and host count.
- Explain the private ranges (RFC 1918) and the shared CGNAT range (RFC 6598) and why Tailscale uses the latter.
- Find a device's addresses, default gateway, routing table, and neighbor (ARP) table on macOS, Ubuntu, and Windows.
- Explain the difference between Tailscale's control plane and data plane.
- Show, with packet captures, the same traffic inside and outside the tunnel.

## Concepts

**Layers.** The OSI model has seven layers; the internet actually runs on the four-layer TCP/IP model: link (Ethernet, Wi-Fi), internet (IP), transport (TCP, UDP), and application (DNS, HTTP, SSH). Each layer wraps the one above it in its own header. Tailscale changes one thing: it takes finished IP packets, encrypts them, and sends them as the payload of UDP datagrams. One packet therefore passes through the IP layer twice.

**Addresses and CIDR.** An IPv4 address is 32 bits. In `192.168.1.0/24`, the `/24` says the first 24 bits name the network and the remaining 8 name hosts, giving 2^8 = 256 addresses, 254 of them usable (the first is the network address and the last is broadcast). RFC 1918 reserves `10.0.0.0/8`, `172.16.0.0/12`, and `192.168.0.0/16` for private networks. RFC 6598 reserves `100.64.0.0/10` (2^22 = 4,194,304 addresses) for carrier-grade NAT inside ISPs. Tailscale assigns each device a stable address from that range, because it rarely collides with home or office networks. Each device also gets an IPv6 address from `fd7a:115c:a1e0::/48`.

**Interfaces and routes.** A device sends a packet out of whichever interface its routing table names for the destination, choosing the most specific matching route. Anything with no specific route goes to the default gateway, usually your home router. On the local network, devices find each other's hardware (MAC) addresses with ARP. Tailscale adds a virtual interface (a TUN device, which carries IP packets rather than Ethernet frames) and adds routes that send `100.64.0.0/10` traffic into it.

**Control plane and data plane.** Tailscale's coordination server handles identity, keys, and policy: it tells each device who its peers are and what their public keys are. It never carries your traffic. The traffic itself (the data plane) goes directly between devices whenever possible, encrypted with WireGuard.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| Tailscale, [How to get started with Tailscale in under 10 minutes](https://www.youtube.com/watch?v=sPdvyR7bLqI) | 10 min | What you will do in Part C |
| Tailscale blog, [How Tailscale works](https://tailscale.com/blog/how-tailscale-works) | 35 min | Control plane, data plane, and why mesh |
| Tailscale docs, [Tailscale and the OSI model](https://tailscale.com/docs/concepts/tailscale-osi) | 15 min | Where Tailscale sits in the layers |
| Tailscale docs, [Tailscale IP addresses](https://tailscale.com/docs/concepts/tailscale-ip-addresses) | 10 min | The 100.x range and why it was chosen |
| Peterson and Davie, [Computer Networks: A Systems Approach](https://book.systemsapproach.org/), Chapter 1, section on network architecture | 40 min | Layering from a neutral textbook |
| Cloudflare Learning Center, [What is the OSI model?](https://www.cloudflare.com/learning/ddos/glossary/open-systems-interconnection-model-osi/) | 10 min | A second, short explanation |
| Tailscale, [5 beginner friendly tips to get more from your Tailnet](https://www.youtube.com/watch?v=jOcYJ81-3xM) | 10 min | Features you will meet later |

## Core lab: baseline, a three-device tailnet, and the packet inside the tunnel

> **Recovery box.** Nothing this week changes how existing devices reach the internet, so the risk is low. If Tailscale misbehaves on a device, quit the app or run `sudo tailscale down`; the device's normal networking is unaffected.

### Part A. Baseline every device (90 min)

Record each device's current network setup before installing anything. Save the output in `labs/week-01/baseline-<device>.txt` and commit it.

| Information | macOS | Ubuntu (HP, Pi, VPS) | Windows PowerShell |
| --- | --- | --- | --- |
| Interfaces and addresses | `ifconfig` | `ip -br addr` | `Get-NetIPAddress \| Format-Table InterfaceAlias,IPAddress,PrefixLength` |
| Default gateway | `route -n get default` | `ip route show default` | `Get-NetRoute -DestinationPrefix 0.0.0.0/0` |
| Full routing table | `netstat -rn -f inet` | `ip route` | `Get-NetRoute -AddressFamily IPv4` |
| Neighbors (ARP) | `arp -a` | `ip neigh` | `Get-NetNeighbor -AddressFamily IPv4` |
| MTU per interface | `ifconfig \| grep mtu` | `ip link` | `Get-NetIPInterface \| Format-Table InterfaceAlias,NlMtu` |
| DNS servers | `scutil --dns \| head -20` | `resolvectl status` | `Get-DnsClientServerAddress` |

On the iPhone, open Settings, Wi-Fi, tap the (i) next to your network, and record the IP address, subnet mask, and router. Then turn Wi-Fi off and note that the cellular address is not shown; you will measure it from outside in Week 3.

For each device, answer in your notes: which interface carries its default route, what network (in CIDR) it is on, and what its gateway is. The Pi, the laptops, and the Windows desktop share one gateway, your home router; the VPS and the iPhone on cellular do not. Keep this in mind for Week 8, which asks how a device outside your home could reach an address on your home network.

### Part B. CIDR by hand (30 min)

For your home network and for the iPhone's personal hotspot network (connect the MacBook to the hotspot and read its address and subnet mask), work out on paper and then check with an online subnet calculator:

1. The network address and the broadcast address.
2. The number of usable host addresses.
3. Whether the network falls inside an RFC 1918 range, and which one.

Then answer: how many `/24` networks fit inside `100.64.0.0/10`? Show the arithmetic.

### Part C. Create the tailnet with device approval on (45 min)

1. Sign up at https://login.tailscale.com with the identity provider you want to keep for the course (Google, Microsoft, GitHub, or Apple). This account owns the tailnet; changing it later is work.
2. **Before adding any device**, open the admin console's [Device management settings](https://console.tailscale.com/admin/settings/device-management) and turn on device approval. From now on every new device waits for your approval before it can join, which means a stolen login alone cannot add a machine to your network.
3. Install Tailscale on the **MacBook** from https://tailscale.com/download. Sign in, then approve the device in the admin console's Machines page.
4. Install on the **HP Ubuntu laptop**. The official method pipes a script into the shell. Read the script first; this habit matters more than this particular script:

   ```bash
   curl -fsSL https://tailscale.com/install.sh -o install.sh
   less install.sh        # skim what it does; press q to quit
   sh install.sh
   sudo tailscale up
   ```

   `tailscale up` prints a login URL. Open it, sign in, and approve the device.
5. Install on the **iPhone** from the App Store, sign in, allow the VPN configuration when iOS asks, and approve the device.

### Part D. What changed (45 min)

1. On the MacBook and HP laptop, re-run the interface and routing commands from Part A and compare them with your baseline. Find:
   - the new interface (`tailscale0` on Ubuntu, a `utunN` interface on macOS) and its MTU (expect 1280);
   - the device's Tailscale addresses (`tailscale ip -4` and `tailscale ip -6`);
   - the routes Tailscale added. On Ubuntu they live in a separate routing table: `ip route show table 52`. On macOS run `netstat -rn | grep utun`.
2. Run `tailscale status` on both laptops. Identify each column. Which devices are listed, and which are offline?
3. Note what did **not** change: the default gateway. Tailscale adds routes for tailnet addresses only.

### Part E. The packet inside and outside the tunnel (60 min)

1. On the HP laptop, install `tcpdump` if needed (`sudo apt install -y tcpdump`) and find its Wi-Fi interface name from Part A (often `wlp…`).
2. Open two terminals on the HP laptop. In the first, watch ICMP (ping) traffic **inside** the tunnel:

   ```bash
   sudo tcpdump -n -i tailscale0 icmp
   ```

   In the second, watch UDP traffic **outside** the tunnel, on the Wi-Fi interface:

   ```bash
   sudo tcpdump -n -i <wifi-interface> udp and not port 53
   ```

3. From the MacBook, ping the HP laptop's Tailscale address: `ping -c 5 100.x.y.z`.
4. Compare the two captures. Inside the tunnel you see readable ICMP echo requests between two `100.x` addresses. Outside you see UDP datagrams between the laptops' LAN addresses, usually on port 41641, with no sign of ICMP. That is the same traffic seen at two layers: the ping is the payload, and WireGuard is the envelope.
5. Now run `tailscale ping <hp-hostname>` from the MacBook. It reports whether the connection is direct or relayed, and over which address and port. Record the output; Week 3 explains it.

Stop both captures with Ctrl+C. Save the relevant lines (not the whole capture) in your lab report.

## Stretch

- Repeat Part E with `ping6` and the IPv6 Tailscale addresses. What changes in the capture?
- Open the captures in Wireshark (`sudo tcpdump -w week1.pcap …`, then open the file) and expand each header layer by layer.

## Writing

**Lab 1 report** (use `appendices/lab-report-template.md`). Include your baseline table for all six devices, the CIDR answers, the before-and-after interface comparison, and the two capture excerpts with a paragraph explaining what each shows.

**Journal entry 1** (200 words). Before this week, how would you have described what happens when your phone loads a web page? Rewrite that description now in terms of layers and interfaces. What did the two captures show you that a diagram could not?

## Self-check

1. A device has the address `10.0.4.17/22`. What is its network address, and how many usable hosts does that network have?
2. Why does Tailscale use `100.64.0.0/10` rather than an RFC 1918 range?
3. Your MacBook pings `100.101.102.103`. Which routing table entry sends the packet into the tunnel, and which one sends the resulting UDP datagram to the internet?
4. Device approval is on. Someone steals your identity-provider password and installs Tailscale on their laptop. What happens?
5. In Part E, why could you read the ICMP packets on `tailscale0` but not on the Wi-Fi interface?
