# Week 0: The command line and lab safety

**Time:** about 8 hours, before the term starts
**Devices:** MacBook, HP Ubuntu laptop, Windows desktop, Raspberry Pi, Hostinger VPS

Every later week assumes you can open a terminal on three operating systems, move around the file system, edit a file, run a command as an administrator, and connect to a remote machine over SSH. This week teaches those skills and sets up the two things that keep the rest of the course safe: a lab notebook in Git, and tested ways back into your two remote machines.

## You will learn to

- Open a shell on macOS, Ubuntu, and Windows, and explain what a shell does.
- Navigate the file system and read, create, and edit files from the command line.
- Explain what `sudo` does and why administrator commands deserve extra care.
- Install software with a package manager on each OS.
- Connect to a remote Linux machine over SSH with a key instead of a password.
- Record work in a Git repository and keep secrets out of it.
- Name and test a recovery path for each remote machine.

## Concepts

**The shell.** A shell is a program that reads the commands you type, runs them, and prints what they return. Graphical tools differ on every operating system and change with every release; shell commands change slowly, can be written down exactly, and can be repeated. That is why administrators work in one, and why every lab in this course is given as commands.

**Root.** Each system has an administrator account that may change anything: `root` on Linux and macOS, an administrator on Windows. Working as an ordinary user and borrowing that power for one command at a time, with `sudo`, limits the damage a mistake can do.

**SSH and keys.** SSH gives you a shell on another machine over an encrypted connection. You can prove who you are with a password or with a key pair: a private key that stays on your computer and a public key that you place on the server. Week 7 looks closely at how this works.

**Version control.** Git records each saved state of a folder with a message saying what changed. For an administrator it is a record of every configuration that ever worked, and a way back to any of them.

**Out-of-band access.** A way into a machine that does not depend on the thing you are changing. Before you alter how a remote machine is reached, you make sure a second way exists and works.

## Readings and videos (about 2.5 hours)

| Item | Time | Why |
| --- | --- | --- |
| MIT Missing Semester 2026, [Course Overview + Introduction to the Shell](https://missing.csail.mit.edu/2026/course-shell/) | 60 min | The shell from first principles |
| MIT Missing Semester 2026, [Version Control and Git](https://missing.csail.mit.edu/2026/version-control/) | 45 min | Enough Git to keep a lab notebook |
| William Shotts, [The Linux Command Line](https://linuxcommand.org/tlcl.php), chapters 1 to 4 (free PDF) | 30 min | Reference for navigation and files |
| Tailscale, [Remote Raspberry Pi Setup Made Easy](https://www.youtube.com/watch?v=dneNjDu4HKU) | 15 min | Getting a headless Pi on the network |
| Hostinger, [How to use the VPS Web Console](https://www.hostinger.com/support/how-to-use-the-web-console-in-hostinger/) | 5 min | Your emergency way into the VPS |

## Core lab: three shells, a notebook, and two recovery paths

Keep a running text file of every command you run and what it printed. You will turn it into your journal entry at the end.

### Part A. The same five tasks in three shells (90 min)

On the MacBook open **Terminal**, on the HP laptop open **Terminal**, and on Windows open **Windows Terminal** with a **PowerShell** tab. In each, do the following and note how the commands differ.

| Task | macOS and Ubuntu | Windows PowerShell |
| --- | --- | --- |
| Where am I? | `pwd` | `Get-Location` (alias `pwd`) |
| What is here? | `ls -la` | `Get-ChildItem -Force` (alias `ls`) |
| Make and enter a folder | `mkdir -p ~/netsec301 && cd ~/netsec301` | `New-Item -ItemType Directory ~\netsec301; Set-Location ~\netsec301` |
| Create and read a file | `echo "hello" > test.txt && cat test.txt` | `"hello" \| Out-File test.txt; Get-Content test.txt` |
| Get help on a command | `man ls` (press `q` to quit) | `Get-Help Get-ChildItem` |

Then open a file in a terminal editor. On macOS and Ubuntu run `nano test.txt`, change the text, and save with Ctrl+O then exit with Ctrl+X. On Windows run `notepad test.txt`.

Finally, install one small tool with each OS's package manager, so you know the pattern for later weeks:

- Ubuntu: `sudo apt update && sudo apt install -y tree`
- macOS: install [Homebrew](https://brew.sh) if you do not have it, then `brew install tree`
- Windows: `winget install --id Git.Git -e` (you need Git on Windows anyway; Windows already has `tree /F` built in)

Notice the word `sudo` on Ubuntu. It runs one command as the root (administrator) user. You will type it often; read each `sudo` command before pressing Enter.

### Part B. The lab notebook (45 min)

1. Create a **private** repository on GitHub named `netsec301-lab-notebook`.
2. On the MacBook:

   ```bash
   cd ~/netsec301
   git init
   git branch -M main
   ```

3. Create a file named `.gitignore` with these lines, so common secret files never get committed:

   ```
   *.key
   *.pem
   *.env
   *secret*
   *tskey*
   disablement*
   ```

4. Create `README.md` with one line describing the repository, then commit and push:

   ```bash
   git add .gitignore README.md
   git commit -m "Start lab notebook"
   git remote add origin https://github.com/<your-username>/netsec301-lab-notebook.git
   git push -u origin main
   ```

5. Create folders `labs/`, `journal/`, `policy/`, and `scripts/`. Git does not track empty folders, so add an empty file named `.keep` inside each, then commit.

### Part C. The VPS: a non-root user, an SSH key, and the Web Console (75 min)

> **Recovery box.** Your way back into the VPS if SSH fails is the Hostinger **Web Console** (hPanel, VPS, Manage, Web Console). Test it in step 1 before changing anything.

1. Open the Web Console from the Hostinger dashboard. At its prompt run:

   ```bash
   echo $SSH_CLIENT
   ```

   The first field is the address the console connected from. Hostinger documents this as `169.254.0.1`. Write it down: the Web Console is an SSH session from that internal address, which means a firewall that blocks SSH can also block the console. Week 6 relies on this fact.

2. Still in the console, create your own administrator account so you stop working as root:

   ```bash
   adduser <yourname>
   usermod -aG sudo <yourname>
   ```

3. On the MacBook, create an SSH key pair if you do not have one, and copy the public half to the VPS:

   ```bash
   ssh-keygen -t ed25519 -C "macbook netsec301"
   ssh-copy-id <yourname>@<vps-public-ip>
   ssh <yourname>@<vps-public-ip>
   ```

   If `ssh-copy-id` is missing, append the contents of `~/.ssh/id_ed25519.pub` to `~/.ssh/authorized_keys` on the VPS through the Web Console instead.

   The private key stays in `~/.ssh/id_ed25519` on the MacBook and is never copied anywhere. The `.pub` file is safe to share.

4. On the VPS, confirm you can use `sudo`: `sudo whoami` should print `root`. Then update the system: `sudo apt update && sudo apt upgrade -y`.

5. Find the VPS's operating system and network interface name; you will need both later:

   ```bash
   cat /etc/os-release
   ip -br addr
   ```

   Note the name of the interface with the public IP. It is often `eth0`, but may be something like `ens3`.

### Part D. The Raspberry Pi: connect it, reach it, and back it up (60 min)

> **Recovery box.** Your way back into the Pi is physical: a keyboard and monitor, or removing its SD card. Confirm you have the cables before you start.

1. Shut the Pi down if it is running, connect its Ethernet cable to a free port on your home router, and power it on. If no cable reaches the router, attach a keyboard and monitor and join the Pi to your home Wi-Fi. On Ubuntu Server, add a `wifis` section for `wlan0` to a file in `/etc/netplan/` and run `sudo netplan apply`; on Raspberry Pi OS, run `sudo nmtui`. Every lab works the same over Wi-Fi, a little slower.
2. Find the Pi's address. The most reliable way is `hostname -I` at the Pi's keyboard. Two others need no keyboard. If you can sign in to your router's admin page, it lists connected devices, usually under a heading such as "DHCP clients" or "Attached devices". If the Pi runs Raspberry Pi OS, it announces its name on the local network and you can ask from the MacBook with `ping -c 3 <pi-hostname>.local`; Ubuntu Server does not do this unless `avahi-daemon` is installed.
3. Reserve the address. In the router's DHCP settings, reserve the address you found for the Pi, so the router gives it the same one every time it starts. Photograph the settings page before you change it (see `appendices/lab-safety.md`). In Week 8 the Pi becomes the gateway to your home network, and a gateway whose address changes is hard to debug.

   If you do not yet have the router's admin password, leave the address on DHCP for now. Most routers give a device the same address when it renews, but nothing guarantees it. Record the address in your inventory, check it with `ip -br addr` at the start of each Pi lab, and make the reservation as soon as you can sign in. Do not set a fixed address on the Pi itself instead: without the admin page you cannot see which addresses the router hands out, and a clash with another device is harder to diagnose than a changed address.
4. SSH to the Pi from the MacBook (`ssh <user>@<pi-ip>`) and record `cat /etc/os-release` and `ip -br addr`.
5. Back up the Pi's configuration, then copy the archive off the Pi:

   ```bash
   sudo tar czf ~/pi-etc-$(date +%F).tar.gz /etc
   ```

   ```bash
   scp <user>@<pi-ip>:~/pi-etc-*.tar.gz ~/Documents/
   ```

   A configuration backup does not restore a dead SD card. The stretch task covers a full image.

### Part E. The device inventory (15 min)

Create `labs/inventory.md` in your notebook with one row per device: name, OS and version, admin account name, how you reach it remotely, and how you recover it if remote access fails. Commit it.

## Stretch: a full image of the Pi's SD card

Shut the Pi down, put its SD card in the MacBook, and image it with `dd`. **This command can erase the wrong disk if you mistype the disk number.** Run `diskutil list` before inserting the card and again after, and use only the disk that appeared. Then:

```bash
diskutil unmountDisk /dev/diskN
sudo dd if=/dev/rdiskN of=~/pi-backup-$(date +%F).img bs=4m status=progress
```

`if` is the input (the card) and `of` is the output (a file). Reversing them overwrites the card.

## Optional: a better terminal

`appendices/terminal-tooling.md` describes an optional track that runs alongside the course. Its first step, installing the Ghostty terminal on the MacBook and the HP laptop and keeping its configuration in your notebook, fits here and takes about 45 minutes. If Rex for Mac is already installed, do its stage 0 audit here as well (about 30 minutes): it checks what Full Disk Access gives the terminal and what the app listens on.

## Writing

**Journal entry 0** (300 words). Write in `journal/week-00.md`. Describe what you already know about networks and what you expect to find hard. Then name the device you are most worried about breaking during the course, and explain what would happen in your daily life if it stopped working for a week. That answer is a first, informal threat model; you will return to it in Week 15.

## Self-check

1. What is the difference between `ssh-keygen`'s two output files, and which one may leave the MacBook?
2. Why does blocking port 22 on the VPS threaten the Hostinger Web Console?
3. What does `sudo` change about the command that follows it?
4. You run `git status` and see `tskey-auth.txt` listed as untracked. What should you do?
5. You are about to change the firewall on a server you can reach only over SSH. What do you confirm first?
