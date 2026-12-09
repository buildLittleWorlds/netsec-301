# Week 8: Routing and subnet routers

**Time:** about 9 hours (2 reading and video, 5.5 lab, 1.5 writing)
**Devices:** Raspberry Pi, home router, MacBook, iPhone

Some devices will never run Tailscale: your home router, a printer, a smart TV. A subnet router is a tailnet device that forwards traffic to such devices on its local network, which makes it a router in the ordinary sense. To set one up you need to understand how any router decides where a packet goes. You will begin by proving that your home network cannot be reached from outside, and finding out why from the routing tables. Then you will make the Pi the gateway to your home LAN and measure what now depends on it.

## You will learn to

- Read a routing table and predict which route a packet will take (longest-prefix match).
- Explain what IP forwarding is and why hosts have it off by default.
- Trace a path hop by hop and identify a single point of failure.
- Explain source NAT (masquerading) and why a subnet router uses it by default.
- Configure, approve, and verify a Tailscale subnet router.
- Predict what breaks when two networks use the same address range.

## Concepts

**Routing tables.** Every device has a table of routes, each saying "to reach this range of addresses, send out of this interface, via this next hop." When several routes match a destination, the most specific one wins: a `/24` beats a `/16`, and both beat the default route `0.0.0.0/0`. `ip route get <address>` on Linux, or `route -n get <address>` on macOS, tells you which route the system would choose.

**Hosts and routers.** A host accepts packets addressed to itself and drops the rest. A router accepts packets addressed to others and sends them onward. On Linux that difference is one kernel setting, `net.ipv4.ip_forward`. Your Pi is a host until you change it.

**Your LAN from outside.** Since Week 0 the Pi has had an ordinary address on your home LAN, like the laptops, and every device on the LAN can reach it directly. A device somewhere else cannot reach any LAN address. Its routing table has no route for your home range, so a packet for `192.168.1.1` follows the default route out to whatever network the device is on, and is either dropped or delivered to some other device that happens to use that address. Tailscale reaches the Pi from anywhere by its `100.x` address, but the router, the printer, and the TV have no such address.

**Subnet routers.** A subnet router advertises a range, such as `192.168.1.0/24`, to the tailnet. After an admin approves the route, other tailnet devices install a route sending that range into the tunnel. Packets arrive at the Pi, which forwards them onto the LAN. By default the Pi also rewrites their source address to its own LAN address (source NAT), so the printer or router sees a request from the Pi and replies to the Pi, with no changes needed anywhere on the LAN. The cost is that LAN devices cannot tell which tailnet device was really asking.

**Double opt-in.** Advertising a route does nothing until it is approved in the admin console. A compromised device cannot announce "send me all traffic for the office network" and have it take effect.

**Overlap.** Half the home networks in the world use `192.168.1.0/24` or `192.168.0.0/24`. If you are at a café whose network uses the same range as your home, your laptop has two candidate routes for the same addresses. Know this failure before you meet it.

## Readings and videos (about 2 hours)

| Item | Time | Why |
| --- | --- | --- |
| Tailscale, [Subnet Routers, Tailscale Explained](https://www.youtube.com/watch?v=UmVMaymH1-s) | 15 min | Overview and demo |
| Tailscale docs, [Subnet routers](https://tailscale.com/docs/features/subnet-routers): "How subnet routers work" and the Linux setup steps | 25 min | The procedure and its caveats |
| Peterson and Davie, [Computer Networks: A Systems Approach](https://book.systemsapproach.org/), Chapter 3, the section on basic internetworking (IP forwarding and subnetting) | 45 min | Forwarding from a neutral textbook |
| Tailscale docs, [Kernel vs. userspace routers](https://tailscale.com/docs/reference/kernel-vs-userspace-routers) | 10 min | What the Pi's kernel does for you |
| Tailscale docs, [LAN traffic and overlapping subnets](https://tailscale.com/docs/reference/troubleshooting/network-configuration/lan-traffic-overlapping-subnets) | 10 min | The overlap problem |
| Tailscale, [Smarter Tailscale Subnet Routing](https://www.youtube.com/watch?v=GasFS-qO2Os) | 15 min | Recent improvements; optional |

## Core lab: make the Pi a gateway

> **Recovery box.**
>
> - Before Part C, copy the Pi's configuration off the device again (Week 0, Part D) and have a keyboard and monitor for it within reach.
> - If SSH over the tailnet stops working, SSH to the Pi's LAN address from a device at home, or use its keyboard.
> - Part F takes the Pi off the network for one minute. It comes back on its own; if it has not returned after five minutes, attach the keyboard and monitor and check `ip -br addr`.
> - The core lab changes your home router only if you skipped the Week 0 address reservation, which Part B then adds. The stretch task adds a static route. Photograph the router's settings before either change.

### Part A. Trace the paths you already have (60 min)

Work from the MacBook over the tailnet (`ssh <user>@<pi-hostname>`).

1. On the Pi, record its routing table and trace the path to the internet:

   ```bash
   ip -br addr
   ip route
   ip route get 1.1.1.1
   sudo apt install -y traceroute
   traceroute -n 1.1.1.1
   ```

   The first hop is your home router. Run `traceroute -n 1.1.1.1` on the MacBook at home and compare: the two devices leave the house by the same path.
2. Write down two values for the rest of the lab. `<lan-cidr>` is your home LAN's range from your Week 1 baseline (for example `192.168.1.0/24`). `<router-lan-ip>` is the router's LAN address, the `via` address in the Pi's default route.
3. Tether the MacBook to the iPhone's hotspot. Before you test, write down a prediction: will the router's admin page load? Then test:

   ```bash
   route -n get <router-lan-ip>
   ping -c 3 <router-lan-ip>
   ```

   and try `http://<router-lan-ip>` (or `https://`, if that is what your router uses) in a browser. Explain the result from the route lookup: which route did the MacBook choose, and where did it send the packets?
4. Draw two paths: the Pi to the internet, and the tethered MacBook trying to reach the router. Mark each place where NAT happens, and mark where the second path fails.

### Part B. Pin the gateway's address (20 min)

1. In your router's admin page, find the DHCP reservation you made for the Pi in Week 0. Confirm that its MAC address matches the Pi's (`ip link` on the Pi; the MAC follows `link/ether`). If you skipped the reservation, make it now, photographing the page first. If you still cannot sign in to the router, do step 2 anyway, write the unreserved address into your report as a known risk, and add a check for it to your Week 14 health script.
2. Reboot the Pi (`sudo reboot`), wait for it with `tailscale ping <pi-hostname>` from the MacBook, and confirm with `ip -br addr` that its LAN address has not changed. The stretch task points a route at this address, and the midterm assumes it is stable.

### Part C. Turn the Pi into a router (45 min)

1. Enable forwarding on the Pi and confirm it:

   ```bash
   echo 'net.ipv4.ip_forward = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
   echo 'net.ipv6.conf.all.forwarding = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
   sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
   sysctl net.ipv4.ip_forward
   ```

2. Advertise your LAN:

   ```bash
   sudo tailscale set --advertise-routes=<lan-cidr>
   ```

3. In the admin console's Machines page, the Pi now shows a **Subnets** badge. Open its menu, choose **Edit route settings**, and approve the route. Before approving, try step D1 once and confirm it fails; that is the double opt-in at work.
4. If `ufw` is active on the Pi, its default of deny also covers forwarded traffic. Allow tailnet traffic to be forwarded onto the LAN (`<pi-lan-interface>` is `eth0` for a cabled Pi, `wlan0` on Wi-Fi):

   ```bash
   sudo ufw route allow in on tailscale0 out on <pi-lan-interface> comment 'subnet router'
   ```

   Replies come back without a rule of their own, because the firewall is stateful. Week 10 shows how to check whether a rule like this was needed.
5. Your Week 5 grant lets your devices reach `*`, which includes approved subnet routes, so no policy change is needed yet. You will narrow this in Week 11.

### Part D. Use it from outside (60 min)

Test from outside your home network. At home, your devices already sit on the LAN, so the test would prove nothing.

1. Put the iPhone on cellular with Tailscale connected. In a browser, open your home router's admin page by its LAN address (for example `http://192.168.1.1`). It loads; a certificate warning or a login screen is enough, and you do not need to sign in. You have reached a device that does not run Tailscale, through one that does.
2. Tether the MacBook to the iPhone's hotspot and examine the route:

   ```bash
   route -n get <router-lan-ip>
   netstat -rn -f inet | grep -E 'utun|<first-two-octets-of-lan>'
   ping -c 3 <router-lan-ip>
   traceroute -n <router-lan-ip>
   ```

   Which interface does the route use? How many hops does `traceroute` show, and what is the first one?
3. Return the MacBook to home Wi-Fi and run `route -n get <router-lan-ip>` again. Record which interface is chosen now, and explain the difference using longest-prefix match and the reading on overlapping subnets.
4. The HP laptop is a special case. Linux devices ignore advertised routes unless told otherwise: check with `tailscale get accept-routes`. Leave it off while the laptop is at home. When you take it elsewhere, turn it on with `sudo tailscale set --accept-routes`.

### Part E. See the source NAT (45 min)

1. On the Pi, capture traffic to the router on the LAN interface (find its name with `ip -br addr`):

   ```bash
   sudo tcpdump -n -i <pi-lan-interface> host <router-lan-ip> and icmp
   ```

2. From the tethered MacBook, `ping -c 3 <router-lan-ip>`.
3. In the capture, read the source address of the echo requests. It is the Pi's LAN address, not the MacBook's `100.x` address. That is source NAT. Now capture the same pings on `tailscale0` in a second terminal and compare: there the source is the MacBook's Tailscale address.
4. Explain in your report why the router could not have replied if the Pi had left the source address alone, and what would have to be added to the router to make it work. The stretch task does exactly that.

### Part F. Find the single point of failure (20 min)

Every device that uses your subnet route now depends on the Pi. Measure that dependency.

1. From the tethered MacBook, start a continuous ping through the subnet route: `ping <router-lan-ip>`.
2. Take the Pi off the network for one minute. If it is cabled, unplug the Ethernet cable, wait 60 seconds, and plug it back in. If it is on Wi-Fi, schedule the Wi-Fi to come back before you turn it off, since your SSH session will drop:

   ```bash
   sudo systemd-run --on-active=60 ip link set wlan0 up
   sudo ip link set wlan0 down
   ```

3. Stop the ping and record how long the router was unreachable, from the first lost reply until replies resumed. It is usually longer than the minute the Pi was away. Explain the extra seconds: what did the Pi and Tailscale have to do before traffic could flow again?
4. List what else in the path to your LAN has no backup: the Pi's power supply, its SD card, the router. Week 15 returns to this list.

### Part G. Break it, briefly (20 min)

Rehearse a fault you may meet in next week's midterm. On the Pi run `sudo sysctl -w net.ipv4.ip_forward=0`. From the tethered MacBook, test `ping <pi-hostname>` and `ping <router-lan-ip>`. One works and one fails. Run `tailscale status` on the Pi and read any warning it prints. Restore with `sudo sysctl -w net.ipv4.ip_forward=1` and re-test.

## Stretch

- **Routing without NAT.** Add a static route on your home router sending `100.64.0.0/10` to the Pi's LAN address, then on the Pi run `sudo tailscale set --snat-subnet-routes=false`. LAN devices now see real tailnet source addresses, and a LAN device without Tailscale can reach tailnet devices. See the video [Let Non-Tailscale Devices Access Your Tailnet with this Subnet Router Trick](https://www.youtube.com/watch?v=ZrAoPvFot7c). This needs the router's admin password. Photograph the router's settings first, and remove the route if anything on the LAN misbehaves.
- **Auto-approval.** Add an `autoApprovers` section to the policy so routes advertised by `tag:homelab` are approved automatically, and argue whether that is wise for a home network.
- **Throughput.** Apply the UDP GRO setting from Tailscale's [performance best practices](https://tailscale.com/docs/reference/best-practices/performance) on the Pi and measure the difference with `iperf3` through the subnet route.

## Writing

**Lab 8 report.** Include the path diagrams from A4 with NAT marked, the failed route lookup from A3 beside the working one from D2, the route lookup from D3 with your explanation, the two captures from Part E, and the outage measurement from Part F.

**Journal entry 8** (200 words). Every device that uses your subnet route now depends on one small computer, and nothing in the admin console says so; you saw it only by measuring. Describe a dependency of that kind outside computing, in an institution or process you know well, and how someone could detect it before it failed.

## Self-check

1. A device has routes for `192.168.1.0/24` via `utun4` and `192.168.1.0/24` via `en0`, plus a default route. What decides which is used, and why is this situation fragile?
2. `ip_forward` is 0 on the Pi. Which still works: SSH to the Pi, or the router's admin page from your phone on cellular? Why?
3. The router's logs show a login to its admin page from the Pi's address. Who really logged in, and why can the router not tell?
4. Why does an advertised route need approval in the admin console?
5. You are in a hotel whose network is `192.168.1.0/24`, the same as home. What happens when you try to reach your home router's admin page?
