# NETSEC 301 course files

A 15-week, 3-credit course in networking, security, and IT administration built around Tailscale. Start with `00-syllabus.md`. Collaborators should also read [`CONTEXT.md`](CONTEXT.md) (lab setup, open decisions, safety rules) and [`CONTRIBUTING.md`](CONTRIBUTING.md) (structure and conventions).

| Path | Contents | Status |
| --- | --- | --- |
| `00-syllabus.md` | Description, outcomes, schedule, assessment, rules | Complete draft |
| `weeks/week-00` to `week-15` | Sixteen weekly modules: concepts, readings and videos, core lab, stretch, writing, self-check | Complete draft |
| `appendices/` | Lab safety, lab report template, rubrics, diagnostic method | Complete draft |
| `appendices/terminal-tooling.md` | Optional Ghostty and Rex track, with where it fits each week | Draft from the docs and the beta invitation, 2026-11-30; Rex for Mac installed, steps not run |
| `scripts/midterm-fault.sh` | Fault injection for the Week 9 drills | Logic tested with stand-in commands; not yet run on a Pi |
| `scripts/whoami-server.py` | Header-echo web server for Week 13 | Tested locally |
| `scripts/tailnet-health.sh` | Health check for Week 14 | Logic tested with stand-in commands; not yet run on a Pi |
| `reference/tailscale-youtube-catalogue.md` | Verified video IDs and titles | Verified 2026-11-29 |
| `reference/pi-lab-current-setup.md` | The instructor's notes on the Pi as actually built (Ubuntu Server, firewall, open decisions; private details replaced with placeholders) | As of 2026-12-04; decision note added 2026-12-09 |

Links, commands, and plan limits were checked against Tailscale's documentation on 2026-11-29. The labs have not yet been run end to end on the six-device kit; the first pass through the course is that test.

Each module is written so that steps needing the full six-device kit can later be marked for a smaller kit in the humanities version.
