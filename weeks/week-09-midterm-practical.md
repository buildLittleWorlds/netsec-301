# Week 9: Midterm practical

**Time:** about 9 hours (2.5 diagram, 4 drills, 2.5 writing)
**Devices:** all six
**Worth:** 15% of the course (100 points; rubric in `appendices/rubrics.md`)

There is no new material this week. The midterm asks two things: can you describe the network you have built, accurately and from evidence, and can you find a fault in it using a method instead of guesswork? Both parts are open-book. Your notes, your lab reports, and the documentation are all allowed, because that is how the work is done in practice.

One rule is specific to this week: during a drill, do not ask an AI assistant or another person to diagnose the fault. Looking up what a command does is fine. The diagnosis is the thing being assessed.

## What you will show

- An accurate picture of your tailnet at the network layer.
- The layered diagnostic method from `appendices/diagnostic-matrix.md`, applied under time pressure.
- Evidence-based reasoning: every conclusion tied to a command and its output.
- Clear writing about failure.

## Review before you start (about 1 hour, counted in the diagram time)

Reread `appendices/diagnostic-matrix.md` and the "what broke" sections of your own lab reports. Skim Tailscale's [basic network troubleshooting](https://tailscale.com/docs/reference/troubleshooting/basic-network-troubleshooting) page and the video [7 Essential Tailscale CLI Commands Every Admin Should Know](https://www.youtube.com/watch?v=k3NqliNGo6s) (15 min).

> **Recovery box.**
>
> - Take a Hostinger snapshot before Part 2, and have the Web Console tab open.
> - The fault script changes only forwarding, route advertisement, and two forwarding firewall rules on the Pi. It does not touch SSH. `undo` restores all three whatever state they are in.
> - Drill 3 changes `ufw` on the VPS. The exact undo commands are given with it. SSH over the tailnet keeps working throughout, through a relay.
> - Commit your policy file before you begin, so you can tell an injected fault from a change of your own.

## Part 1. Topology diagram (25 points)

Draw your network as it is today. Use [Mermaid](https://mermaid.js.org/) in a Markdown file (GitHub renders it), or Excalidraw or draw.io exported as an image. Save it as `labs/week-09/topology.md` or `topology.png`.

Gather the facts first; do not draw from memory. For each device run the commands that give you its LAN address, its Tailscale address, and its routes (your Week 1 baseline commands, plus `tailscale status` and `tailscale ip -4`). The diagram must show:

1. All six devices, each with hostname, OS, LAN address, and Tailscale address.
2. Identity: which devices are user-owned and which are tagged, with the tag.
3. The physical or wireless links, the home router, and the internet, with every NAT boundary marked.
4. The subnet route: which range, advertised by which device.
5. DNS: which resolver answers `ts.net` names and which answers everything else.
6. Firewall boundaries: where `ufw` runs and what it admits; what the tailnet policy allows, in one or two labeled arrows (who may start connections to whom).
7. The out-of-band recovery path for each remote device, drawn in a different line style.

Under the diagram, list the command that supplied each fact. A diagram whose facts cannot be traced to evidence loses marks even if it happens to be right.

## Part 2. Break-and-diagnose drills (60 points, 20 each)

For each drill, set a 45-minute timer. If the timer runs out, stop, write down what you have ruled out, and then reveal the fault. A well-documented unsolved drill can still earn most of the marks; an undocumented lucky fix cannot.

Record every drill in the same format:

| Step | Layer | Command | Result | What I concluded |
| --- | --- | --- | --- | --- |

Work from the bottom layer up, from two vantage points where you can (the MacBook tethered to the iPhone's hotspot, and the Pi or VPS itself). End each drill with the fix and a test proving the fix worked.

### Drills 1 and 2: hidden faults on the subnet router

The script `scripts/midterm-fault.sh` (in the course files) picks one of three faults at random and applies it to the Pi without telling you which. **Read the script before running it**, as you would any script you run with `sudo`. Reading it tells you the three possibilities; it does not tell you which one you will get, and telling them apart from evidence is the exercise.

1. Copy the script to the Pi, make it executable, and confirm everything works first: from the MacBook tethered to the hotspot, load your router's admin page through the subnet route.
2. On the Pi:

   ```bash
   sudo ./midterm-fault.sh break <lan-cidr> <router-lan-ip>
   ```

3. Start the timer. From the tethered MacBook, establish the symptom precisely: what works, what fails, and with what error or timeout. Then work up the layers.
4. When you have a diagnosis, write it down **before** checking. Then run `sudo ./midterm-fault.sh reveal`.
5. Fix the fault by hand if you can, then run `sudo ./midterm-fault.sh undo <lan-cidr> <router-lan-ip>` to be certain everything is restored. If the admin console shows the route waiting for approval, approve it again. Verify from the tethered MacBook.
6. Repeat for Drill 2. If the reveal shows the same fault as Drill 1, undo and run `break` again until it differs.

### Drill 3: a known fault, measured

This drill is not blind. You will block direct connections to the VPS and measure what the tailnet does about it.

1. Baseline, from the MacBook: run `tailscale ping -c 5 <vps-hostname>` and record the path and times. Start a file transfer you can time, for example:

   ```bash
   ssh <user>@<vps-hostname> 'head -c 50M /dev/urandom' | pv > /dev/null
   ```

   (Install `pv` with `brew install pv`, or use `time` and divide.) Record the rate.
2. On the VPS, block the UDP that direct connections need, then restart the client so existing flows are forgotten:

   ```bash
   sudo ufw delete allow 41641/udp
   sudo ufw deny out proto udp to any port 1024:65535
   sudo systemctl restart tailscaled
   ```

   Your SSH session will pause and resume, or drop; reconnect.
3. Diagnose it as if you did not know the cause. Run `tailscale netcheck` on the VPS and `tailscale ping` and `tailscale status` on the MacBook. Find the line in each that shows the problem. Repeat the timed transfer.
4. Restore, and prove it:

   ```bash
   sudo ufw delete deny out proto udp to any port 1024:65535
   sudo ufw allow 41641/udp comment 'Tailscale direct connections'
   sudo systemctl restart tailscaled
   sudo ufw status verbose
   ```

   Run `tailscale ping` again until the path is direct, and repeat the transfer once more.
5. Report the three measurements (before, relayed, after) as a table, with latency and throughput. Name the DERP region that carried your traffic.

## Part 3. Written analysis (15 points, about 600 words)

Compare the three drills.

1. For each fault: at which layer did it live, and at which layer did the first symptom appear? Were they the same?
2. Which single command gave you the most information in each drill? Which commands wasted your time?
3. In Drill 3, everything kept working, only slower. Is a failure that degrades service more dangerous or less dangerous than one that stops it? Argue from your measurements.
4. For each fault, name one check you could run automatically every hour that would have caught it. Keep this list; you will build the checks in Week 14.

## Submit

In `labs/week-09/`: the diagram with its evidence list, three drill logs, the measurement table, and the written analysis. Commit the policy file again even if unchanged, with a message noting the midterm is complete.

**Journal entry 9** (150 words). When a drill was going badly, what did you do? Be specific about the moment you were most tempted to guess.

## After the midterm

Confirm the network is whole before Week 10: the subnet route is approved and working from outside, `tailscale ping <vps-hostname>` is direct, `sudo ufw status verbose` on the VPS matches your Week 6 report, and `sudo iptables -L FORWARD -n` on the Pi shows no leftover DROP rules for your router.
