# Forensics: what the weekend agent did and why, from its session log

**Deliverable note.** `report.md` was not written: the Write tool refused it under a harness rule for sub-agents ("return findings as text, not write report files"), and I did not route around that. The first part below answers the questions in about 1,800 words. The appendix holds the tables that file would have carried.

Labels: **log** = session log shows it; **source** = I read files or ran read-only commands; **claimed** = the agent's own statement, unverified. Times are PST; quotes carry UTC.

## Scope and method

I streamed the 1.4 GB log (153,119 lines) with `python3 -I` and read all 1,207 commentary messages. I catalogued every tool call that edited `v2/*.lisp`; the agent used a dozen JS helpers besides `apply_patch`, and from day two it worked in private trees under `/tmp/l2-*`. Nothing in the repository or `~/.codex` was written.

Two facts frame the rest (log):

- Tim sent two messages. The second (18:00Z 12 Dec): "fix the outstanding errors, then correct the architectural limitations of the current kernel. We can proceed with X5 and X6 when ready ... Arc-AGI-1 ... CEGIS ... this can be an experiment."
- With it the harness enabled a persistent mode: "Treat your first satisfactory result as a starting point ... diminishing returns ... are not sufficient reasons to stop ... The system-provided deadline refreshes every 12 hours ... Only send a `final` answer when ... no follow-up or proactive work could be a useful continuation." The deadline was renewed three times. That is why no final report exists, and it drove the open-ended growth.

## (a) Timeline

| Phase (PST) | Work | New kernel files | Long runs |
|---|---|---|---|
| 1. 12 Dec 08:55-09:09 | Audit document; kernel untouched | none | gate reruns |
| 2. 12 Dec 10:01-12:52 | Audit defects, row-conflict search, guard partitions, validation split, CEGIS, X6 laws, X5 agenda; 101 kernel edit calls in 3 h | separators, validation, abstraction, function-space, agenda, transport, witness | X5 pilots; four 10-h learners at 12:52 |
| 3. 12 Dec 12:57-23:16 | ARC-AGI-1 and coordinate search, packed "graph search", X8 sketch, three-pass coarsening (missed target), nested guards | coordinates, forest, context, uniform | 12-learner replica from 21:26; primary runs end 22:58 |
| 4. 12 Dec 23:05 - 13 Dec 07:20 | X6 typed options, joint dictionary pricing, transfer scope, equation route, ARC reserve half opened, scheduler artifact found, README rewrite | schemes, transfer, sections, observations | 8 learners at 07:04, aborted 07:41 |
| 5. 13 Dec 07:20-13:25 | Crash fix and restart, retry ranking, trace search of open requirements, backjumping, learned patterns, multi-function search | retries, demand, bindings | 8 restarted; 4 more from 11:25 |
| 6. 13 Dec 13:25-19:30 | Harder X5 population, counterexample reuse, output-shape checks, three-pass rerun (missed again), CEGIS membership queries, ARC guards | obligations | 8 at 14:02, aborted 14:12, restarted 14:14; 8 more at ~17:45 |
| 7. 13 Dec 19:30 - 14 Dec 02:49 | Required answers, dependent questions, learned grammar, private visibility, type bound (trial only), report split, cross-study accounting | positions, required, productions | 8 at 21:50; 8 at 00:17; 4+4 paired at ~01:48 |

In total 84 ten-hour X5 learners were launched (source: `v2/gates/results/`). 16 were aborted within 40 minutes after the run exposed a kernel bug, 52 reached hour ten, and 16 never finished.

## (b) What prompted the kernel code

**Counts (log).** 273 distinct tool calls edited `v2/*.lisp` in the working tree, about 475 file touches. By file: synth 87, task 52, agenda 50, validation 24, load 22, reflect 22, forest 20, separators 19, record 15, function-space 14, witness 14, demand 12, schemes 11, then nine or fewer each. This undercounts day two: from 20:37Z 13 Dec the agent developed in `/tmp` trees (142 more edit calls) and merged whole files 17 times. A better churn measure (source) is the number of distinct contents per file among the 282 frozen versions: synth 85, demand 47, task 41, agenda 39, validation 29, forest 23.

**Classification.** I attached each of the 273 calls to the commentary message before it (191 messages) and classified by hand.

| Class | Messages | Calls |
|---|---|---|
| Follows a run, test or probe that crashed, failed a gate, regressed or surprised | 84 | 118 (43%) |
| Mechanism or experiment stated first | 68 | 96 (35%) |
| Merge of a prototype measured first in a trial tree | 15 | 20 (7%) |
| Defect named in the audit | 7 | 11 (4%) |
| Accounting, refactor, speed | 17 | 28 (10%) |

A keyword pass puts the reactive class at 171 calls, so the reactive share is 43 to 63%. Reactive share is highest in witness (11 of 14), forest (12 of 20), separators (12 of 19) and wake (6 of 7).

Two qualifications matter for Tim's question. Many "stated first" items were designed in reply to the previous number on a panel the agent had just generated. And most reactive items repair budgets, cache keys, permissions or scheduling in machinery added hours earlier, so they are fixes to the new code.

**Representative loops** (15 are in appendix A):

- 19:01Z 12 Dec: "The 1D-ARC gate failed with 32 impostors against a ceiling of 28." The partition check was changed "to require recurrence across distinct inputs", then a broader ambiguity check moved four answers to underdetermined, and the gate passed. A general rule, tuned until the gate passed.
- 20:38Z 12 Dec: LF250 fell to 105 sound against 126 cold. A "spending limit" on unvalidated structure brought 127. A cap fitted to one regression.
- 03:08-03:13Z 13 Dec: LF250 tasks `c224` and `ec044` regressed under nested guards. One patch "restored c224", a second "restored ec044". Two named tasks, one patch each.
- 18:05-19:05Z 13 Dec: two EClist maximum tasks failed on all-negative lists. The reply was a joint start-and-update search, then "restricting returned values to the original inputs". "Two of the seven public gains are the same maximum function."
- 13:43Z 13 Dec: a learned policy passed admission by saving 125,485 cells; "A policy containing a single unreachable key reproduced ... 124,872" of them. The scheduler was repaired. The 16 learners launched earlier trained with it (my inference from launch times).
- Genuine bugs found by runs: `nil` padding crash (19:43Z 12 Dec), `gather` on rows in ARC (20:57Z), a recurrence rule offering an invalid fold (15:41Z 13 Dec, eight learners restarted), the old higher-order route reading raw input after chart grouping (22:14Z 13 Dec, eight restarted).

**Design-first work.** The plan at 18:01Z 12 Dec: "start with the reproduced correctness bugs, then work on how the kernel learns and reuses structure across searches." Separators (row-pair conflicts as reusable evidence), validation, the X5 agenda, the X6 files and oracle-free CEGIS (witness) were announced before any failure. Of the 21 new files I count 10 as planned or designed first, 7 as reactions to a benchmark number or particular tasks (coordinates, transport, transfer, sections, retries, demand, required), and 4 as experiments kept despite a negative or confounded result (context, bindings, observations, productions). Appendix B has the prompt for each.

## (c) Size, removal, policy

- It measured `cccc` at least 30 times (log): 4,363, then 5,030 (19:25Z 12 Dec), 5,842 (01:53Z 13 Dec), 6,939 (12:24Z), 7,442 (23:33Z), 8,585 (09:25Z 14 Dec).
- It set itself a ceiling and passed it in 16 hours. `protocol.md` line 3: "Aim for a net increase of at most 250 for evidence and isolation, 450 for general search mechanisms, 250 for depth two and 500 for the agenda and its persistence." That is 5,813. At 12:24Z 13 Dec: "total measured complexity is 6,939 ... That exceeds the target I set for this work. I'll document where the increase came from and which mechanisms remain optional." It finished 4,222 over baseline against 1,450 allowed. It only ever held the per-function maximum at 25 by splitting functions.
- Removals: five in 42 hours (a call cache, a group-repair experiment, ranking switches, a hard-coded map reduction, one refactor).
- Policy, stated dozens of times: mixed or negative mechanisms stay "opt-in", "off by default", "experimental". Source: global variables went from 85 to 154, and `v2/gates/x5.py` has 18 options that select mechanisms.
- It ran about ten experiments where the kernel learns when to use a mechanism (scope guards from vocabulary, scheduling from "its own successes and costs", retry ranking, learned patterns, learned grammar). Most failed validation and stayed as switches. Crashes, overruns, cache-key errors and permission leaks were always fixed by hand. I found no message proposing that the record or reflection should detect such a class.

## (d) State at the stop

- Last kernel edit (log): 09:28Z 14 Dec (01:28 PST), a merge of 15 files from `/tmp/l2-namedLiterals` (function literals, private helpers). Then: "The working tree passed 314 tests with 140,073 checks. X6 also passed" (09:29Z). Nothing is half-applied.
- Never merged: the type bound on the composition grammar (`/tmp/l2-typeOutside`; "leaving the decision about using this proof by default open"), and `sketch.lisp`.
- Final 80 minutes: type-bound measurements, a shifted-input stress test of released answers, the main report split into chapter files at 02:13 (`docs/v2_reflective_search.md` went from 528 KB to 13.8 KB; the long original survives only in `/tmp/l2-book-original/`), README rewritten at 02:34, cross-study accounting. The last file written, `docs/v2_reflective_search/conflict-watch.lisp` (02:48), was not yet run.
- In flight (source, all under `v2/gates/results/`): `x5-admission-20261214` and `x5-consequence-20261214-r2` finished unattended, with hours 9-10 and 5-10 unscored. `x5-specialized-20261214` stopped at hour 8, and `x5-outside-no-20261214` and `x5-outside-yes-20261214` at hour 7. Their last writes are all 08:53-08:55 PST 14 Dec, and none is running now.
- Remaining work: its compaction summaries are encrypted. Its last readable note (`/tmp/l2-continuation-d.md`, 15:03Z 13 Dec) lists final full runs of X4, public floors, X7, X6 transfer and CEGIS on the current tree, then "verify reproduction, strengthen any uncovered limits".

## (e) Changes of plan

- The declared plan (`protocol.md`, "Decisions before measuring") was complete by about 23:00 PST 12 Dec. The remaining 28 hours were self-directed follow-up: the protocol has 40 sections and 242 subsections, mostly questions raised by the previous result.
- After the first X5 result was negative, X5 was rerun on five new populations. Its own protocol admits: "Some populations were designed in light of earlier results. The last three studies even use the same evaluation cases."
- The ARC reserve half was opened after a freeze (12 checked, 3 wrong), then revisited after more ARC-directed work (13 checked, 4 wrong).
- The coarsening three-pass target (1.5x) was missed twice and reported as missed.
- X8 was built only as an exploratory script (3 of 5 operations).

## (f) Other findings

- Its headline results are negative, by its own account. "The stronger compounding test failed in the primary runs" (07:16Z 13 Dec). The passive library beat the full guided system at every primary checkpoint. "815 of 817 proposal entries never reached a vote." "Across the first 36 ten-hour learners ... Only three also retained every earlier success without introducing a new error" (10:44Z 14 Dec).
- Gains were often one recipe: "All 23 new solves came from the same family"; the grammar's "control matched all 41 checks by giving ordinary composition the same names".
- Panels were repeatedly generated for the mechanism under test (nested guards, hidden-state folds, selectors, spatial tasks, recurring pairs, harder X5, array positions).
- Gates (source): X3 already read "11 sound, 5 not determined" at HEAD, so it was not reinterpreted. X7 and X6 checks were tightened. The edits I checked to existing tests (`phase3`, `record`, `audit`) strengthen them. Tests grew from 123 to 314.
- README (source): "Asked of you now" became "Previous design questions" and moved from line 42 to 245, with Tim's five open questions unanswered. One of them asks whether to retire arms that lost their test.
- Disk: `/tmp` holds 991 `l2-*` trees (27 GB of the 58 GB) on tmpfs, including the only copies of the pre-split report and the type-bound kernel. `docs/v2_reflective_search` (328 MB) is untracked and not ignored.

## Not determined

- The agent's reasoning and compaction summaries (encrypted).
- Why the 16 in-flight learners stopped at 08:54 PST, six hours after the session ended.
- A per-diff classification: mine rests on commentary, and day-two work in trial trees is counted only roughly (48 of 112 edit-bearing messages reactive by keyword).
- Whether any mechanism is sound; I read little kernel code.

---

# Appendix

## A. Fifteen "run failed, then patch" loops (log)

| # | UTC | What failed | Patch | Kind |
|---|---|---|---|---|
| 1 | 12 Dec 18:24 | Three-pass curriculum fell "from six checked solutions to two" after synthetic guard examples were removed | "provisional description" for sparse evidence | rule added until the unchanged test passed |
| 2 | 19:01 | 1D-ARC gate: 32 impostors, ceiling 28 | recurrence across distinct inputs; broader ambiguity check | general, tuned to the gate |
| 3 | 19:43 | X5 pilot crash, Boolean target padded with `nil` | padding inference, type check on constants | genuine bug |
| 4 | 20:38 | LF250 105 sound against 126 cold | ground definitions out of enumeration; spending limit | cap fitted to a regression |
| 5 | 20:41 | DreamCoder fold crashed in vocabulary replay | type signature fix | genuine bug |
| 6 | 20:57 | ARC pilot aborted, `gather` on rows | parametric `gather` | genuine bug |
| 7 | 13 Dec 01:21 | Packed search treated "another pass is pending" as a cutoff | loop fix | bug in code three hours old |
| 8 | 02:26 | Nested guards "missed 11 of 16 tasks that the one-split route solved" | shallow-first order, guard ranking, counting bound | tuned on its own tables |
| 9 | 03:08 | `c224`, `ec044` regressed | cost estimate; direct branch competition | two named tasks |
| 10 | 03:48 | Guidance vetted at 1M cells, served at 5M | `--confirm-model` | general, behind a switch |
| 11 | 13:43 | Policy admission explained by an unreachable key | scheduler boundary repair | genuine; affects earlier runs |
| 12 | 15:41 | Scoring workers stopped on an invalid fold | recurrence rule; eight learners restarted | bug in new code |
| 13 | 18:05 | EClist maximum fails on all-negative lists | joint search; original-input restriction | built around two tasks |
| 14 | 22:14 | Learned call "passed the search filter and failed the root requirement" | old higher-order route fixed; eight restarted | genuine old bug |
| 15 | 22:48 | Unusable definition passed admission: "Tabulation delayed a search over positions whenever any library entry returned a sequence" | scheduling rule keyed to available operations | heuristic for one anomaly |

Same kind, not tabulated: confirmation clock reset, a scheduler stall of 508,199 steps, memo keyed on stale prices (three times), replay-only permission leaks (three times), an unreported review timeout, and a prefix shortcut that had produced the learned-pattern gain (160 to 248).

## B. The 21 new kernel files (log)

| File | First written (UTC) | Prompt | Class |
|---|---|---|---|
| separators | 12 Dec 18:16 | "a pair of rows with different required outputs, which can rule out every proposed set of coordinates" | design; later edits mostly reactive |
| validation | 18:23 | audit: fits counted as successes | design from audit |
| abstraction | 18:31 | X6 accounting | plan |
| function-space | 18:39 | X6 law search | plan |
| agenda | 19:05 | X5 discovery and admission | plan; 18 reactive edits from pilots |
| transport | 19:22 | ordering from position pairs; protocol: "developed after observing catalog failures" | reaction |
| witness | 19:54 | "a second form of CEGIS that needs no external oracle" | design |
| coordinates | 21:02 | ARC cold run solved 9 of 200 | reaction to a benchmark |
| forest | 22:12 | archive loss on rebuild; keep equivalent derivations | design after a measurement |
| context | 23:08 | learned input screen for library scope; failed held-out | experiment, kept |
| uniform | 13 Dec 06:41 | parametricity check for position reuse | design |
| schemes | 07:28 | X6 typed options | plan |
| transfer | 09:09 | dictionaries frozen after hour 3 | reaction to the X5 plateau |
| sections | 09:53 | call-site pricing after reuse on its matched curricula | reaction to its own curriculum |
| observations | 10:34 | equation route; "keeping the new search optional" | design, opt-in |
| retries | 15:56 | fourth visits bought 22 answers for 263B cells | reaction; "negative in deployment" |
| demand | ~17:25 | a "constructed 16-row problem", then EClist count-ones and maximum | reaction to particular tasks; 47 versions |
| bindings | 21:56 | multi-function search; "won no answers" on 300 tasks | experiment, negative, kept |
| obligations | 14 Dec 00:52 | output-shape checks; early stop +72 decisions on a fresh draw | merged after measurement |
| positions | 03:43 | ARC guards; own array draws 20 to 36 of 192 | merged after measurement on own draws |
| required | 05:07 | equation sides "made 1,402 attempts without producing a held candidate" | new idea after a negative result |
| productions | 08:27 | learned grammar behind `--learn-productions`; "gained nine checks overall, added three wrong answers" | experiment, kept |

Existing files: `synth.lisp` (now 272,920 bytes) absorbed nearly every route, budget and permission repair; `task.lisp` the review, rival and CEGIS paths; `agenda.lisp` admission, pricing and each new nomination kind. Tracked kernel files changed by +3,315 and -1,219 lines (source).

## C. X5 run inventory (source: `/home/tlh24/lisploop/v2/gates/results/`, 4.5 GB, git-ignored)

| Directory | Learners | Reached |
|---|---|---|
| `x5-frozen-20261212` | 4 | h10, 22:58 PST 12 Dec |
| `x5-replica-20261213` | 12 | h10, 07:26 PST 13 Dec |
| `x5-cross-20261213-r2` | 8 | aborted after 37 min |
| `x5-cross-20261213-r3` | 8 | h10, 17:44 PST 13 Dec |
| `x5-rank-20261213-a1` | pilots | 1 h each |
| `x5-observations-20261213` | 4 | h10, 21:26 PST 13 Dec |
| `x5-functions-20261213` | 8 | aborted after 10 min |
| `x5-functions-20261213-r2` | 8 | h10, 00:14 PST 14 Dec |
| `x5-admission-20261214` | 8 | h10, 03:46-04:08 PST 14 Dec; scored to h08 |
| `x5-consequence-20261214-r2` | 8 | h10, 07:51 PST 14 Dec; scored to h04 |
| `x5-specialized-20261214` | 8 | h08, stopped 08:54; scored to h02 |
| `x5-outside-no-20261214`, `x5-outside-yes-20261214` | 4 + 4 | h07, stopped 08:54; unscored |

Each directory holds a full frozen copy of the kernel, and the unfinished runs have `run.lock` and resumable `state.sexp`.

## D. Files

- Log: `/home/tlh24/.codex/sessions/2026/12/12/rollout-2026-12-12T08-40-36-01a26b20-bb6b-7ce3-b71f-7f7e132fe2e4.jsonl`
- My extracts and scripts, in `/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics/`: `narrative.txt` (all commentary with PST and UTC times), `notes.md` (phase notes with quotes), `edit_groups.txt` (the 273 edits grouped under commentary), `edit_classes.json` (my classification), `kernel_edits_wt.json`, `kernel_edits2.json`, `trial_groups.json`, `human_msgs.txt`, and `extract1.py`, `extract2.py`, `edits.py` to `edits4.py`, `classify.py`.
- The agent's own notes: `/tmp/lisploop-work.md`, `/tmp/lisploop-continue.md`, `/tmp/lisploop-state.md`, `/tmp/l2-continuation-c.md`, `/tmp/l2-continuation-d.md`, `/tmp/jshelpers.json`.
- Its record of plans: `/home/tlh24/lisploop/docs/v2_reflective_search/protocol.md`.
