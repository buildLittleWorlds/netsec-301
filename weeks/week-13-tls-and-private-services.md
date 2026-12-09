# Week 13: TLS and private services

**Time:** about 9 hours (2.5 reading and video, 4 lab, 2.5 writing; Memo 3 is due)
**Devices:** Raspberry Pi and VPS as hosts; MacBook as the client; iPhone as the outsider

Your tailnet has carried SSH and remote desktop. This week it carries web services, which is what most private networks are for. Tailnet traffic is already encrypted, yet browsers still expect HTTPS, so you will look at what a TLS certificate proves, who issues one, and what gets published when it is issued. Then you will put two services on the tailnet in two ways: one tied to a device with `tailscale serve`, and one with a name of its own as a Tailscale Service. Finally you will open one of them to the public internet with Funnel for a few minutes, watch what arrives, and write a memo on when that is a reasonable thing to do.

## You will learn to

- Explain what a TLS certificate asserts, who signs it, and how a browser checks it.
- Read a certificate and its chain with `openssl`.
- Explain Certificate Transparency and what enabling HTTPS on a tailnet makes public.
- Explain TLS termination and what a reverse proxy does.
- Publish a local service to the tailnet with `tailscale serve`, and use identity headers.
- Define, host, approve, and grant access to a Tailscale Service.
- Distinguish sharing inside the tailnet from publishing to the internet, and assess the risk of the second.

## Concepts

**What TLS adds.** TLS gives a connection three properties: the server is who its name says (authentication), nobody on the path can read the traffic (confidentiality), and nobody can alter it unnoticed (integrity). WireGuard already gives you the second and third between tailnet devices. What it does not give is something a browser can check. Browsers know nothing about your tailnet, so they mark plain `http://` pages as insecure and withhold some features from them.

**Certificates.** A certificate is a signed statement: "this public key belongs to this name, until this date." The signer is a certificate authority (CA). Your devices ship with a list of root CAs they trust, and a certificate is accepted if a chain of signatures leads from it to one of those roots and the name matches the address you typed. The check is on the name. A valid certificate says nothing about whether the site is honest.

**Let's Encrypt and ACME.** Let's Encrypt is a free CA that issues certificates automatically to anyone who can prove control of a name. Tailscale proves control of your devices' `ts.net` names on your behalf and obtains the certificate for you. The private key is generated on your device and stays there.

**Certificate Transparency.** Every certificate a public CA issues is recorded in public, append-only logs, so that a certificate issued wrongly can be noticed. The consequence for you: once a device gets a certificate, its full name, such as `pi.yak-bebop.ts.net`, is public and permanent. Scanners read those logs continuously. On a tailnet the name leads nowhere for an outsider, since the address behind it is private, but the name itself is disclosed.

**Reverse proxies and TLS termination.** A reverse proxy accepts connections on behalf of a service and passes requests to it. If the proxy handles the TLS, the service behind it can speak plain HTTP on `127.0.0.1` and never be exposed directly. `tailscale serve` is a reverse proxy built into the client. Because it knows which tailnet identity each connection came from, it can tell the service who is asking by adding headers to the request.

**Serve, Services, and Funnel.** All three publish something running on a device.

- **Serve** publishes to the tailnet under the device's own name. If the device is replaced, the address changes.
- **A Tailscale Service** has its own name and virtual address, separate from any device. Tagged hosts advertise that they can serve it, an admin approves them, and grants name the service as a destination. The service can move to another host without its address changing.
- **Funnel** publishes to the whole internet, through Tailscale's relay servers. Tailnet policy does not apply to the visitors, and no identity headers are added, because the visitors have no tailnet identity.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| Cloudflare Learning Center, [What is TLS?](https://www.cloudflare.com/learning/ssl/transport-layer-security-tls/) and [What is an SSL certificate?](https://www.cloudflare.com/learning/ssl/what-is-an-ssl-certificate/) | 25 min | A neutral primer |
| Let's Encrypt, [How it works](https://letsencrypt.org/how-it-works/) | 15 min | Automatic issuance and proof of control |
| Certificate Transparency, [How CT works](https://certificate.transparency.dev/howctworks/) | 15 min | The public logs |
| Tailscale docs, [Enabling HTTPS](https://tailscale.com/docs/how-to/set-up-https-certificates), especially "Machine names in the public ledger" | 15 min | What you are about to publish |
| Tailscale, [Serve and Funnel, Tailscale Explained](https://www.youtube.com/watch?v=MpxmfpCl20c) | 15 min | Overview and demo |
| Tailscale docs, [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve), including "Identity headers" | 15 min | The proxy and what it tells the backend |
| Tailscale, [An exciting new feature just dropped: Tailscale Services](https://www.youtube.com/watch?v=mELAg50ljSA) and the docs page [Tailscale Services](https://tailscale.com/docs/features/tailscale-services): "Get started" and "Limitations" | 30 min | Services with their own names |
| Tailscale docs, [Tailscale Funnel](https://tailscale.com/docs/features/tailscale-funnel): "How Funnel works" and "Requirements and limitations" | 15 min | For Part E and Memo 3 |
| Tailscale docs, [Funnel vs. sharing](https://tailscale.com/docs/reference/funnel-vs-sharing) | 5 min | The alternatives to going public |

## Core lab: two private services and five public minutes

> **Recovery box.**
>
> - **Enabling HTTPS cannot be undone in one respect:** the names of devices that obtain certificates stay in public logs forever. Before Part B, look at the names of the Pi and the VPS in the admin console. If either contains your name, your institution, or anything you would not print on a poster, rename it first (machine menu, **Edit machine name**) and update your notes and SSH habits.
> - Let's Encrypt limits how often a name can be issued a certificate. Do not turn Serve on and off in a loop; if you hit the limit you may wait more than a day.
> - Funnel in Part E runs in the foreground and stops when you press Ctrl+C. Do not add `--bg`. The steps end by checking that it is off.
> - Commit the policy file before each policy change.

### Part A. Read a certificate (40 min)

On the MacBook:

```bash
openssl s_client -connect tailscale.com:443 -servername tailscale.com </dev/null 2>/dev/null | openssl x509 > /tmp/site.pem
openssl x509 -in /tmp/site.pem -noout -subject -issuer -dates
openssl x509 -in /tmp/site.pem -noout -text | grep -A1 'Subject Alternative Name'
openssl s_client -connect tailscale.com:443 -servername tailscale.com -showcerts </dev/null 2>/dev/null | grep -E ' s:| i:'
```

1. From the output, record: the names the certificate covers, who issued it, when it expires, and the chain from the site's certificate up to a root. Each `s:` line is a certificate's subject and each `i:` line is who signed it.
2. Repeat for one site you use daily. Compare the issuer and the lifetime.
3. Look the same site up in a Certificate Transparency search such as [crt.sh](https://crt.sh/). Find the certificate you just read, and note how many others exist for that name. The site is often overloaded; if it returns an error, try again later.
4. Answer in your notes: what did your MacBook have to trust already for the check to succeed, and who put that trust there?

### Part B. Turn on HTTPS and publish from the Pi (60 min)

1. Check the device names as the recovery box says. Then open the admin console's DNS page and, under **HTTPS Certificates**, choose **Enable HTTPS**. Read the acknowledgment before accepting it. Note your tailnet DNS name (`<tailnet-name>.ts.net`).
2. Copy `scripts/whoami-server.py` from the course files to the Pi. Read it first: it is forty lines of Python that answer every request with the headers the request carried. Start it:

   ```bash
   python3 whoami-server.py 8080
   ```

3. In a second SSH session on the Pi, confirm where it listens, then try to reach it from the MacBook:

   ```bash
   sudo ss -tlpn | grep 8080          # on the Pi
   curl -m 5 http://<pi-hostname>:8080   # on the MacBook
   ```

   The MacBook's request fails. The server is bound to `127.0.0.1`, so only programs on the Pi can reach it (Week 6).
4. Publish it to the tailnet:

   ```bash
   sudo tailscale serve --bg 8080
   tailscale serve status
   ```

   The first run obtains the certificate and can take a minute.
5. Your Week 11 policy lets the admin workstations reach the Pi only on port 22. Add a grant and tests, save, and commit:

   ```json
   // Admin workstations may use web services on the servers.
   {"src": ["macbook", "hp"], "dst": ["tag:vps", "tag:homelab"], "ip": ["tcp:443"]},
   ```

   ```json
   {"src": "macbook", "accept": ["tag:homelab:443"]},
   {"src": "iphone", "deny": ["tag:homelab:443"]},
   ```

6. On the MacBook, open `https://<pi-hostname>.<tailnet-name>.ts.net` in a browser. The page greets you by your login. Find the three `Tailscale-User-` headers in the table. The server never asked for a password; explain in your report how it knows who you are, and why the tip in the documentation says a service that relies on these headers must listen on localhost only.
7. Read the certificate your Pi is presenting, with the commands from Part A and the Pi's full name. Who issued it, and for how long?
8. Request the page by address instead of by name and read the error: `curl -v https://<pi-tailscale-ip>/`. The connection was encrypted either way. What exactly did the check refuse?
9. Search crt.sh for `<tailnet-name>.ts.net`. Your Pi's name is there. Anyone can run that search.

### Part C. A service with its own name, on the VPS (75 min)

1. On the VPS, make a small site and serve it from a container bound to localhost, as in Week 6:

   ```bash
   mkdir -p ~/notes-site
   echo '<h1>Lab notes</h1><p>Served from a container on the VPS.</p>' > ~/notes-site/index.html
   sudo docker run -d --name notes --restart unless-stopped \
     -p 127.0.0.1:8080:80 -v ~/notes-site:/usr/share/nginx/html:ro nginx:alpine
   curl -I http://127.0.0.1:8080
   ```

2. Define the service. In the admin console's [Services](https://console.tailscale.com/admin/services) page choose **Advertise**, then **Define a Service**. Name it `notes`, give it a one-line description, and set the endpoint to `tcp:443`.
3. Make the VPS a host for it:

   ```bash
   sudo tailscale serve --service=svc:notes --https=443 127.0.0.1:8080
   tailscale serve status
   ```

   The output says approval is required. The VPS has announced that it can serve `notes`; nothing is routed to it yet.
4. Before approving, try `https://notes.<tailnet-name>.ts.net` from the MacBook and record the failure. Then approve the host on the Services page, under the service's **Service hosts**.
5. It still does not load, and this time the reason is your policy. A service is a destination in its own right; the grant for `tag:vps` does not cover it. Add:

   ```json
   // Admin workstations may read the notes service.
   {"src": ["macbook", "hp"], "dst": ["svc:notes"], "ip": ["tcp:443"]},
   ```

   ```json
   {"src": "macbook", "accept": ["svc:notes:443"]},
   {"src": "iphone", "deny": ["svc:notes:443"]},
   ```

   Save, commit, and load the page.
6. Look at what was created. `tailscale service list` on the MacBook, and `dig +short notes.<tailnet-name>.ts.net`, show the service's own address, different from the VPS's. On the HP laptop the page loads without `--accept-routes` if its client is version 1.94 or later; check with `tailscale version`.
7. Three approvals were needed before the page loaded: the host's advertisement, the admin's approval, and the grant. For each, say what attack it stops. Compare with the subnet route's double opt-in in Week 8.
8. Scan the VPS from outside once more: `nmap -Pn --top-ports 1000 <vps-public-ip>` and `nmap -Pn -p 8080 <vps-public-ip>`. Two web services now run on your servers, and neither is visible from the internet.

### Part D. Leave it tidy (20 min)

1. The whoami server on the Pi stops when its terminal closes, and `tailscale serve` will then return an error page. Either stop publishing it (`sudo tailscale serve reset` on the Pi) or decide to keep it and run it as a service; say which in your report.
2. The notes container restarts by itself. Record its two layers of exposure control, the localhost binding and the grant, in your notes for the capstone.
3. Confirm the policy file in the console matches the one in Git.

### Part E. Five public minutes (45 min)

You will expose the whoami server to the internet briefly, so that Memo 3 rests on something you saw.

1. Funnel needs a node attribute naming who may use it. The Pi is tagged, so the attribute must target its tag. Add this entry to the `nodeAttrs` list in your policy (keeping any entry already there), save, and commit:

   ```json
   {"target": ["tag:homelab"], "attr": ["funnel"]},
   ```

2. On the Pi, make sure `whoami-server.py` is running in one session. In another, start Funnel on a port of its own, in the foreground:

   ```bash
   sudo tailscale funnel --https=8443 8080
   ```

   It prints a public URL.
3. On the iPhone, turn Tailscale **off**, stay on cellular, and open the URL. The page loads, and it greets "someone I cannot identify." Compare the headers with what the MacBook saw in Part B. What is missing, and what does the client address in the server's log line tell you now?
4. Leave Funnel running for fifteen minutes and watch the whoami server's log. Record every request that is not yours: the time and the path requested. You may see none, or you may see probes for paths such as `/.env` or `/wp-login.php`. If visitors arrive, work out how they could have found a name you told nobody. Part B, step 9 is the hint.
5. Press Ctrl+C in the Funnel session. Verify from the iPhone that the URL no longer loads, and on the Pi run `tailscale funnel status` and `tailscale serve status`.
6. Remove the `funnel` attribute from the policy, save, and commit. With the attribute gone, nobody can turn Funnel on from the Pi without first changing the policy, and the audit log would show that change.

## Stretch

- **Move the service.** Run the same container on the Pi, advertise `svc:notes` from there too, approve it, then drain the VPS host with `tailscale serve drain svc:notes`. The name keeps working. Explain how this helps the disaster-recovery plan you proposed.
- **Auto-approval.** Add an `autoApprovers` entry under `"services"` so that `tag:vps` may host `svc:notes` without a click. Argue for or against it on your tailnet.
- **Containers as tailnet devices.** Watch [Get started with Docker and Tailscale](https://www.youtube.com/watch?v=YTjYXii4WzI) and [A deep dive into using Tailscale with Docker](https://www.youtube.com/watch?v=tqvvZhGrciQ). Run one container with a Tailscale sidecar so that it joins the tailnet under its own name, using an OAuth client and a tag. Keep the secret out of Git.
- **A different proxy.** Put Caddy in front of the notes site on the VPS, using Tailscale's certificate, and compare its configuration with the one-line `serve` command.
- **A program that joins the tailnet itself.** Do stage 2 of the Rex track in `appendices/terminal-tooling.md`: the MacBook's Rex server becomes a tailnet device with its own certificate, and you write the grant that lets the iPhone attach to it.

## Writing

**Lab 13 report.** Include your certificate readings from Part A, the identity-header evidence and name-mismatch error from Part B, the sequence of failures and fixes in Part C with your account of the three approvals, the outside scan, and the Funnel log from Part E.

**Memo 3: should we use Funnel?** (600 to 800 words; rubric in `appendices/rubrics.md`). Your reader is a colleague in a humanities department who has built a small web app on a laptop for a seminar and wants to give twenty students a link to it. They have heard Funnel "makes a public link in one command." Using your Part E observations and the documentation:

1. Explain in plain terms what Funnel exposes and what it does not, and what the students would and would not need.
2. Describe what arrives at a public URL besides the intended visitors, from your own log if it showed any.
3. Set out the alternatives (inviting students to the tailnet, sharing one device, hosting elsewhere) with one cost and one benefit each.
4. Recommend a course of action, with the conditions under which you would change it.

**Journal entry 13** (150 words). A certificate proves a name, and people read the padlock as proving trustworthiness. Describe another sign, in writing or in institutions, that certifies one narrow thing and is read as certifying much more.

## Self-check

1. Tailnet traffic is already encrypted by WireGuard. Give two reasons to use HTTPS on a tailnet service anyway.
2. What becomes public when a tailnet device obtains a certificate, and what stays private?
3. The whoami page greeted you by login without asking for a password. Which component established your identity, and why must the backend listen only on `127.0.0.1` for that greeting to be trustworthy?
4. A Tailscale Service did not load after its host was approved. What was still missing, and why is the host's tag not enough?
5. With Funnel on, which of your controls still apply to a visitor from the internet: the tailnet policy, `ufw` on the host, the service's own login (if it had one)?
