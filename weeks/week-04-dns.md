# Week 4: DNS

**Time:** about 9 hours (2.5 reading and video, 5 lab, 1.5 writing)
**Devices:** MacBook, HP laptop, Windows desktop, iPhone; the VPS and Pi as lookup targets

So far you have reached devices by number. This week is about names: how a name becomes an address, who answers the question, and who gets to see that you asked. DNS is the part of networking most often blamed when something breaks, usually with good reason, so the lab spends its time tracing exactly which resolver answers which question on each operating system.

## You will learn to

- Describe the DNS hierarchy (root, top-level domain, authoritative servers) and the role of a recursive resolver.
- Read common record types: A, AAAA, CNAME, TXT, PTR.
- Trace a lookup with `dig`, including a full trace from the root.
- Find out which resolver a device is using on macOS, Ubuntu, Windows, and iOS.
- Explain MagicDNS, split DNS, and what "Override DNS servers" changes.
- Explain what a DNS resolver learns about you, and what DNS over HTTPS hides and from whom.

## Concepts

**The hierarchy.** No single server knows every name. A recursive resolver (run by your ISP, or a public one such as 1.1.1.1) answers your question by asking in turn: a root server, which knows who runs `.com`; the `.com` servers, which know who is authoritative for `example.com`; and that authoritative server, which has the answer. The resolver caches each answer for the time the record allows (its TTL).

**The resolver on your device.** Applications do not talk to DNS servers directly. They ask the operating system, and each OS has its own machinery: `mDNSResponder` on macOS (configuration visible with `scutil --dns`), `systemd-resolved` on Ubuntu (`resolvectl`), and the DNS Client service on Windows. Each can send different names to different servers. That feature is called split DNS, and Tailscale depends on it.

**MagicDNS.** Tailscale runs a small resolver inside the client on every device, at the address `100.100.100.100`. It answers names under your tailnet's domain (`<machine>.<tailnet-name>.ts.net`) from the list of peers the device already has, and forwards everything else. The address never leaves the device, like `127.0.0.1`. Tailscale tells the OS to send `ts.net` questions there; whether other questions go there too depends on your settings.

**Global nameservers and the override.** In the admin console you can name resolvers for the whole tailnet. Without "Override DNS servers," devices keep using their local network's resolver for public names. With it, every device on the tailnet uses the resolvers you chose, wherever it is. That gives you one filtering policy on every network, including cellular, and it also means a mistake breaks name resolution everywhere at once.

**Privacy.** Classic DNS is unencrypted: anyone on the path can read and alter it. DNS over HTTPS (DoH) encrypts the question between you and the resolver. The network you are on can no longer see your lookups, but the resolver still can. Choosing a resolver is choosing whom to show your browsing history to. Tailscale's NextDNS and Control D integrations use DoH.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| Cloudflare Learning Center, [What is DNS?](https://www.cloudflare.com/learning/dns/what-is-dns/) and [DNS records](https://www.cloudflare.com/learning/dns/dns-records/) | 25 min | The hierarchy and record types |
| Tailscale docs, [DNS in Tailscale](https://tailscale.com/docs/reference/dns-in-tailscale) | 20 min | Nameservers, split DNS, the override, resolver order |
| Tailscale docs, [MagicDNS](https://tailscale.com/docs/features/magicdns) and [What is 100.100.100.100?](https://tailscale.com/docs/reference/quad100) | 15 min | The resolver inside the client |
| Tailscale blog, [The Sisyphean task of DNS client config on Linux](https://tailscale.com/blog/sisyphean-dns-client-linux) | 25 min | Why Part B looks different on every OS |
| Tailscale, [Control Which Websites Your Tailnet Can Reach](https://www.youtube.com/watch?v=8v2ZsAl5DTQ) | 15 min | DNS filtering across a tailnet |
| Tailscale docs, [Use NextDNS](https://tailscale.com/docs/integrations/nextdns) or [Use Control D](https://tailscale.com/docs/integrations/control-d) | 10 min | The integration you will set up, including what data is shared |
| Cloudflare Learning Center, [DNS over TLS vs. DNS over HTTPS](https://www.cloudflare.com/learning/dns/dns-over-tls/) | 10 min | What encryption hides and from whom |

## Core lab: trace a name, map your resolvers, and filter DNS everywhere

> **Recovery box.** Part D changes DNS for every device at once. If names stop resolving, you may be unable to load the admin console to undo it. Three ways back, in order: (1) on the affected device run `tailscale set --accept-dns=false` (with `sudo` on Linux), which makes it ignore tailnet DNS settings; (2) disconnect Tailscale on that device; (3) open the admin console from the iPhone with Tailscale off and turn off "Override DNS servers." Try option 1 once in Part C, before you need it.

### Part A. Follow one lookup from the root (45 min)

On the HP laptop or MacBook:

```bash
dig www.wikipedia.org
```

Find the QUESTION and ANSWER sections, the record type, the TTL, and the `SERVER` line at the bottom that says who answered. Then make `dig` do the resolver's job itself:

```bash
dig +trace www.wikipedia.org
```

Identify the three hops: root servers, the `.org` servers, and Wikipedia's authoritative servers. Then look up other record types and say what each is for:

```bash
dig AAAA www.wikipedia.org +short
dig TXT wikipedia.org +short
dig -x 1.1.1.1 +short          # a reverse (PTR) lookup
```

### Part B. Which resolver does each device use? (75 min)

Find your tailnet name on the admin console's [DNS page](https://console.tailscale.com/admin/dns). It looks like `tail1234a.ts.net`. Confirm MagicDNS is enabled there.

On each device, record (a) the resolver used for ordinary names, and (b) the resolver used for `ts.net` names.

| Device | Commands |
| --- | --- |
| MacBook | `scutil --dns` (look for a resolver entry whose domain is your tailnet name, and note its nameserver); `tailscale dns status` |
| HP laptop | `resolvectl status` (find the `tailscale0` link and its DNS domain); `cat /etc/resolv.conf`; `tailscale dns status` |
| Windows | `Get-DnsClientServerAddress -AddressFamily IPv4`; `Get-DnsClientNrptPolicy` (the rule that sends `ts.net` to Tailscale); `tailscale dns status` |
| iPhone | Tailscale app, settings, DNS |

Then test both paths from the MacBook:

```bash
dig @100.100.100.100 <vps-hostname>.<tailnet-name>.ts.net +short
dig @1.1.1.1 <vps-hostname>.<tailnet-name>.ts.net +short
tailscale dns query <vps-hostname>.<tailnet-name>.ts.net
ping -c 2 <vps-hostname>
```

The first returns the VPS's Tailscale address. The second returns nothing: the public internet does not know your device names. The last line works with only the short name because Tailscale adds your tailnet name as a search domain. From now on, use names rather than addresses in SSH: `ssh <user>@<vps-hostname>`.

Draw a small diagram for one device showing an application's question going to the OS resolver and from there to either `100.100.100.100` or the network's resolver, depending on the name.

### Part C. Break and fix DNS on one device (30 min)

On the HP laptop:

```bash
sudo tailscale set --accept-dns=false
resolvectl status
ping -c 2 <vps-hostname>
ping -c 2 <vps-tailscale-ip>
```

The name fails and the address works. This tells you the fault is at the DNS layer, with the path below it intact. Recognizing that pattern will save you hours over the course. Restore the setting:

```bash
sudo tailscale set --accept-dns=true
```

### Part D. One filtering resolver for every device (90 min)

You will send all DNS from every tailnet device through a filtering resolver. The steps below use NextDNS; Control D works the same way and its docs page is linked above. Both have free tiers with a monthly query limit.

1. Create a NextDNS account and a profile at https://my.nextdns.io. On the profile's Security and Privacy tabs, turn on the default threat-intelligence feeds and one blocklist.
2. On the profile's Denylist tab, add `example.org`. This gives you a harmless domain that you know is blocked.
3. Before changing anything, record the baseline on the MacBook: `dig example.org +short` returns an address.
4. In the Tailscale admin console's DNS page, under Nameservers, choose **Add nameserver**, then **NextDNS**, and enter the IPv6 endpoint address shown on your NextDNS profile's Setup tab. Save.
5. Turn on **Override DNS servers**.
6. Test on the MacBook:

   ```bash
   tailscale dns status
   dig example.org +short
   dig www.wikipedia.org +short
   ```

   The first lookup should now return a blocked answer (`0.0.0.0` or nothing) and the second should work. Open https://test.nextdns.io; it reports whether your queries are reaching your profile.
7. Put the iPhone on cellular with Tailscale connected and load `example.org` in a browser. It fails. Disconnect Tailscale and reload: it works. The filter follows the tailnet, not the network.
8. Open the NextDNS Logs tab. You will see queries labeled with your device names, because Tailscale shares device name, OS, and Tailscale IP with NextDNS by default. Read the "What information is shared" section of the Tailscale docs page and decide whether to leave that on. Record your decision and reason.
9. Remove `example.org` from the denylist when you are done.

### Part E. Who can see what? (30 min)

Fill in this table for three configurations: (1) Tailscale off, on home Wi-Fi; (2) Tailscale on, no override; (3) Tailscale on, override to NextDNS.

| Who | Can see the names you look up? | Can alter the answers? |
| --- | --- | --- |
| Others on the local network | | |
| Your ISP or carrier | | |
| The resolver operator | | |
| Tailscale | | |

Give one sentence of reasoning for each cell you are unsure of.

## Stretch

- **Pi-hole with a fallback.** Run Pi-hole on the Raspberry Pi and add the Pi's Tailscale address as a global nameserver, following [Block ads on all your devices](https://tailscale.com/docs/solutions/block-ads-all-devices-anywhere-using-raspberry-pi) and the video [Adblock for your Tailnet with Pihole](https://www.youtube.com/watch?v=0gUy05u763Y). Keep NextDNS as a second nameserver. Then unplug the Pi and measure what happens to lookups.
- **Per-device profiles.** Create a second NextDNS profile and assign it to one device with a `nodeAttrs` entry in the policy file. You will work with the policy file properly next week.

## Writing

**Lab 4 report.** Include the resolver map from Part B with your diagram, the output from Part C, the before-and-after lookups from Part D, and the completed table from Part E.

**Journal entry 4** (200 words). You have just chosen a company to receive every domain name your devices look up. How did you decide to trust it? What would change your mind?

## Self-check

1. `ping vps` works but `dig vps` returns nothing. Why might both be correct?
2. Where does `100.100.100.100` physically run, and why can no other device reach your copy of it?
3. A name fails to resolve but its IP address answers pings. Which layers have you ruled out?
4. With the override on, your Pi is the only global nameserver and it loses power. What happens on your iPhone on cellular?
5. DNS over HTTPS hides your lookups from whom, and not from whom?
