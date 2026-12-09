# Week 7: Identity and Tailscale SSH

**Time:** about 9 hours (2.5 reading and video, 4 lab, 2.5 writing; Memo 2 is due)
**Devices:** VPS, Raspberry Pi, HP laptop as SSH servers; MacBook as the client

You have been logging in to your servers with an SSH key that lives in a file on your MacBook. This week you look closely at how that works and what is weak about it, then switch the servers to Tailscale SSH, where the login is authorized by your tailnet identity and the policy file. The week ends with a case study: in October 2026 a researcher published vulnerabilities in Tailscale SSH itself. You will read the vendor's account and write about what the incident means for the choice you just made.

## You will learn to

- Describe how SSH authenticates both the server (host keys) and the user (keys or passwords).
- Explain the operational weaknesses of static SSH keys.
- Explain how an identity provider, single sign-on, and multi-factor authentication relate to each other.
- Enable Tailscale SSH and write `ssh` rules, including check mode for privileged logins.
- Write `sshTests` that pin down who may log in as whom.
- Read a vendor's security disclosure critically and decide what action it requires.

## Concepts

**Two authentications.** Every SSH connection proves two things. The server proves it is the right server by presenting a host key, which your client compares with the one it saved in `~/.ssh/known_hosts` the first time. Then you prove who you are, with a password or with a key whose public half sits in the server's `~/.ssh/authorized_keys`.

**What is weak about keys in files.** The key authenticates a file, not a person. Anyone who copies `~/.ssh/id_ed25519` is you until someone removes the matching line from every server, and nothing expires on its own. Organizations accumulate `authorized_keys` entries that nobody can account for. The first-connection prompt asking you to trust a host key is answered "yes" without checking by nearly everyone.

**Identity providers.** When you sign in to Tailscale you authenticate to an identity provider (Google, Microsoft, GitHub, or another), which vouches for you using the OIDC protocol. Your second factor lives there too. One account, well protected, replaces many separate credentials. It also concentrates risk: whoever controls that account controls your tailnet.

**Tailscale SSH.** When enabled on a host, the Tailscale client answers connections to port 22 on the host's Tailscale address itself, in place of `sshd`. The connection already carries a proven identity, because WireGuard authenticated the peer's node key and the coordination server tied that key to a user. So no user key is needed. The policy file's `ssh` section says which identities may log in to which hosts as which local users. Host keys are distributed by the coordination server, so the first-connection prompt goes away. Your `sshd` configuration and `authorized_keys` are untouched and still govern connections that do not arrive over the tailnet, which on your VPS now means only the Hostinger Web Console.

**Check mode.** An `ssh` rule with `"action": "check"` requires that you have re-authenticated with your identity provider recently (12 hours by default) before the login is allowed. It is meant for privileged accounts such as root.

**What you are trading.** You are replacing a widely audited program, OpenSSH, with a newer implementation, and moving authorization from files on each server to a central policy. That centralization brings convenience, revocation, and audit logs. The cost is dependence on one vendor's code and control plane. The case study shows that cost concretely.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| Tailscale, [What is Tailscale SSH?](https://www.youtube.com/watch?v=08clF9srJ2k) | 15 min | Overview and demo |
| Tailscale docs, [Tailscale SSH](https://tailscale.com/docs/features/tailscale-ssh): "How does it work?", "Configure Tailscale SSH", and "Limitations" | 35 min | The mechanism and its limits. Read "Limitations" closely. |
| Tailscale docs, policy syntax: [Tailscale SSH](https://tailscale.com/docs/reference/syntax/policy-file#tailscale-ssh) and [SSH tests](https://tailscale.com/docs/reference/syntax/policy-file#ssh-tests) | 15 min | The rules you will write |
| Cloudflare Learning Center, [What is an identity provider?](https://www.cloudflare.com/learning/access-management/what-is-an-identity-provider/) | 10 min | A neutral primer |
| Tailscale blog, [Tailscale SSH: Findings and fixes](https://tailscale.com/blog/tailscale-ssh-findings-fixes) (October 28, 2026) | 20 min | The case study. Read it twice: once for the facts, once for how it is written. |
| The four security bulletins linked from that post (TS-2026-014 to 017) | 25 min | The technical record |
| Tailscale docs, [Shared responsibility](https://tailscale.com/docs/concepts/shared-responsibility) | 10 min | What the vendor says is your job |
| Tailscale blog, [Rotate SSH keys](https://tailscale.com/blog/rotate-ssh-keys) | 15 min | The vendor's argument against static keys |

The researcher's original "Tailworm" report is worth reading beside the vendor's account. Search for it, and note how you judged whether the copy you found is the original.

## Core lab: from key files to identity

> **Recovery box.**
>
> - Turning on Tailscale SSH makes existing SSH sessions to that host's Tailscale address hang. Enable it on the VPS **from the Hostinger Web Console**, which does not travel over the tailnet. Doing so also proves your Week 6 emergency entrance still works.
> - If logins fail afterward, turn it off from the Web Console: `sudo tailscale set --ssh=false`. SSH over the tailnet then goes to `sshd` again, with your key.
> - Changing the `ssh` section of the policy replaces the default rule, and deleting the section disables Tailscale SSH for the whole tailnet. Commit the working policy first.
> - For the Pi, the fallback is its keyboard, or plain SSH to its LAN address from a device on your home network.

### Part A. Update first (20 min)

The fixes for the October 2026 findings are in version 1.104.4.

1. In the admin console's Machines page, read the Version column. An arrow beside a version means an update is waiting; a red arrow means a security update.
2. On each Linux device run `tailscale version`, and update if it is older than 1.104.4: `sudo tailscale update`. Update the Mac, Windows, and iPhone apps through their usual channels.
3. Record every device's version in your report. Checking versions before enabling a feature with a recent security history is part of the lab.

### Part B. Look at what you have been using (40 min)

On the MacBook:

```bash
ssh -v <user>@<vps-hostname> exit 2>&1 | grep -Ei 'host key|offering|authenticated|server accepts'
grep -c . ~/.ssh/known_hosts
ssh-keygen -lf ~/.ssh/id_ed25519.pub
```

On the VPS:

```bash
cat ~/.ssh/authorized_keys
sudo ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

Answer in your notes: which key proved the server's identity, and how did your MacBook know to trust it? Which key proved yours? If your MacBook were stolen tonight, which files on which machines would you have to edit, and how would you reach them?

### Part C. Write the SSH policy and its tests (50 min)

Add this to your policy file, replacing any existing `ssh` section. Use your login for `you@example.com` and your Linux account name for `<user>`. Named users are required here: `autogroup:nonroot` is intended for rules whose destination is `autogroup:self`.

```json
"ssh": [
  // My own devices: any non-root account, or root, after a recent sign-in.
  {
    "action": "check",
    "src": ["autogroup:member"],
    "dst": ["autogroup:self"],
    "users": ["autogroup:nonroot", "root"],
  },
  // Servers: my ordinary account without a prompt.
  {
    "action": "accept",
    "src": ["you@example.com"],
    "dst": ["tag:vps", "tag:homelab"],
    "users": ["<user>"],
  },
  // Servers: root only after re-authenticating within the last hour.
  {
    "action": "check",
    "checkPeriod": "1h",
    "src": ["you@example.com"],
    "dst": ["tag:vps", "tag:homelab"],
    "users": ["root"],
  },
],

"sshTests": [
  {
    "src": "you@example.com",
    "dst": ["tag:vps"],
    "accept": ["<user>"],
    "check": ["root"],
    "deny": ["ubuntu", "admin"],
  },
  // A server must never be able to SSH to another server.
  {
    "src": "tag:vps",
    "dst": ["tag:homelab"],
    "deny": ["<user>", "root"],
  },
],
```

Save it in the console. If a test fails, read the error and the "Order of evaluation" section of the SSH syntax page before changing anything: when an accept rule and a check rule both match a connection, the check rule wins. Fix the policy until the tests describe what you intend and pass, then commit.

Your Week 5 grant already lets your devices reach port 22 on the servers. A Tailscale SSH login needs both: a grant for the network connection and an `ssh` rule for the login.

### Part D. Turn it on (60 min)

1. **VPS, from the Hostinger Web Console:**

   ```bash
   sudo tailscale set --ssh
   ```

2. From the MacBook:

   ```bash
   ssh -v <user>@<vps-hostname> 2>&1 | grep -Ei 'authenticated|host key'
   ```

   Compare with Part B. The login succeeded using the method `none`: your key was never offered, because the tailnet connection already carried your identity. Confirm it by moving your key out of the way for one login:

   ```bash
   ssh -o IdentitiesOnly=yes -o IdentityFile=/dev/null <user>@<vps-hostname> whoami
   ```

3. Log in as root: `ssh root@<vps-hostname>`. You are sent to a browser to re-authenticate before the session opens. Log out, log in as root again, and note that no prompt appears inside the check period.
4. Try an account the policy does not allow: `ssh ubuntu@<vps-hostname>`. Record the refusal message.
5. **Raspberry Pi:** SSH in from the MacBook on home Wi-Fi to the Pi's LAN address (not over the tailnet), run `sudo tailscale set --ssh`, and repeat steps 2 to 4 from the MacBook.
6. **HP laptop:** at its keyboard, run `sudo tailscale set --ssh`. From the MacBook, `ssh <your-hp-username>@<hp-hostname>`. This login is governed by the first rule, so expect a check prompt.

### Part E. What changed on the server, and what did not (40 min)

On the VPS:

```bash
sudo ss -tlpn | grep ':22'
tailscale get ssh
journalctl -u tailscaled --since "1 hour ago" | grep -i ssh | tail -20
```

1. `sshd` is still running and still listening. Which connections does it now serve? Check your answer against your `ufw` rules from Week 6.
2. Where are your logins recorded now? Compare the `tailscaled` journal with `journalctl -u ssh`.
3. Now that the tailnet path no longer uses it, remove your MacBook's public key from `~/.ssh/authorized_keys` on the VPS. **Before you do**, work out what this changes for the Web Console (which logs in as root with its own temporary key) and whether you still have a second way in. Write your reasoning in the report, then make the change or decide not to, and defend the choice.
4. Run the revocation exercise from Part B again. If your MacBook were stolen tonight, what would you do now, and from where? Do it as a drill: in the admin console, find where you would remove the device, and stop short of clicking.

## Stretch

- Read [Tailscale SSH session recording](https://tailscale.com/docs/features/tailscale-ssh/tailscale-ssh-session-recording). Explain what recording adds to the audit log and what new sensitive data it creates.
- Read about [Tailscale SSH Console](https://tailscale.com/docs/features/tailscale-ssh/tailscale-ssh-console), which opens a session from the browser. Whose devices and accounts would you be trusting when you use it?
- **Persistent sessions.** Do stage 1 of the Rex track in `appendices/terminal-tooling.md`: sessions on the VPS and the Pi that survive a closed laptop, reached over the SSH you have just studied. Do it after the core lab.

## Writing

**Lab 7 report.** Include every device's version, the `ssh -v` comparison from Parts B and D, your final `ssh` and `sshTests` sections, the three login outcomes (accepted, checked, refused), and your Part E reasoning.

**Memo 2: the Tailworm incident** (600 to 800 words; rubric in `appendices/rubrics.md`). Your reader is a colleague who runs a small organization's servers, has heard "Tailscale SSH got hacked," and asks whether to keep using it. Using the vendor's post, the bulletins, and your own setup:

1. State precisely what was vulnerable and what an attacker needed before they could exploit it.
2. Explain which of your own controls would have limited the damage (the policy, check mode, tags, updates) and which would not.
3. Assess the disclosure itself. What does the post tell you, what does it leave out, and how does its wording handle responsibility? Quote at least two phrases and say what work each is doing.
4. Give a recommendation with conditions.

**Journal entry 7** (150 words). You enabled Tailscale SSH the same week you studied its vulnerabilities. How did reading the disclosure change how you did the lab?

## Self-check

1. In ordinary SSH, what does the host key protect you from, and why does the first connection weaken that protection?
2. Tailscale SSH logged you in with the method `none`. Why is that not a security hole?
3. Which two parts of the policy file must both allow an SSH login over the tailnet?
4. After this lab, which connections to the VPS are handled by `sshd`, and which by `tailscaled`?
5. The vendor's post says exploitation "requires an existing foothold on an authorized peer." Why does that matter for your tailnet in particular, given your Week 5 policy?
