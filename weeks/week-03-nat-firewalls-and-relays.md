# Week 3: NAT, firewalls, and relays

**Time:** about 9 hours (2.5 reading and video, 4.5 lab, 2 writing; Memo 1 is due)
**Devices:** MacBook, VPS, Raspberry Pi, iPhone

Almost none of your devices has an address the internet can reach. Your laptops and the Pi sit behind a home router, and the iPhone on cellular sits behind the carrier's equipment. Only the VPS has a public address. This week explains how devices that cannot be reached still manage to connect directly to each other, and what happens when they cannot.

## You will learn to

- Explain how NAT rewrites addresses and ports, and why it blocks unsolicited inbound traffic.
- Explain what a stateful firewall remembers and how outbound traffic opens a path for replies.
- Distinguish easy NAT (endpoint-independent mapping) from hard NAT (endpoint-dependent mapping), double NAT, and carrier-grade NAT.
- Describe STUN and UDP hole-punching, and say when they fail.
- Explain what a DERP relay does and why it cannot read the traffic it carries.
- Read `tailscale netcheck` and `tailscale ping` output and say what kind of path a connection is using.

## Concepts

**NAT.** A home router has one public address and many devices behind it. When your laptop sends a packet out, the router replaces the private source address and port with its own public address and a port it picks, and records the mapping in a table. Replies to that public address and port are translated back. A packet from a stranger matches no entry in the table and is dropped. NAT was built to conserve addresses, and it also works as a firewall.

**Stateful firewalls** work the same way without rewriting addresses: outbound traffic creates a temporary entry that admits the replies.

**Easy and hard NAT.** With easy NAT, the router uses the same public port for your laptop no matter whom it talks to. A device can then ask a public server "what address and port do you see me as?" (this is STUN) and tell its peer to send there. With hard NAT, the router picks a different public port for every destination, so the answer from the STUN server is useless for reaching anyone else. `tailscale netcheck` reports this as `MappingVariesByDestIP`. Double NAT means a packet crosses two NATs on the way out, as happens when your ISP's modem and your own router both translate addresses; each extra layer makes hole-punching less likely to succeed. Carrier-grade NAT, used by many mobile carriers, puts a second, shared NAT in front of thousands of customers, using the same `100.64.0.0/10` range Tailscale borrows.

**Hole-punching.** Two devices behind NAT both send UDP to each other's public address at about the same time. Each outbound packet opens an entry in its own NAT, and the other side's packet then arrives looking like a reply. This needs a third party both can already reach, to exchange addresses and coordinate timing. Tailscale uses its DERP servers for that.

**DERP.** DERP (Designated Encrypted Relay for Packets) servers are run by Tailscale around the world. Every device keeps a connection to its nearest one over HTTPS, which works on almost any network. Connections start through DERP and move to a direct path if hole-punching succeeds; if it never succeeds, traffic stays on DERP. The relay sees WireGuard packets that are already encrypted between the two devices, so it can see who talks to whom and how much, but cannot read the contents. A third option, peer relays, lets one of your own devices act as the relay; you will set one up in Week 11.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| Tailscale blog, [How NAT traversal works](https://tailscale.com/blog/how-nat-traversal-works) | 60 min | The central reading of the week, and a model of technical explanation. Read it twice if you can. |
| Tailscale, [NAT Traversal explained with Lee Briggs](https://www.youtube.com/watch?v=7EoCa9HP9Bc) | 45 min | The same ground with diagrams; watch at 1.25x |
| Tailscale docs, [Connection types](https://tailscale.com/docs/reference/connection-types) and [DERP servers](https://tailscale.com/docs/reference/derp-servers) | 15 min | The three kinds of path |
| Tailscale docs, [What firewall ports should I open?](https://tailscale.com/docs/reference/faq/firewall-ports) | 10 min | Ports you will see in captures |
| Wikipedia, [Network address translation](https://en.wikipedia.org/wiki/Network_address_translation): the introduction and "Methods of translation" | 15 min | A neutral primer on the kinds of NAT |

Optional: [How Tailscale is improving NAT traversal, part 1](https://tailscale.com/blog/nat-traversal-improvements-pt-1), and [RFC 6598](https://www.rfc-editor.org/rfc/rfc6598), which reserves the CGNAT range (read sections 1 to 4; it is short and shows how standards documents argue).

## Core lab: three networks, one upgrade, and NAT seen from outside

> **Recovery box.** This lab only observes. The one risk is a packet capture left running on the VPS; stop each capture with Ctrl+C.

### Part A. Your public face (20 min)

1. On the MacBook at home, compare the address your laptop has with the address the internet sees:

   ```bash
   ipconfig getifaddr en0          # your LAN address (use your Wi-Fi interface name)
   curl -s https://ifconfig.me     # the address the internet sees
   ```

2. Run the second command on the HP laptop and the Pi. All three home devices show the same public address. Run it on the VPS and compare with `ip -br addr` there: the VPS's own address is its public one. It is the only device in your kit with no NAT in front of it.

### Part B. `netcheck` on four networks (60 min)

Run `tailscale netcheck` in each of the following places and save the output in `labs/week-03/`.

1. MacBook on home Wi-Fi.
2. VPS.
3. Raspberry Pi, wired to the same router as the MacBook.
4. MacBook tethered to the iPhone's personal hotspot, with the iPhone on cellular and its Wi-Fi off. The iPhone has no command line, so the tethered laptop is how you measure the carrier's network.

Build a table with one row per network and these columns from the report: `UDP`, `IPv4` (the public address and port seen by STUN), `IPv6`, `MappingVariesByDestIP`, `PortMapping`, and nearest DERP region with its latency. Then answer:

- Which networks have easy NAT and which hard?
- Compare the Pi's `IPv4` line with the MacBook's. Two devices behind one NAT share a public address. Do they also share a port?
- Is your home behind a double NAT? Open your router's admin page and find its WAN (internet) address. If that address is private (an RFC 1918 range) or falls in `100.64.0.0/10`, something upstream translates again: your ISP's modem, or your ISP itself. Compare it with the public address `netcheck` reports. If you cannot sign in to the router, use the path instead: run `traceroute -n 1.1.1.1` from the Pi and look at the hop after your router. A private or `100.64.x.x` address there suggests another NAT upstream, though not every such hop translates addresses, so say how confident you are.
- Is the IPv4 address reported on the hotspot the same kind of address as at home? Look up who owns it with `whois <address>`.
- Does any network offer IPv6? What would IPv6 change about the need for NAT traversal?

### Part C. Watch a connection upgrade (45 min)

1. Put the iPhone on cellular only, with the Tailscale app connected. Put the MacBook back on home Wi-Fi.
2. From the MacBook, run:

   ```bash
   tailscale ping <iphone-hostname>
   ```

   Each line reports a path. Typically the first replies say `via DERP(<region>)` and later ones say `via <address>:<port>`. That change is hole-punching succeeding. If every line says DERP, the carrier's NAT is too strict for a direct path; record that as your result, since it is a real and common outcome.
3. Run `tailscale status` and find the iPhone's row. It names the current path as `direct` with an address, or `relay` with a DERP region.
4. Repeat from the MacBook to the Pi and to the VPS. Fill in a second table: for each pair, direct or relayed, and the round-trip time.
5. Explain the pattern using your Part B table. A connection to the VPS should always go direct, because one side has no NAT at all.

### Part D. NAT seen from the far side (60 min)

1. On the VPS, find its public interface name (from Week 0), then capture Tailscale's UDP traffic:

   ```bash
   sudo tcpdump -n -i <vps-interface> udp port 41641
   ```

2. From the MacBook at home, run `ping -c 5 <vps-tailscale-ip>`.
3. In the capture, look at the source address and port of the packets arriving at the VPS. The address is your home's public address from Part A, not the MacBook's LAN address. The port is whatever your router chose. You are looking at one row of your router's NAT table from the outside.
4. Stop the capture. Tether the MacBook to the iPhone hotspot and repeat steps 1 to 3. Compare the source address and port with the home case.
5. Try to read the payload of one packet: stop the capture and run it again with `-X -c 3` added. You will see bytes with no readable text. Say in your report what an operator of a network between your laptop and the VPS can learn from these packets and what they cannot.

### Part E. Force a relay (30 min)

You can see DERP's cost by blocking the direct path on purpose, without touching any firewall.

1. Tether the MacBook to the iPhone hotspot and ping the Pi over the tailnet. Your home NAT on one side and the carrier's NAT on the other often force a relay. Record `tailscale ping` output and the round-trip times.
2. If that pair still connects directly, record that too. You will force DERP deliberately in the Week 9 midterm by blocking UDP on the VPS.
3. Compare the relayed and direct round-trip times you have collected. Which DERP region carried the traffic, and why that one?

## Stretch

- Capture on the MacBook with Wireshark while running `tailscale ping`, and filter on `udp.port == 3478` to see the STUN requests that discover your public address.
- Read [How Tailscale is improving NAT traversal, part 2](https://tailscale.com/blog/nat-traversal-improvements-pt-2-cloud-environments) and explain why cloud networks are often harder than home networks.

## Writing

**Lab 3 report.** Include both tables, the capture excerpts from Part D with the addresses explained, and your answer to the question in D5.

**Memo 1: explain NAT traversal to a non-technical reader** (500 to 800 words; rubric in `appendices/rubrics.md`). Your reader is an intelligent relative who has asked why two computers in two different houses cannot simply connect to each other, and how your setup manages it anyway. Explain NAT, the problem it creates, and hole-punching with a relay as the fallback. Use at least one result from your own lab as evidence, and choose your comparisons carefully: say where each one stops being accurate. The NAT traversal blog post uses several; you may borrow one, with credit, if you also note its limits.

**Journal entry 3** (150 words). Which result this week surprised you most?

## Self-check

1. Your laptop at `192.168.1.20` sends a packet from port 41641 to the VPS. What source address and port does the VPS see, and where is the record that links the two?
2. `netcheck` on one network says `MappingVariesByDestIP: true`. Why does that make hole-punching harder?
3. Two devices are both behind hard NAT. What path will their traffic take, and what does it cost?
4. A DERP server relays your SSH session. List two things its operator can learn and two it cannot.
5. Why did the connection to the VPS go direct from every network you tried?
