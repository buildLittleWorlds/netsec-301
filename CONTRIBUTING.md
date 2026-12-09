# Extending the course

How to add or change weeks, labs, appendices, and scripts so they fit what's here. Read `CONTEXT.md` first.

## Layout

| Path | What goes there |
| --- | --- |
| `00-syllabus.md` | Description, outcomes, kit, schedule, assessment, rules. Update the schedule table and "Course files" when you add a module. |
| `weeks/week-NN-short-slug.md` | One file per week, two-digit number, lowercase hyphenated slug. |
| `appendices/` | Material used across weeks: safety, report template, rubrics, diagnostic method, optional tracks. |
| `reference/` | Verified source lists and notes on the kit as built. Facts, not lessons. |
| `scripts/` | Scripts a lab runs. Each opens with a header comment naming its week, where it runs, and its settings. |
| `README.md` | Index of every file with a status column. Update it with every change. |

## Shape of a week

Every weekly module follows the same skeleton (see any file in `weeks/`):

```
# Week N: Title

**Time:** about 9 hours (X reading and video, Y lab, Z writing)
**Devices:** which kit devices, and what each does this week

One or two paragraphs: what the student does and why it matters.

## You will learn to
- Measurable outcomes, verb first.

## Concepts
Short bold-led paragraphs explaining the ideas the lab depends on.

## Readings and videos (about N hours)
| Item | Time | Why |

## Core lab: one-line goal
### Part A. Step name (minutes)
...

## Stretch
## Writing
## Self-check
```

Assessment weeks (9 and 15) replace the lab sections with scored parts; keep their point totals adding to 100.

## Conventions

- **Time budget.** About 9 hours a week in total. Give every lab part a time estimate, and keep the header's split consistent with the parts.
- **Devices.** Name kit devices as the syllabus does (MacBook, HP laptop, Windows desktop, Pi, VPS, iPhone). Mark steps that need the full kit, so they can later be flagged for the smaller humanities kit.
- **Commands.** Give the exact command in a code block, then what the student should see. Cover macOS, Ubuntu, and Windows where they differ.
- **Safety first.** Any step that can lock the student out needs a snapshot or tested second way in first, and a "test from a second session before closing the first" note. Follow `appendices/lab-safety.md`. Never put vulnerable services on the family network (see `CONTEXT.md`).
- **Diagnosis.** Troubleshooting steps follow the layered method in `appendices/diagnostic-matrix.md`.
- **Reports.** Lab write-ups use `appendices/lab-report-template.md` and are graded with `appendices/rubrics.md`.
- **Sources.** Link Tailscale docs as `https://tailscale.com/docs/...`. Use video IDs from `reference/tailscale-youtube-catalogue.md`. Check any new link, command, or plan limit against the live docs and note the date checked.
- **Privacy.** Keep real LAN addresses, usernames, key fingerprints, invite links, and account details out of the repo. Use placeholders such as `<pi-address>`.
- **Router-first.** The Pi is wired to the home router. Don't reintroduce Windows ICS or the old `192.168.137.x` addressing.

## Making a change

1. Work on a branch and open a pull request against `main`, with a short note on what changed and what was verified.
2. Update `README.md` (and the syllabus schedule, if needed) in the same change.
3. If a fact in `CONTEXT.md` changes (the Pi gains Tailscale, the lab-network decision is made), update `CONTEXT.md` too.
4. Scripts: say how they were tested (on real hardware, or with stand-in commands) in the README's status column.
