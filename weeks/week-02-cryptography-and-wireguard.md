# Week 2: Cryptography and WireGuard

**Time:** about 9 hours (2.5 reading and video, 5 lab, 1.5 writing)
**Devices:** VPS, Windows desktop, and Raspberry Pi join the tailnet; MacBook and HP laptop for the experiments

Last week you saw that tailnet traffic crosses your Wi-Fi as unreadable UDP. This week explains why it is unreadable and why you can believe it comes from the device it claims to come from. You will do a key exchange by hand, then find the same ideas in Tailscale: every device holds a private key that never leaves it, and the coordination server only distributes the public halves.

## You will learn to

- Distinguish symmetric from asymmetric encryption and say what each is used for in a VPN.
- Explain a Diffie-Hellman key exchange and perform one with `openssl`.
- Describe WireGuard's design: cryptokey routing, a fixed set of algorithms, and silence toward unauthenticated packets.
- Explain what a Tailscale node key is, why keys expire, and what the coordination server can and cannot see.
- Measure the cost of encryption with `iperf3`.

## Concepts

**Two kinds of encryption.** Symmetric ciphers (WireGuard uses ChaCha20-Poly1305) use one shared key to encrypt and decrypt; they are fast, but both sides must already share the key. Asymmetric cryptography (WireGuard uses Curve25519) gives each party a key pair: a private key kept secret and a public key anyone may know. With a Diffie-Hellman exchange, two parties who know only each other's public keys can each compute the same shared secret, which then becomes the symmetric key. An eavesdropper who sees both public keys cannot compute it.

**Forward secrecy.** WireGuard negotiates fresh session keys every few minutes from temporary key pairs. If a device's long-term private key is stolen next year, traffic recorded today still cannot be decrypted.

**WireGuard.** Older VPNs (IPsec, OpenVPN) negotiate algorithms and have large codebases. WireGuard fixes its algorithms and is a few thousand lines of code. Its routing rule is called cryptokey routing: each peer is a public key plus the list of IP addresses that key may use. A packet arriving from a peer is accepted only if it decrypts under that peer's key and its source address is on that peer's list. WireGuard does not answer packets it cannot authenticate, so a port scan cannot tell that it is listening.

**What Tailscale adds.** Plain WireGuard requires you to copy every peer's public key and address to every other peer by hand. Tailscale automates that. Each device generates a **node key** pair locally and sends the public half to the coordination server, which hands each device the public keys of the peers it is allowed to reach. Private keys never leave the device, so Tailscale cannot decrypt your traffic. The remaining trust question is whether the server could hand out a public key for a device you do not own; Tailnet Lock (Week 15) addresses that.

**Key expiry.** Node keys expire after 180 days by default, forcing you to sign in again. This limits how long a stolen or forgotten device stays on the network. Servers that nobody sits at are a special case, handled with tags in Week 5.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| Jason Donenfeld, [WireGuard whitepaper](https://www.wireguard.com/papers/wireguard.pdf), sections 1 to 3 | 40 min | The design in the author's words; skim the math |
| Tailscale docs, [Tailscale encryption](https://tailscale.com/docs/concepts/tailscale-encryption) and [Can Tailscale decrypt my traffic?](https://tailscale.com/docs/concepts/can-tailscale-decrypt-traffic) | 15 min | What the vendor claims, to test against the paper |
| Tailscale docs, [Node keys](https://tailscale.com/docs/concepts/node-keys) and [Key expiry](https://tailscale.com/docs/features/access-control/key-expiry) | 15 min | The keys you will inspect |
| Tailscale blog, [Tailscale key management](https://tailscale.com/blog/tailscale-key-management) | 20 min | How the layers of keys fit together |
| Cloudflare Learning Center, [What is asymmetric encryption?](https://www.cloudflare.com/learning/ssl/what-is-asymmetric-encryption/) | 10 min | A neutral primer |
| MIT Missing Semester, [Security and Cryptography](https://missing.csail.mit.edu/2020/security/) (notes) | 30 min | Hashes, key derivation, symmetric and asymmetric crypto |
| Tailscale, [How to install Tailscale on Windows and configure Remote Desktop](https://www.youtube.com/watch?v=dVCOY_Z-5bs), first half | 10 min | The Windows install for Part A |

## Core lab: finish the tailnet, exchange a key by hand, and measure the tunnel

> **Recovery box.** Step D3 forces the HP laptop to sign in again. Run it sitting at the HP laptop, not over SSH, or the session will drop until someone signs in at that machine. Nothing else this week affects remote access: the VPS keeps its public SSH and the Pi keeps its link through Windows.

### Part A. Join the last three devices (75 min)

Device approval is on, so each device will wait in the admin console's Machines page until you approve it.

1. **VPS.** SSH in over its public address as your non-root user. Download, read, and run the installer as in Week 1, then:

   ```bash
   sudo tailscale up
   ```

   Open the printed URL on your laptop, sign in, and approve the device.
2. **Raspberry Pi.** SSH in from the MacBook to the Pi's LAN address (Week 0, Part D) and repeat the same steps. Then check whether the Pi runs a host firewall: `sudo ufw status`. If it is active, it will block SSH over the tailnet in step 5 unless you allow the Tailscale interface: `sudo ufw allow in on tailscale0 comment 'tailnet'`. Week 6 examines this firewall properly.
3. **Windows desktop.** Install from https://tailscale.com/download/windows, sign in from the tray icon, and approve. In PowerShell, confirm with `tailscale status`.
4. From the MacBook, run `tailscale status`. All six devices should appear. Ping each one by its Tailscale address.
5. From the MacBook, SSH to the VPS and the Pi using their Tailscale addresses instead of the addresses you used before: `ssh <user>@100.x.y.z`. Note what this means for the Pi: you can now reach it from anywhere, not only from your home network.

Commit an updated `labs/inventory.md` with each device's Tailscale IPv4 address.

### Part B. A key exchange by hand (45 min)

Do this on the HP laptop (Ubuntu ships a current OpenSSL). You will play two parties, Alice and Bob.

```bash
mkdir -p ~/dh-demo && cd ~/dh-demo
openssl genpkey -algorithm X25519 -out alice.key
openssl genpkey -algorithm X25519 -out bob.key
openssl pkey -in alice.key -pubout -out alice.pub
openssl pkey -in bob.key -pubout -out bob.pub
```

Each party now computes a shared secret from **their own private key and the other's public key**:

```bash
openssl pkeyutl -derive -inkey alice.key -peerkey bob.pub -out alice.secret
openssl pkeyutl -derive -inkey bob.key -peerkey alice.pub -out bob.secret
sha256sum alice.secret bob.secret
```

The two hashes match. Alice never saw Bob's private key and Bob never saw Alice's, yet both hold the same 32 bytes. Now create a third key pair for an eavesdropper, Eve, and try to derive the secret using only the two public keys. Record what `openssl` lets you do and what it does not. This is the same curve and the same operation WireGuard uses to set up a tunnel.

Delete the demo folder when you finish. These keys protect nothing, but deleting private keys you no longer need is a habit worth forming.

### Part C. The keys in your tailnet (45 min)

1. On the MacBook, look at your own node key and its expiry. Install `jq` first if needed (`brew install jq`, or `sudo apt install -y jq` on Ubuntu).

   ```bash
   tailscale status --json | jq '.Self | {HostName, PublicKey, KeyExpiry}'
   ```

2. Now list what your MacBook knows about every peer:

   ```bash
   tailscale status --json | jq '.Peer[] | {HostName, PublicKey, KeyExpiry, Online}'
   ```

   Your MacBook holds a public key for every peer and a private key only for itself. Compare one peer's `PublicKey` with the value that peer prints for its own `.Self.PublicKey`. They match: this list is the cryptokey routing table, delivered by the coordination server.
3. In the admin console, open one machine's detail page and find the same node key and expiry date. Write down the date your keys expire. Put a reminder in your calendar two weeks before it.

### Part D. Rotate a key (30 min)

1. On the HP laptop, record the current key: `tailscale status --json | jq -r '.Self.PublicKey'`.
2. On the MacBook, start a continuous ping to the HP laptop's Tailscale address and leave it running.
3. **At the HP laptop's own keyboard**, run:

   ```bash
   sudo tailscale up --force-reauth
   ```

   Sign in again in the browser. If the admin console asks, approve the device again.
4. Record the new key on the HP laptop and compare. Check the MacBook's ping: how many replies were lost? Look at the MacBook's peer list again and confirm it now shows the new key. Nobody copied anything by hand; the coordination server distributed it.

### Part E. What does encryption cost? (75 min)

1. Install `iperf3` on the MacBook (`brew install iperf3`) and the HP laptop (`sudo apt install -y iperf3`). Put both on the same Wi-Fi network.
2. Confirm the tailnet connection between them is direct, not relayed: `tailscale ping <hp-hostname>` should report `via <lan-ip>:<port>`. If it says `via DERP`, wait a few seconds and run it again.
3. On the HP laptop start a server: `iperf3 -s`.
4. On the MacBook, run each test three times and record the receiver bitrate:

   ```bash
   iperf3 -c <hp-lan-ip> -t 10          # plain LAN
   iperf3 -c <hp-tailscale-ip> -t 10    # through the tunnel
   ```

5. During a tunnel run, watch CPU use on the HP laptop with `top` and find the `tailscaled` process.
6. Compare the two interfaces' MTUs from Week 1 (1500 on Wi-Fi, 1280 on the tunnel). Each tunneled packet carries less data and adds WireGuard and UDP headers.

Report the median of each set of three runs, the percentage difference, and where you think the difference comes from. On Wi-Fi the radio is often the bottleneck, and the two numbers can be close; if they are, say so, and say what you would change to see a larger gap.

## Stretch

- Enable client-side netmap caching by adding the `cache-network-maps` node attribute to one device in the policy file (clients v1.104 or later; see the [docs](https://tailscale.com/docs/reference/client-side-netmap-caching)). Then read [What happens if the coordination server is down?](https://tailscale.com/docs/reference/coordination-server-down) and describe what would and would not keep working.
- Sign a file with your SSH key and verify it: `ssh-keygen -Y sign -f ~/.ssh/id_ed25519 -n file notes.txt`, then read `man ssh-keygen` for `-Y verify`. Signing is the other use of a key pair.

## Writing

**Lab 2 report.** Include the matching hashes from Part B and your account of what Eve could not do, the before-and-after node keys from Part D with the count of lost pings, and the `iperf3` table with your explanation.

**Journal entry 2** (200 words). The Tailscale documentation says the company cannot read your traffic. After this week's lab, which parts of that claim have you verified yourself, which parts are you taking on trust, and what would you need to see to verify the rest?

## Self-check

1. Why does WireGuard use both Curve25519 and ChaCha20-Poly1305 rather than one of them for everything?
2. In Part C, your MacBook had the HP laptop's public key. Who gave it to the MacBook, and what could that party do if it were dishonest?
3. What does forward secrecy protect against that ordinary encryption does not?
4. A WireGuard endpoint receives a packet that fails authentication. What does it send back, and why does that matter to someone scanning the internet?
5. Why is a 180-day key expiry a reasonable default for a laptop and a poor one for an unattended server?
