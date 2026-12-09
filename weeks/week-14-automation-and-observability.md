# Week 14: Automation and observability

**Time:** about 9 hours (2 reading and video, 5.5 lab, 1.5 writing)
**Devices:** Raspberry Pi runs the checks; MacBook for development; VPS and the admin console as things to check

Every fault in the midterm was found because you went looking. Networks mostly fail when nobody is looking: a key expires, a route loses its approval after a rebuild, a firewall rule goes missing, an update sits uninstalled for months. This week you make the network report on itself. You will read the tailnet's state through Tailscale's API, run a script of health checks on a schedule, prove it catches the midterm faults, and add a check of your own. Along the way you will handle your first long-lived secret, which is where most automation goes wrong.

## You will learn to

- Call a web API from the command line with a token, and pick apart the JSON it returns with `jq`.
- Explain the difference between a full-access key and a scoped credential, and store a secret properly.
- Read and extend a shell script that uses exit codes to report results.
- Schedule a job with a systemd timer and read its results from the journal.
- Distinguish monitoring a cause from monitoring a symptom, and say what a check cannot see.
- Read counters and gauges from a client's metrics.

## Concepts

**APIs.** An API is a way for a program to ask a service what a person would otherwise look up in a web page. Tailscale's is typical: you send an HTTPS request to a URL that names what you want, with a token that says who you are, and you get JSON back. Everything in the admin console is available this way.

**Tokens and scopes.** An API access token from the console can do anything you can do, and expires within 90 days. An OAuth client is a better fit for a script: you choose its scopes, for example read-only access to the device list, and the script exchanges the client's secret for a token that lasts an hour. If the secret leaks, the damage is limited to those scopes. This is least privilege applied to a program.

**Secrets.** A secret in a script ends up in Git, and a secret in Git ends up public. Keep secrets in a separate file that only the account running the job can read, list that file in `.gitignore`, and commit an example file with the values blank. Know how you would revoke each secret and practice it once.

**Exit codes.** Every command finishes with a number: 0 for success, anything else for some kind of failure. Schedulers and other scripts act on that number without reading the output. A health check that prints "FAIL" and exits 0 has reported success.

**Scheduling.** On Linux, a systemd timer starts a service unit on a schedule, and the journal keeps the output of every run. Cron does the same job with less bookkeeping. macOS uses `launchd`, and Windows uses Task Scheduler.

**What to check.** A check can look for a cause ("is forwarding on?") or a symptom ("can I load the router's page from outside?"). Cause checks are cheap and precise but only catch the failures you thought of. Symptom checks catch failures you did not predict but need a vantage point outside the thing being tested. A check that runs on the Pi cannot tell you the Pi is off. Decide what each check proves and what it leaves unseen.

**Metrics.** A counter only goes up (bytes sent). A gauge goes up and down (routes approved). Collected over time, they show trends that a pass-or-fail check cannot, such as traffic drifting from direct paths to relayed ones.

## Readings and videos (about 2 hours)

| Item | Time | Why |
| --- | --- | --- |
| Beyer et al., *Site Reliability Engineering*, chapter 6, [Monitoring Distributed Systems](https://sre.google/sre-book/monitoring-distributed-systems/): through "The Four Golden Signals", plus "Symptoms Versus Causes" | 30 min | The standard account of what to monitor and why. Written for large systems; the reasoning applies to six devices. |
| Tailscale docs, [Tailscale API](https://tailscale.com/docs/reference/tailscale-api) and [OAuth clients](https://tailscale.com/docs/features/oauth-clients): the overview, scopes, and the token endpoint | 25 min | Authentication for scripts |
| Tailscale docs, [Key and secret management](https://tailscale.com/docs/reference/key-secret-management) | 15 min | The kinds of secret a tailnet has and how each expires |
| [jq manual](https://jqlang.org/manual/): "Basic filters" and "Types and Values" | 20 min | Enough `jq` to read the script |
| [`systemd.timer`](https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html) manual page: `OnCalendar=` and `Persistent=` | 10 min | The scheduler you will use |
| Tailscale docs, [Tailscale client metrics](https://tailscale.com/docs/reference/tailscale-client-metrics) | 10 min | What the client counts |
| Tailscale, [Configuration Audit Logging](https://www.youtube.com/watch?v=cW4_OCLABcc) | 10 min | The record of changes, which your checks complement |

## Core lab: a network that reports on itself

> **Recovery box.**
>
> - The health script only reads; it changes nothing. The risk this week is the secret. If the OAuth client's secret is ever pasted into a chat, a commit, or a screenshot, revoke the client on the console's Trust credentials page and make a new one. Do that once on purpose in Part B so that you know how.
> - Part D injects the midterm faults again. Use `midterm-fault.sh undo` afterward and run the Week 9 "After the midterm" checks.
> - Before you start, confirm your lab notebook's `.gitignore` contains the line `*.env` (Week 0). Add it and commit if it does not.

### Part A. Ask the client (40 min)

The client already knows a great deal. On the MacBook:

```bash
tailscale status --json | jq 'keys'
tailscale status --json | jq '{BackendState, Health, Self: (.Self | {HostName, Online, KeyExpiry})}'
tailscale status --json | jq -r '.Peer[] | [.HostName, .Online, .Relay, .CurAddr, (.KeyExpiry // "none")] | @tsv'
```

1. For each peer, `CurAddr` is filled in when there is a direct path and empty when traffic is relayed or idle. Run `tailscale ping` to one peer and watch its row change.
2. Find the key expiry of every device. Which expires first, and when? Which show none, and why (Week 5)?
3. Write a one-line `jq` filter of your own that prints the hostnames of peers that are offline. Keep it; a version of it is in the script.

### Part B. Ask the control plane (60 min)

The client sees only what the control plane has told it. Some facts, such as whether an update is waiting on another device, are only available from the API.

1. In the admin console open **Settings**, then **Trust credentials**, and create an OAuth client. Give it a description ("health check, read only") and a single scope: read access to devices (`devices:core:read`). Copy the client ID and the secret; the secret is shown once.
2. On the MacBook, put both into shell variables without leaving them in your history, then exchange them for a token:

   ```bash
   read -r  TS_ID      # paste the client ID, press Enter
   read -rs TS_SECRET  # paste the secret (nothing is shown), press Enter
   TOKEN=$(curl -s -d "client_id=$TS_ID" -d "client_secret=$TS_SECRET" \
     https://api.tailscale.com/api/v2/oauth/token | jq -r .access_token)
   echo "${TOKEN:0:12}..."
   ```

3. List your devices as the control plane sees them:

   ```bash
   curl -s -H "Authorization: Bearer $TOKEN" \
     https://api.tailscale.com/api/v2/tailnet/-/devices |
     jq '.devices[] | {hostname, clientVersion, updateAvailable, expires, keyExpiryDisabled, lastSeen, tags}'
   ```

   The `-` in the URL means "the tailnet this token belongs to."
4. Test the scope. Try to read something the client was not given, such as the policy file:

   ```bash
   curl -s -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer $TOKEN" \
     https://api.tailscale.com/api/v2/tailnet/-/acl
   ```

   Record the status code. A refusal here is the scope doing its job.
5. Practice revocation. Delete the OAuth client in the console, run the device query again with the same token, and record what happens and how soon. Then create a fresh client with the same scope for the rest of the lab. Find the entries for all of this in the audit log.

### Part C. Run the checks by hand (60 min)

1. Read `scripts/tailnet-health.sh` from the course files from top to bottom before running it. For each numbered check, write one line in your notes: is it a cause check or a symptom check, and which fault from this course would it catch?
2. Copy it to the Pi and install it:

   ```bash
   sudo install -m 755 tailnet-health.sh /usr/local/bin/tailnet-health.sh
   sudo apt install -y jq curl netcat-openbsd
   sudo mkdir -p /etc/netsec301
   sudo nano /etc/netsec301/health.env
   ```

3. Give it settings that describe your network. Use the VPS's public address and the new OAuth client:

   ```
   EXPECT_FORWARDING=1
   EXPECT_ROUTES=1
   EXPECT_NO_FORWARD_DROP=1
   DIRECT_PEERS="<vps-hostname>"
   OUTSIDE_HOST=<vps-public-ip>
   CLOSED_PORTS="22 80 443 8080"
   TS_OAUTH_CLIENT_ID=<client-id>
   TS_OAUTH_CLIENT_SECRET=<secret>
   KEY_WARN_DAYS=14
   OFFLINE_HOURS=24
   ```

   Then lock the file down and check:

   ```bash
   sudo chmod 600 /etc/netsec301/health.env
   sudo ls -l /etc/netsec301/health.env
   ```

4. Run it and read the exit code:

   ```bash
   sudo tailnet-health.sh; echo "exit code: $?"
   ```

   Every line should be `OK`, or a `WARN` you can explain (a client update waiting is common). If a check fails on a healthy network, the check or its setting is wrong; fix it before going on. A check that raises false alarms gets ignored.
5. In your lab notebook, commit the script and a `health.env.example` with the two secret values left blank. Run `git status` first and confirm no real `.env` file is about to be committed.

### Part D. Prove it catches something (45 min)

A check you have never seen fail is a check you cannot trust.

1. On the Pi, inject a midterm fault, then run the health check:

   ```bash
   sudo ./midterm-fault.sh break <lan-cidr> <router-lan-ip>
   sudo tailnet-health.sh; echo "exit code: $?"
   sudo ./midterm-fault.sh reveal
   sudo ./midterm-fault.sh undo <lan-cidr> <router-lan-ip>
   ```

   Did the script name the fault before you revealed it? Repeat until you have seen all three faults caught, re-approving the route in the console when needed.
2. Reproduce the midterm's Drill 3 on the VPS (the block and restore commands are in Week 9) and run the check from the Pi while the block is in place. Which line changes?
3. On the VPS, start the Week 6 demonstration container published the wrong way (`sudo docker run -d --name oops -p 8080:80 nginx:alpine`), run the check from the Pi, and then remove the container (`sudo docker rm -f oops`). This check looks from outside, which is the only place that mistake is visible.
4. Record the output of each failing run. Then run the Week 9 "After the midterm" checks to confirm the network is whole.

### Part E. Schedule it, and add your own check (75 min)

1. Create two unit files on the Pi.

   `/etc/systemd/system/tailnet-health.service`:

   ```ini
   [Unit]
   Description=Tailnet health check
   After=tailscaled.service network-online.target
   Wants=network-online.target

   [Service]
   Type=oneshot
   ExecStart=/usr/local/bin/tailnet-health.sh /etc/netsec301/health.env
   # Exit code 1 means warnings only; do not mark the run as failed for those.
   SuccessExitStatus=1
   ```

   `/etc/systemd/system/tailnet-health.timer`:

   ```ini
   [Unit]
   Description=Run the tailnet health check every hour

   [Timer]
   OnCalendar=hourly
   RandomizedDelaySec=300
   Persistent=true

   [Install]
   WantedBy=timers.target
   ```

2. Start the timer and trigger one run now:

   ```bash
   sudo systemctl daemon-reload
   sudo systemctl enable --now tailnet-health.timer
   sudo systemctl start tailnet-health.service
   systemctl list-timers tailnet-health.timer
   journalctl -u tailnet-health.service -n 30 --no-pager
   ```

3. Learn the three questions you will ask it from now on, from the MacBook:

   ```bash
   ssh <user>@<pi-hostname> systemctl is-failed tailnet-health.service
   ssh <user>@<pi-hostname> 'journalctl -u tailnet-health.service --since "24 hours ago" | grep -E "WARN|FAIL"'
   ssh <user>@<pi-hostname> systemctl list-timers tailnet-health.timer
   ```

4. Add a check of your own at the place marked in the script. Take it from the list you made in the midterm's written analysis, or choose one of these: the Pi's free disk space is above 15 percent; `tailscale dns status` still shows your Week 4 resolver; the VPS's `ufw` is active (this one has to run on the VPS; say how you would arrange that). Follow the script's pattern, break the thing on purpose to see your check fail, and commit.
5. Leave the timer running for at least a day before you write the report, then count the runs in the journal.
6. Now the gap. The checks run every hour, and their results sit in a journal on the Pi until you ask. Write down how long each of these could go unnoticed: forwarding turned off; the Pi losing power; the Pi's key expiring. The first stretch task closes part of this gap. For the capstone, decide what you will do about the rest.

### Part F. Counters and gauges (30 min)

On the Pi:

```bash
tailscale metrics print | grep -v '^#'
```

1. Find the two route gauges the script reads. Find the inbound and outbound byte counters and read their labels: traffic is counted separately by path type.
2. Save the output, copy a large file to the Pi from the tethered MacBook, and print the metrics again. Which counters moved, and by roughly how much? Was the transfer direct or relayed?
3. In two or three sentences, say what a week of these numbers, collected hourly, would let you see that the pass-or-fail script cannot.

## Stretch

- **Be told.** Add `OnFailure=` to the service unit so that a failed run starts a second unit that notifies you. Choose the channel with care: a Tailscale [webhook](https://tailscale.com/docs/features/webhooks) covers tailnet events such as an expiring key, and a push or email service covers your own script. Whatever you choose is a new dependency and a new place a secret lives; say what it can learn about your network.
- **A second vantage point.** Run the same script on the VPS with settings suited to it, including a check that the Pi answers. Now each machine watches the other. What still watches nothing?
- **Policy from Git.** If you did not do the Week 5 GitOps stretch, do it now: [GitOps for Tailscale with GitHub Actions](https://tailscale.com/docs/integrations/github/gitops) tests every proposed policy change and applies it on merge.
- **Dashboards.** Watch [How to monitor your Tailscale nodes with Prometheus](https://www.youtube.com/watch?v=athLW5fZgHw) and collect the Pi's metrics for a few days.
- **Infrastructure as code.** Watch [Automate your Tailscale cloud deployments with Terraform](https://www.youtube.com/watch?v=PEoMmZOj6Cg) and read the [Terraform provider](https://tailscale.com/docs/integrations/terraform-provider) page. Describe, without building it, what in your tailnet you would manage this way and what you would leave to the console.

## Writing

**Lab 14 report.** Include your cause-or-symptom notes on each check, the scope test and revocation results from Part B, the failing runs from Part D, the unit files and a day of journal output, your own check with evidence of it failing and passing, and your answers on the gap in Part E.

**Journal entry 14** (200 words). Your script checks the things you already knew could break. How would you find out about a failure you have not imagined? Draw on any field you know where people try to notice what they are not looking for.

## Self-check

1. Why does the script use an OAuth client with one read-only scope when an API access token would be simpler to create?
2. The health check prints `FAIL` and exits with code 0. What will systemd conclude, and why does that matter?
3. Which failures can a check running on the Pi never report?
4. Classify each as a cause check or a symptom check: "is `ip_forward` 1?"; "does the VPS answer on public port 22 from the Pi?"
5. A secret was committed to your lab notebook's Git history last week. List the steps to take, in order.
