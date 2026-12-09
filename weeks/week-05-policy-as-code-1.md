# Week 5: Policy as code I: tags, Git, and audit logs

**Time:** about 9 hours (2.5 reading and video, 5 lab, 1.5 writing)
**Devices:** MacBook for editing; VPS and Raspberry Pi get tags; all devices for testing

Until now every device on your tailnet could reach every other device on every port. That is the default policy, and it is the reason nothing has been blocked so far. This week you take ownership of the file that decides who may talk to whom. You will keep it in Git, give your two servers identities of their own, write a first real restriction, and write tests that stop you from breaking the policy by accident. Later weeks add to this file almost every week, so the habits formed here matter more than the rules themselves.

## You will learn to

- Distinguish authentication (who are you?) from authorization (what may you do?).
- Explain default-deny and least privilege, and connect them to the idea of zero trust.
- Read and edit the tailnet policy file, including `tagOwners`, `grants`, and `tests`.
- Explain why servers get tags instead of belonging to a person, and what changes when a device is tagged.
- Version a policy in Git and use tests to catch regressions before they take effect.
- Read an audit log and reconstruct who changed what.

## Concepts

**Authentication and authorization.** Signing in through your identity provider proves who you are. It says nothing about what you may reach. That second question is answered by the policy file, which the coordination server compiles and sends to every device; each device then enforces it on incoming packets.

**Default-deny.** The policy lists what is allowed. Anything not listed is denied. There is no "deny" rule to write: you deny by not granting. The starting policy contains one grant that allows everything, so removing or narrowing that grant is how restriction begins.

**Zero trust.** The older model of network security trusted anything inside the office network. Zero trust drops that assumption: every connection is authorized on the identity of the user and device making it, wherever it comes from. NIST's definition (this week's reading) is the standard reference. In your tailnet, the practical meaning is that being on the tailnet should not by itself let a device reach anything.

**Tags.** A laptop belongs to a person, and its access follows that person. A server should not: if the VPS is "yours," it inherits everything you may do, and it leaves the network if your account does. A tag gives a device an identity of its own. Tagging a device removes its user ownership and disables its key expiry by default, which suits a machine nobody sits at. Tags must be declared in `tagOwners` before they can be used. One side effect to know: Taildrop cannot send files to or from tagged devices.

**Policy as code.** The policy file is text (HuJSON: JSON with comments and trailing commas). Text can be versioned, reviewed, and tested. The `tests` section lets you state facts that must stay true, such as "the VPS can never open a connection to my laptop." If a later edit breaks one, the save is rejected.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| NIST SP 800-207, [Zero Trust Architecture](https://csrc.nist.gov/pubs/sp/800/207/final), section 2 (pages 4 to 8 of the PDF) | 25 min | The tenets, from the standard itself. Notice how a standards document makes claims. |
| Tailscale docs, [Tailnet policy file](https://tailscale.com/docs/features/tailnet-policy-file) | 15 min | What the file is and how it is edited |
| Tailscale docs, [Grants vs. ACLs](https://tailscale.com/docs/reference/grants-vs-acls) and [Grants syntax](https://tailscale.com/docs/reference/syntax/grants), through "Destination selectors" | 25 min | Grants are the current syntax; older tutorials use ACLs |
| Tailscale docs, [Tags](https://tailscale.com/docs/features/tags) | 15 min | What tagging changes |
| Tailscale docs, policy syntax: [Tests](https://tailscale.com/docs/reference/syntax/policy-file#tests) | 10 min | The assertions you will write |
| Tailscale, [ACLs 101](https://www.youtube.com/watch?v=Jn8_Sh4r8d4) | 25 min | Uses the older ACL syntax; the ideas carry over |
| Tailscale, [What are ACL tags?](https://www.youtube.com/watch?v=xKfBeaEUvWk) | 5 min | Tags in brief |
| Tailscale docs, [Configuration audit logging](https://tailscale.com/docs/features/logging/audit-logging) | 10 min | The record you will read in Part E |
| Tailscale blog, [RBAC like it was meant to be](https://tailscale.com/blog/rbac-like-it-was-meant-to-be) | 20 min | An argument for this style of access control; read it critically |

## Core lab: own the policy

> **Recovery box.** A bad policy can block SSH to the VPS and Pi over the tailnet. Three protections: (1) the admin console's policy editor works from any browser regardless of what the policy says, so you can always paste the last good version back; (2) the last good version is in Git, because you commit before every change; (3) the VPS still has public SSH and the Hostinger Web Console, and the Pi is still reachable from the Windows desktop. Do not close public SSH until Week 6.

### Part A. Put the policy under version control (30 min)

1. Open the admin console's **Access controls** page and switch to the JSON editor. Read the whole file. Find the grant that allows everything:

   ```json
   {"src": ["*"], "dst": ["*"], "ip": ["*"]}
   ```

2. Copy the full file into `policy/policy.hujson` in your lab notebook on the MacBook. Commit it with the message "Policy as found."
3. From now on the workflow is always the same: edit the file in your notebook, paste it into the console editor, save, and commit with a message saying what changed and why. If the console rejects the save, fix the file before committing.

### Part B. Give the servers their own identities (60 min)

1. In your policy file, add a `tagOwners` section. An empty list means tailnet admins may assign the tag.

   ```json
   "tagOwners": {
     "tag:homelab": [],
     "tag:vps": [],
   },
   ```

   Save in the console and commit.
2. Before tagging, record the VPS's current identity. On the VPS:

   ```bash
   tailscale status --json | jq '.Self | {HostName, UserID, Tags, KeyExpiry}'
   tailscale whois $(tailscale ip -4)
   ```

3. In the admin console's Machines page, open the menu for the VPS, choose **Edit tags**, and add `tag:vps`. Do the same for the Raspberry Pi with `tag:homelab`.
4. Repeat the commands from step 2. Record what changed: the owner, the tags, and the key expiry. In the Machines list, the servers now show their tag where your name used to be.
5. Confirm nothing broke: from the MacBook, `ssh <user>@<vps-hostname>` and `ssh <user>@<pi-hostname>`.

### Part C. A first restriction: servers may not start connections (75 min)

Your VPS is on the public internet and is the device most likely to be compromised. Your Pi runs services. Neither has any reason to open connections to your laptops. Under the allow-all policy, an attacker who took over the VPS could reach every port on every device you own. You will remove that possibility with one change: only people's devices may start connections.

1. Replace the allow-all grant. Keep any other sections your file already has (for example `ssh`), and use your own login in place of `you@example.com`.

   ```json
   {
     "tagOwners": {
       "tag:homelab": [],
       "tag:vps": [],
     },

     "grants": [
       // People's devices may reach everything on the tailnet.
       // Tagged servers appear in no "src", so they may start nothing.
       {"src": ["autogroup:member"], "dst": ["*"], "ip": ["*"]},
     ],

     "tests": [
       // Must stay true: I can administer both servers.
       {"src": "you@example.com", "accept": ["tag:vps:22", "tag:homelab:22"]},
       // Must stay true: servers cannot reach my devices or each other.
       {"src": "tag:vps", "deny": ["you@example.com:22", "tag:homelab:22"]},
       {"src": "tag:homelab", "deny": ["you@example.com:22", "tag:vps:22"]},
     ],
   }
   ```

2. Save in the console. If the tests pass, the save succeeds. Commit with a message that states the rule in a sentence.
3. Verify from both directions.
   - From the MacBook: `ssh <user>@<vps-hostname>` still works, and `ping -c 3 <vps-hostname>` gets replies.
   - On the VPS: `ping -c 3 <macbook-hostname>` and `nc -vz -w 3 <macbook-hostname> 22`. Both should fail or time out.
4. Explain two things in your report. First, the MacBook's pings got replies even though the VPS "cannot reach" the MacBook; what does that tell you about how the rule treats replies to a connection? Second, run `tailscale ping <macbook-hostname>` on the VPS. It succeeds. Read the [ping types](https://tailscale.com/docs/reference/ping-types) page and explain why this command tests the path and not the policy. Remember this in later weeks when you need to check a rule: use `ping` or `nc`.

### Part D. Watch a test save you (30 min)

1. Pretend you need the VPS to push backups to the Pi, and add this grant without thinking about the tests:

   ```json
   {"src": ["tag:vps"], "dst": ["tag:homelab"], "ip": ["*"]},
   ```

2. Try to save. The console rejects the policy and names the failing test. Copy the error into your report.
3. Decide what a careful administrator would do. If the access really is needed, the grant should name the one port required and the test should change to match, in the same commit, with a message explaining the decision. Write that narrower grant and the revised test in your report, then **discard the change** and leave the Part C policy in place.

### Part E. Read the record (45 min)

Open the admin console's [Logs](https://console.tailscale.com/admin/logs) page. Configuration audit logs are kept for 90 days.

1. Find the entries for today's policy saves and tag changes. For each, note the timestamp, action, actor, and target.
2. Scroll back to Weeks 1 and 2. Find where you turned on device approval, each device you approved, and the HP laptop's reauthentication.
3. Write a one-paragraph narrative of your tailnet's history using only the log as your source. Then note one thing you did that the log does not show. No log records everything; knowing what yours omits is part of using it.
4. Compare with `git log --oneline policy/policy.hujson`. Which record better explains why each change was made?

## Stretch

- **GitOps.** Follow [GitOps for Tailscale with GitHub Actions](https://tailscale.com/docs/integrations/github/gitops) so that a pull request tests the policy and a merge applies it. Store the credential as a GitHub Actions secret, never in the repository. Once this is on, stop editing in the console, or the two will drift apart.
- **Secret scanning.** Read [Tailscale secret scanning](https://tailscale.com/docs/integrations/secret-scanning) and the video [GitHub secret scanning now available for Tailscale secrets](https://www.youtube.com/watch?v=IyHu-ey9w9o). Explain what would happen if you committed an auth key to a public repository.

## Writing

**Lab 5 report.** Include the before-and-after identity output from Part B, the final policy file, evidence for both directions in Part C with your two explanations, the rejected-save error from Part D with your narrower grant, and the log narrative from Part E.

**Journal entry 5** (200 words). NIST lists tenets of zero trust. Pick one and say how far your tailnet now satisfies it, with one piece of evidence. Then name the tenet your setup is furthest from.

## Self-check

1. The policy contains no rule mentioning the Windows desktop. Can the VPS reach it? Why?
2. Why does tagging a server disable its key expiry, and why is that acceptable for a server when it would not be for a laptop?
3. A grant lets `autogroup:member` reach `tag:vps`. Your MacBook opens an SSH session to the VPS. Which rule lets the VPS's reply packets back in?
4. What happens when you save a policy in which a `deny` test is contradicted by a grant?
5. You find an audit-log entry showing a tag added to a device at 3 a.m. by an actor you do not recognize. What are your first three steps?
