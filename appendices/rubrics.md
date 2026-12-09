# Rubrics

Each criterion is scored 4 (exemplary), 3 (proficient), 2 (developing), or 1 (beginning). A missing element scores 0.

## Lab report (each lab, 20 points)

| Criterion | 4 | 3 | 2 | 1 |
| --- | --- | --- | --- | --- |
| Recovery plan | Written before the lab, specific to each device touched, and tested; names the evidence of the test | Specific and written beforehand, but not tested | Generic ("use the console") | Written after the fact or absent for a risky lab |
| Evidence | Every claim of success backed by trimmed command output or a screenshot; output matches the claim | Most claims backed | Evidence present but untrimmed or not tied to claims | Assertions without evidence |
| Diagnosis | Failures traced layer by layer with hypotheses tested and the cause identified; or a deliberate check of why things worked | Cause found, but the path to it is partly undocumented | Symptom described, cause guessed | No diagnosis |
| Explanation | Correct, in the writer's own words, at the level of the week's concepts; a reader could predict a variation | Correct with minor gaps | Partly correct or paraphrased from the docs | Incorrect or missing |
| Notebook hygiene | Configs and scripts committed with clear messages; no secrets; report follows the template | Minor omissions | Several files missing or messages unclear | Secret committed, or work not in Git |

A committed secret (auth key, OAuth secret, password, disablement secret) caps the report at 10 points until the secret is rotated and removed from history, with the steps documented.

## Memo (each memo, 20 points)

Memos are 500 to 800 words, written for the reader named in the prompt.

| Criterion | 4 | 3 | 2 | 1 |
| --- | --- | --- | --- | --- |
| Claim | States a clear position or explanation in the first paragraph | Clear by the end | Implied | Absent |
| Accuracy | Technical content correct and specific | Minor errors that do not affect the argument | Errors that weaken the argument | Fundamentally mistaken |
| Evidence | Draws on the writer's own lab results and at least two sources, cited | Lab results or sources, not both | Thin evidence | None |
| Audience | Vocabulary and detail fit the named reader; jargon defined where needed | Mostly fits | Written for the instructor rather than the reader | Unclear who it is for |
| Prose | Plain, concise, well organized; each paragraph has one job | Minor wordiness or disorder | Hard to follow in places | Disorganized |

## Midterm practical (100 points)

| Part | Points | Full marks require |
| --- | --- | --- |
| Topology diagram | 25 | All six devices with LAN and Tailscale addresses, tags, subnet routes, DNS resolvers, and firewall boundaries; correct; legible |
| Drill 1 | 20 | Fault introduced and documented; symptom recorded; cause found with the layered method; fix verified |
| Drill 2 | 20 | As above |
| Drill 3 | 20 | As above |
| Written analysis | 15 | 600 words comparing the three drills: which layer each fault lived in, which tool found it fastest, and what monitoring would have caught it |

## Capstone (300 points across three deliverables)

**Proposal, Week 12 (50 points).** Two pages: the services and access patterns you will support, the trust zones, the threats you are designing against (from your Week 0 journal onward), and which stretch options you will include. Graded on clarity of scope (20), threat reasoning (20), and feasibility (10).

**Disaster-recovery drill, Week 15 (100 points).**

| Criterion | Points | Full marks require |
| --- | --- | --- |
| Scenario | 15 | A realistic failure chosen in advance from the Week 15 list (failed Pi storage, stolen admin workstation, VPS lockout, lost signing node), with recovery targets stated |
| Runbook | 30 | Written before the drill; step by step; another person could follow it |
| Execution | 35 | Drill performed; timed; evidence of each step; service restored |
| Debrief | 20 | Blameless postmortem: timeline, what went as planned, what did not, changes made to the runbook |

**Final report and architecture (150 points).**

| Criterion | Points | Full marks require |
| --- | --- | --- |
| Architecture | 30 | Current diagram and written description of every device's role and identity (user-owned or tagged) |
| Security model | 40 | Trust zones, the policy file with passing tests, and an argument that each grant is necessary |
| Hardening evidence | 30 | VPS exposes no public TCP services (scan evidence); host firewalls scoped; services bound correctly |
| Automation | 25 | Health-check script runs on a schedule and has caught or would catch a named failure |
| Reflection | 25 | What you now trust and do not trust about the system, including the vendor's control plane, with reasons |
