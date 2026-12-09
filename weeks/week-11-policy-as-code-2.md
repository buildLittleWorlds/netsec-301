# Week 11: Policy as code II: grants and segmentation

**Time:** about 9 hours (2.5 reading and video, 5 lab, 1.5 writing)
**Devices:** all six; the MacBook for editing

Since Week 5 your policy has said one thing: people's devices may reach everything, and servers may start nothing. That stopped a compromised server from reaching your laptops. It does nothing about a compromised laptop or phone, which can still reach every port on every machine you own. This week you replace the broad grant with narrow ones, each naming who needs what. You will write the tests first and watch them fail, then change the policy until they pass. You will also make the VPS a peer relay, which shows that a grant can carry a permission other than network access.

## You will learn to

- Inventory the connections a network needs before writing rules for it.
- Explain least privilege, segmentation, and lateral movement.
- Write grants scoped by source, destination, protocol, and port, using `hosts` aliases for readable names.
- Use deny tests as a specification, written before the change they check.
- Migrate a live policy in stages without cutting yourself off.
- Explain the difference between a network capability and an application capability in a grant.
- Configure a peer relay and verify that traffic uses it.

## Concepts

**Least privilege.** Give each party the access its job needs and no more. The idea is older than the internet: Saltzer and Schroeder set it out in 1975 with a companion principle, fail-safe defaults, meaning that access is refused unless a rule permits it. Tailscale's policy language is built on both.

**Lateral movement.** Attackers rarely land on the machine they want. They compromise whatever is easiest, often a phone or a laptop through its browser, and then move sideways to something valuable. A flat network, where everything can reach everything, makes the second step free. Segmentation divides a network so that each step needs a permission someone decided to grant.

**Starting from flows.** A good policy starts from a list of the connections that have a reason to exist: who starts each one, to which device, on which port. Anything not on the list is denied by default. Writing that list is the real work this week; turning it into JSON is quick.

**Naming devices.** Your own devices all belong to one user, so `autogroup:member` cannot tell the MacBook from the iPhone. The `hosts` section gives a name to an address, and a grant can use the name as a source or a destination. Tailscale addresses are stable for the life of a device, which makes this workable on a small tailnet. In an organization you would use groups of people and device posture instead; the principle is the same.

**Two kinds of capability.** A grant's `ip` field gives network access: protocols and ports. Its `app` field gives an application-level permission that some piece of software interprets. Peer relays use the second kind. A device granted `tailscale.com/cap/relay` on the VPS may ask the VPS to relay its packets; it gains no ability to open a connection to the VPS's ports.

**Peer relays.** When two devices cannot connect directly, their traffic goes through Tailscale's DERP servers, which are shared and limited in speed (Week 3). A peer relay is one of your own devices, with a reachable UDP port, that relays instead. The traffic stays end-to-end encrypted; the relay sees only WireGuard packets.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| Saltzer and Schroeder, [The Protection of Information in Computer Systems](https://www.cs.virginia.edu/~evans/cs551/saltzer/) (1975), section I.A.3, "Design Principles" | 25 min | Eight principles in two pages. Note which ones you have already applied in this course. |
| Tailscale, [Zero Trust Webinar Series: Part Two (Least Privileged Access)](https://www.youtube.com/watch?v=WB8uTiD6JTo), first 25 minutes | 25 min | The vendor's framing of the same ideas |
| Tailscale, [Migrate from Tailscale ACLs to Grants Without Breaking Access](https://www.youtube.com/watch?v=K156kba-OqU) | 15 min | A staged migration like the one in Part C |
| Tailscale docs, [Grants syntax](https://tailscale.com/docs/reference/syntax/grants): source and destination selectors, network layer capabilities, application layer capabilities | 30 min | The reference for everything you write this week |
| Tailscale docs, [Targets and selectors](https://tailscale.com/docs/reference/targets-and-selectors), including "Restrictions" | 15 min | What can appear in `src` and `dst` |
| Tailscale docs, policy syntax: [Hosts](https://tailscale.com/docs/reference/syntax/policy-file#hosts) and [Tests](https://tailscale.com/docs/reference/syntax/policy-file#tests) (review) | 10 min | Names and assertions |
| Tailscale, [Get full line speed with Tailscale Peer Relays](https://www.youtube.com/watch?v=wkBSjT1hO6k) and the docs page [Peer relays](https://tailscale.com/docs/features/peer-relay) | 25 min | The relay you will build in Part E |
| Tailscale docs, [Connection types](https://tailscale.com/docs/reference/connection-types) | 10 min | Direct, peer-relayed, and DERP-relayed compared |

## Core lab: from allow-all to least privilege

> **Recovery box.**
>
> - A policy mistake this week can block SSH to every server at once. The admin console's policy editor is not affected by the policy, so you can always paste the last good version back. Commit before every save so that a last good version exists.
> - Migrate in the order given: add the narrow grants while the broad one is still there, test, and only then remove the broad one.
> - The Hostinger Web Console and the Pi's keyboard do not depend on the policy.
> - Tailscale SSH needs both a network grant for port 22 and an `ssh` rule (Week 7). Leave the `ssh` and `sshTests` sections alone this week.

### Part A. Inventory the flows (45 min)

1. Record every device's Tailscale address: `tailscale status` on the MacBook lists them all.
2. In your notes, make a table of the connections you have a reason to keep. Start from this one and change it to match how you work.

   | From | To | Port | Why |
   | --- | --- | --- | --- |
   | MacBook, HP laptop | VPS, Pi | TCP 22 | Administration |
   | MacBook | HP laptop | TCP 22 | Administration |
   | MacBook, HP laptop | Home router | TCP 80, 443 | Admin page, through the Pi's subnet route |
   | Every personal device | Internet | all | Exit nodes |
   | Every personal device | VPS | TCP and UDP 53 | App connector name lookups |
   | MacBook | Windows desktop | (Week 12) | Remote desktop |

3. For each device, write one sentence on what an attacker who controlled it could reach today, under the Week 5 policy. Then write what they could reach under your table. The difference is what this week buys.
4. Notice what is absent: the iPhone starts no connections to your other devices, and the Windows desktop starts none at all. If that is wrong for you, add a row and a reason.

### Part B. Write the specification first (45 min)

1. Add a `hosts` section to the policy file with your real addresses:

   ```json
   "hosts": {
     "macbook": "100.x.y.z",
     "hp": "100.x.y.z",
     "winbox": "100.x.y.z",
     "iphone": "100.x.y.z",
     "home-router": "<router-lan-ip>",
   },
   ```

2. Replace the `tests` section with tests that describe the table. Leave `sshTests` as it is.

   ```json
   "tests": [
     // Admin workstations can do their job.
     {"src": "macbook", "accept": ["tag:vps:22", "tag:homelab:22", "hp:22", "home-router:443"]},
     {"src": "hp", "accept": ["tag:vps:22", "tag:homelab:22"]},
     {"src": "iphone", "proto": "udp", "accept": ["tag:vps:53"]},

     // The phone and the Windows desktop administer nothing.
     {"src": "iphone", "deny": ["tag:vps:22", "tag:homelab:22", "macbook:22", "hp:22", "home-router:443"]},
     {"src": "winbox", "deny": ["tag:vps:22", "tag:homelab:22", "macbook:22", "hp:22"]},
     {"src": "hp", "deny": ["macbook:22"]},

     // Servers start nothing (unchanged in meaning from Week 5).
     {"src": "tag:vps", "deny": ["macbook:22", "hp:22", "winbox:3389", "tag:homelab:22"]},
     {"src": "tag:homelab", "deny": ["macbook:22", "hp:22", "winbox:3389", "tag:vps:22"]},
   ],
   ```

3. Paste the file into the console and try to save. The save is rejected: the three deny tests under "administer nothing" fail, because the broad grant still allows what they forbid. Copy the error into your report. The test file now states where you are going, and the console has confirmed you are not there yet. Do not commit a policy the console rejected.

### Part C. Migrate in stages (75 min)

1. Temporarily comment out the failing deny tests (the three lines under "administer nothing"). Add the narrow grants beneath the broad one, which stays for now:

   ```json
   "grants": [
     // TEMPORARY: the Week 5 allow-all for people's devices. Removed in step 4.
     {"src": ["autogroup:member"], "dst": ["*"], "ip": ["*"]},

     // Admin workstations administer the servers.
     {"src": ["macbook", "hp"], "dst": ["tag:vps", "tag:homelab"], "ip": ["tcp:22", "icmp:*"]},
     // The MacBook administers the HP laptop.
     {"src": ["macbook"], "dst": ["hp"], "ip": ["tcp:22", "icmp:*"]},
     // Admin workstations reach the router's admin page through the subnet route.
     {"src": ["macbook", "hp"], "dst": ["home-router"], "ip": ["tcp:80", "tcp:443", "icmp:*"]},
     // Every personal device may use exit nodes and the connector's DNS.
     {"src": ["autogroup:member"], "dst": ["autogroup:internet"], "ip": ["*"]},
     {"src": ["autogroup:member"], "dst": ["tag:vps"], "ip": ["tcp:53", "udp:53"]},
   ],
   ```

2. Save in the console and commit ("Add scoped grants beside allow-all").
3. Open an SSH session to the VPS and one to the Pi, and leave them open.
4. Delete the temporary allow-all grant and restore the three deny tests. Save. If the save succeeds, every test passes, including the ones that failed in Part B. Commit with a message that says the allow-all grant is gone.
5. Verify from the devices themselves; a passing test is a claim about the policy, and you also want evidence from the network. From a new terminal on the MacBook:

   ```bash
   ssh <user>@<vps-hostname> hostname
   ssh <user>@<pi-hostname> hostname
   nc -vz -w 3 <hp-hostname> 22
   ```

   On the Windows desktop, in PowerShell, these should fail:

   ```powershell
   Test-NetConnection <vps-hostname> -Port 22
   Test-NetConnection <macbook-hostname> -Port 22
   ```

   On the iPhone, on cellular, try the router's admin page that loaded in Week 8. It should no longer load. Then select the Pi as an exit node and confirm ordinary browsing still works.
6. If something you need has stopped working, do not put the broad grant back. Find the flow, add a row to your table with a reason, add a grant and a test for it, and commit. Record each of these in your report; they are the flows your inventory missed.

### Part D. Probe the result (45 min)

1. Tether the MacBook to the hotspot and scan the Pi and the VPS across the tailnet:

   ```bash
   nmap -Pn --top-ports 100 <pi-tailscale-ip>
   nmap -Pn --top-ports 100 <vps-tailscale-ip>
   ```

   Compare with your Week 6 scan of the VPS's Tailscale address. Ports that were open then and are filtered now were closed by the policy alone; nothing changed on the servers.
2. On the VPS, run `sudo ss -tlpn` and find a service that is listening on the Tailscale address but that your scan showed as filtered. Two layers now disagree on purpose: the host would accept the connection, and the policy does not let it arrive. Name one situation where each layer would save you from a mistake in the other.
3. Test a rule you have not written. Predict whether the HP laptop can ping the iPhone, then check with `ping -c 3 <iphone-tailscale-ip>` and with `tailscale ping <iphone-hostname>`. Explain both results (Week 5, Part C).
4. Try Taildrop from the MacBook to the iPhone, and MagicDNS lookups from every device. Record what your narrow policy did and did not affect.

### Part E. The VPS as a peer relay (60 min)

1. On the VPS, choose a UDP port for relaying, open it, and turn the relay on:

   ```bash
   sudo ufw allow 40000/udp comment 'Tailscale peer relay'
   sudo tailscale set --relay-server-port=40000
   ```

2. Add a grant that lets your devices and the Pi use it. This grant has an `app` field and no `ip` field:

   ```json
   // These devices may relay through the VPS. This gives no access to its ports.
   {
     "src": ["autogroup:member", "tag:homelab"],
     "dst": ["tag:vps"],
     "app": {"tailscale.com/cap/relay": []},
   },
   ```

   Save. The tests still pass, including the one that says `tag:homelab` cannot reach `tag:vps:22`. Explain why in your report, then commit.
3. Find a pair of devices that cannot connect directly. Your Week 3 results tell you which pairs were relayed through DERP; the MacBook on the hotspot and the Pi at home is a likely one. Check the path:

   ```bash
   tailscale ping -c 10 <pi-hostname>
   tailscale status | grep -i relay
   ```

   A path through your relay names it in place of a DERP region. Record the latency and repeat the timed transfer from the midterm's Drill 3 over this path.
4. If every pair of your devices connects directly, the relay has nothing to do. Record that, with the `tailscale ping` output showing direct paths, and say which network conditions would bring the relay into use.
5. Compare with your midterm numbers for the DERP-relayed path. Then run the outside scan of the VPS once more and account for anything new. A UDP relay port will not appear in a TCP scan; check it with `sudo ss -ulpn` on the VPS.

## Stretch

- **Route filtering.** Read [Route filtering with via](https://tailscale.com/docs/features/access-control/grants/grants-via). Write a grant that lets the HP laptop reach `autogroup:internet` only through the Pi, so it can use the home exit node and not the VPS. Test it.
- **Moving off raw addresses.** Rewrite the `hosts`-based grants for a tailnet with three people: you as admin, a family member, and a guest. Use `groups`. You do not need to apply it; write it as `policy/three-person.hujson` and explain each grant.
- **The visual editor.** Open your policy in the console's visual editor and compare what it shows with your file. What is easier to see there, and what is lost?

## Writing

**Lab 11 report.** Include the flow table with its reasons, the rejected-save error from Part B, the final policy file, the verification evidence from Part C including any flows you had to add, the two scans from Part D, and the relay measurements from Part E.

**Journal entry 11** (200 words). You wrote the tests before the grants. Describe a kind of writing or work you know well where stating the criteria for success before starting changes what gets made. What is the equivalent there of a test that fails at first?

## Self-check

1. Under the Week 5 policy, malware on your iPhone could attempt SSH to the VPS. What exactly stops that connection now, and on which device is the decision enforced?
2. Why were the narrow grants added before the broad grant was removed?
3. A grant has `"app": {"tailscale.com/cap/relay": []}` and no `ip` field. What can its sources do to its destination, and what can they not do?
4. The policy uses `hosts` aliases for your personal devices. What breaks if you replace the MacBook, and what would you edit?
5. `nmap` shows port 22 filtered on the Pi's Tailscale address from the iPhone's point of view, yet `sshd` is running and listening. Which layer is refusing, and how would you prove it?
