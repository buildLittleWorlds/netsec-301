# Week 15: Capstone: trust and recovery

**Time:** about 10 hours (1.5 reading and video, 5 lab, 3.5 writing)
**Devices:** all six
**Worth:** disaster-recovery drill 10% and final report 15% of the course (rubric in `appendices/rubrics.md`); Memo 4 counts with the other memos

You have built a network, restricted it, published services on it, and taught it to report on itself. The last week asks two questions about the whole. What happens when part of it is lost? And what, in the end, are you trusting? You will audit the finished network, rehearse one real failure against a runbook you write beforehand, think through two failures you cannot rehearse, and optionally turn on Tailnet Lock, which removes one thing you have had to take on trust all term. Then you will write the network up.

## You will learn to

- Audit a small network against its own stated design.
- Write a runbook another person could follow, and test it by following it yourself.
- Run a recovery drill, time it, and write a blameless postmortem.
- Separate what a vendor's control plane can and cannot do to your network.
- Explain what Tailnet Lock protects against and what it costs to operate.
- Argue for a design in writing, with evidence, for a reader who was not there.

## Concepts

**Control plane and data plane.** Tailscale's coordination server (the control plane) tells each device who its peers are, what their public keys are, and what the policy allows. Your traffic (the data plane) goes directly between devices or through relays and is encrypted end to end; the coordination server never carries or sees it. That split determines what a control-plane failure costs you. If the server is unreachable, existing connections keep working, and nothing can change: no new devices, no policy edits, no key renewals.

**What you have been trusting.** Your private keys never leave your devices, so the coordination server cannot read your traffic. It does decide two things that your devices accept on its word: who your peers are, and what the policy says. A coordination server that was compromised or compelled could announce a peer you never added, and your devices would open tunnels to it. Device approval (Week 1) makes you confirm each new device, but the confirmation is recorded by the same server.

**Tailnet Lock.** With Tailnet Lock on, a new device's key must be signed by one of your own devices, called signing nodes, before any other device will talk to it. The signatures are checked by every device locally. The coordination server can no longer add a peer by itself. (The policy still comes from the server; the lock covers membership only.) The cost is operational: every new device needs a signature from a machine you hold, and turning the feature off requires a disablement secret that only you have. Lose the signing nodes and the secrets, and the tailnet cannot be recovered. Tailnet Lock and device approval cannot both be on.

**Recovery planning.** Two numbers frame any recovery plan: how long you can be without a thing, and how much recent work you can afford to lose. A backup you have never restored and a runbook you have never followed are both guesses. A drill turns one guess into a measurement.

**Blameless postmortems.** After a failure or a drill, write down what happened in order, what helped, what got in the way, and what you will change. The account describes actions and conditions, not culprits, including when the culprit is you. People who expect blame stop reporting what went wrong, and then the organization stops learning.

## Readings and videos (about 1.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| Tailscale docs, [What happens if the coordination server is down?](https://tailscale.com/docs/reference/coordination-server-down) and [Control and data planes](https://tailscale.com/docs/concepts/control-data-planes) | 15 min | What depends on the vendor from minute to minute |
| Tailscale, [Tailscale's Tailnet Lock Explained](https://www.youtube.com/watch?v=G6ReHlan2EA) | 15 min | Overview and demo |
| Tailscale docs, [Tailnet Lock](https://tailscale.com/docs/features/tailnet-lock): "How it works", "Enable", "Disable", and "Limitations" | 20 min | Required even if you skip Part D; you will write about the decision |
| Beyer et al., *Site Reliability Engineering*, chapter 15, [Postmortem Culture: Learning from Failure](https://sre.google/sre-book/postmortem-culture/) | 20 min | The form your debrief takes |
| Ken Thompson, [Reflections on Trusting Trust](https://www.cs.cmu.edu/~rdriley/487/papers/Thompson_1984_ReflectionsonTrustingTrust.pdf) (1984) | 20 min | Three pages on why trust in software always rests on something you did not check. Read it before Memo 4. |
| Tailscale docs, [Shared responsibility](https://tailscale.com/docs/concepts/shared-responsibility) (review from Week 7) | 5 min | The vendor's own line between its job and yours |

## Core lab: audit, drill, decide

> **Recovery box.**
>
> - The drill breaks something on purpose. Whichever scenario you chose, write down before you start the one action that returns you to today's state if the drill goes wrong (restore the snapshot, re-image from the backup, paste the committed policy), and confirm it is available.
> - Take a Hostinger snapshot and a fresh copy of the Pi's configuration today.
> - Part D is optional and has the only step in this course that can destroy the tailnet: losing every disablement secret while signing nodes are lost. Do not start Part D unless you will store the secrets in two separate places before doing anything else.

### Part A. Final audit (60 min)

Check the network against what you said it should be. Save the output of each step; it is the hardening evidence for the final report.

1. **Versions.** Every device's client version, from the console or the API query in Week 14. Update anything with an update waiting.
2. **Identity.** For each device: user-owned or tagged, key expiry date or "disabled," and whether that is what you intend.
3. **Policy.** The file in Git matches the console; every test passes on save; each grant has a comment giving its reason. Remove any grant whose reason you cannot state.
4. **Exposure.** From the MacBook on the hotspot: `nmap -Pn --top-ports 1000 <vps-public-ip>`. On each Linux host: `sudo ss -tulpn`, with every listener accounted for. On the VPS: `sudo ufw status verbose`. On the Windows desktop: the scoped remote-desktop rule from Week 12.
5. **Leftovers.** Look for things you added temporarily and forgot: `ufw` rules marked TEMPORARY, the `funnel` attribute, test containers, the fault script's state file, firewall rules from drills, old OAuth clients and auth keys on the console's Keys and Trust credentials pages.
6. **Health.** The last 24 hours of the health check's journal, with every `WARN` explained.
7. **Diagram.** Update your midterm topology diagram to the network as it is now: exit nodes, the peer relay, the services, the remote-desktop path.

### Part B. The drill (120 min)

Use the scenario from your Week 12 proposal. The scenarios, with the minimum that counts as carrying each out:

| Scenario | What you do |
| --- | --- |
| **The Pi's storage fails.** | Rebuild the Pi's role from your backups: on a spare SD card if you have one; otherwise remove the Pi from the tailnet in the console, run `sudo tailscale logout` on it, and treat its Tailscale state as gone. Restore until the subnet route, exit node, and health check all work again. |
| **The admin workstation is stolen.** | Working only from the HP laptop: remove the MacBook from the tailnet, find its last activity in the audit log, list every credential it held (SSH keys, Git access, the OAuth secret if it was ever there) and replace the ones you can. Then re-admit the MacBook as a new device and repair the policy so that every test passes. |
| **The VPS is locked out.** | Take a snapshot. Then remove the `ufw` rule that admits the tailnet, so that SSH over the tailnet fails. Recover through the Web Console. For full marks, also rehearse the worse case: restore the snapshot, and measure what was lost since it was taken. |
| **A signing node is lost** (only with Part D done first). | Treat one signing node as gone. From the other, remove its signing key, add a replacement signing node, and sign a new device. |

1. **Write the runbook first** and commit it as `labs/week-15/runbook.md` before you break anything. Numbered steps, exact commands, where each credential or backup is kept, and how you will know each step worked. Write it for someone else: a competent person who has not taken this course should be able to follow it.
2. **State your targets.** How long should recovery take? How much recent work may be lost?
3. **Run the drill** with a timer, following the runbook as written. When a step is wrong or missing, note the time and what you did instead; do not fix the runbook mid-drill.
4. **Verify.** Run the health check, the policy tests, and one end-to-end test from outside (the router's admin page from the tethered MacBook, or the notes service).
5. **Debrief** in the blameless form: a timeline with times, what went as planned, what did not, how the result compared with your targets, and the changes you then made to the runbook. Commit the revised runbook as a second commit so the difference is visible.

### Part C. Two failures you cannot rehearse (45 min)

Work these through on paper. They feed the reflection section of your final report.

1. **The coordination server is unreachable for a day.** Using the documentation, list what keeps working on your tailnet and what does not. Be specific to your setup: can you SSH to the VPS? Can the health check's API step run? What happens to a device that restarts during the outage? Then read [Client-side netmap caching](https://tailscale.com/docs/reference/client-side-netmap-caching), which lets a device come back up with the last peer list it had. It is opt-in, through a node attribute. Decide whether to enable it, and say why.
2. **You lose the account you sign in with.** Your identity provider locks the account, or someone else takes it over. Which of your devices keep working, and for how long? Who can now change your policy? What could you do today that would shorten the recovery: a second admin on the tailnet, recovery codes stored offline, a passkey? Do at least one of those things and record it.
3. For each of the two, name the party you are trusting and one thing you could verify about them.

### Part D. Optional: Tailnet Lock, with a tested way back (90 min)

Do this part only if you intend to keep operating the tailnet after the course. Reading about it is required; enabling it is not, and a well-argued decision not to enable it earns the same credit in the final report.

1. **Prepare.** Every device needs client version 1.46.1 or later. Choose two signing nodes that you control physically and use often: the MacBook and the HP laptop. Do not choose the VPS, which is your most exposed machine. Decide where the disablement secrets will live: your password manager, and a printed copy somewhere you would still have if your laptop bag were stolen.
2. **Turn off device approval.** The two features are mutually exclusive. In the console's Device management settings, turn approval off. Note what you are giving up and what replaces it.
3. **Enable.** On the same settings page choose **Enable Tailnet Lock**, add the two signing nodes, and decide whether to send a disablement secret to Tailscale support. Sending one means trusting the vendor with the power to turn the lock off; withholding it means nobody can help if you lose yours. Record your reasoning. Copy the `tailscale lock init` command the console builds and run it on the MacBook.
4. **Store the secrets now.** The command prints ten disablement secrets once. Put them in both places before touching anything else. Never put them in your lab notebook or a screenshot.
5. **Check.** `tailscale lock status` on every device that has a command line. All existing devices were signed when the lock was created.
6. **Admit a device the new way.** On the Windows desktop, run `tailscale logout` and sign in again. It appears in the console marked **Locked out**, and it cannot reach anything. On the MacBook, sign its key with the command the console offers for that device (`tailscale lock sign nodekey:...`). Confirm it is back, and that its `hosts` entry in the policy is still right.
7. **Find it in the record.** Tailnet Lock changes appear in the configuration audit log. Find the entries for enabling the lock and for the signature.
8. **Test the way back.** Use one disablement secret: `tailscale lock disable <secret>`. Confirm with `tailscale lock status`. A used secret is distributed to every device and should be treated as public. You now know that your stored secrets work and how long disabling takes.
9. **Decide.** Either run `tailscale lock init` again, which creates new secrets to store, or leave the lock off and turn device approval back on. Write down which and why.

### Part E. Close out (30 min)

1. Run the Part A exposure and health checks once more after the drill and any Part D changes.
2. Commit the final policy file, the health script and unit files, the runbook, and the diagram. Run a last check for secrets in the repository: `git log -p | grep -Ei 'tskey-|client_secret|disablement'` should print nothing that is a real value.
3. Decide what happens to this network after the course: which devices stay, who will read the health check, and when you will next test a restore. Put a date in your calendar.

## Stretch

- **Tailscale inside a program.** Watch [The subtle magic of embedding Tailscale into your services](https://www.youtube.com/watch?v=0unCayF_FCc) and read the [tsnet](https://tailscale.com/docs/features/tsnet) page. Describe a small teaching tool that would join a tailnet as its own device, and what that would save you compared with Week 13's approach.
- **Your tailnet as an identity provider.** Watch [Tsidp: A Native OIDC Identity Provider from Tailscale](https://www.youtube.com/watch?v=8vyHvvXwWNo). It is experimental. Explain what it would mean for the "lost account" scenario in Part C, in both directions.
- **Running the control plane yourself.** Read [Set up a custom coordination server](https://tailscale.com/docs/how-to/set-up-custom-coordination-server). Without building one, list what you would gain and what work you would take on.
- **Identity from the network, in someone else's design.** Stage 3 of the Rex track in `appendices/terminal-tooling.md` is a reading exercise on how Rex maps tailnet identities to system accounts, and on one way that mapping can silently fail.

## Writing

**Capstone final report** (150 points). One document, with evidence, in five sections that follow the rubric:

1. **Architecture.** The final diagram and a short description of each device's role and identity.
2. **Security model.** Your trust zones; the policy file with passing tests; for each grant, one sentence on why it is necessary. Say which Saltzer and Schroeder principles your design follows and where it falls short.
3. **Hardening evidence.** The Part A outputs, trimmed, each tied to a claim.
4. **Automation.** What the health check covers, one failure it has caught, and what it cannot see.
5. **Reflection.** What you now trust and do not trust about this system, including the vendor's control plane and your identity provider, drawing on Part C and on your Tailnet Lock decision. Give reasons a skeptical reader could check.

**Disaster-recovery drill** (100 points). The scenario and targets, both versions of the runbook, the timed record of the drill, and the debrief.

**Memo 4: what I would tell the next student** (600 to 800 words; rubric in `appendices/rubrics.md`). Your reader is a student in the humanities who is about to start this course and doubts they belong in it. Reread your Week 0 journal entry first. Tell them what the course asks, what you could not do in Week 0 that you can do now, where your earlier training helped more than you expected, and where it did not help. Use specific moments from your own labs as evidence. Be honest about what was hard.

There is no separate journal entry this week.

## Self-check

1. The coordination server is unreachable. Your MacBook already has a session open to the VPS, and your Pi restarts. What happens to each?
2. What attack does Tailnet Lock stop that device approval does not?
3. Why must the disablement secrets be stored somewhere other than on the signing nodes?
4. During the drill a runbook step turned out to be wrong. Why record that and continue, and fix the runbook only afterward?
5. Name one thing in your finished network that you are trusting without having verified it, and say what verifying it would take.
