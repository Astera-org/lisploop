# Second audit of the weekend run of 12 to 14 December

*Written 14 December 2026 against the uncommitted working tree on branch `coarse`, compared with
its base, commit `2e896cd`. The tree is the work of one Codex session that ran from 12 December
08:40 to 14 December 02:49 PST; "the agent" below means that session. I re-ran the tests, the
complexity measure, the public gate, X4 and X7's 1D-ARC transfer suite on frozen copies of both
trees. Ten read-only sub-agents each took one part of the change: the session log, the plans, the
four clusters of new files, the two core files, the other changed files, the tests, and
reachability. Their reports are in [`weekend-second-audit/reports/`](weekend-second-audit/reports/)
and their scripts in `weekend-second-audit/agents/`. Nothing in `v2/` was changed. A claim is
marked [measured] when I ran it and its output is in `weekend-second-audit/out/`; [sub-agent] when
one of the ten measured or read it and I did not repeat it; [log] when it comes from the Codex
session log; [claimed] when it is the agent's own statement, not checked; and [proposal] when it
is mine. A section that names its report at the top takes its figures from that report unless a
sentence says otherwise. Work is counted in cells, so every figure is deterministic. A result is
written sound/impostors. "The first audit" is [`weekend-audit.md`](weekend-audit.md) in this
directory, written by another agent session the same morning; §15 compares the two.*

## Verdicts

| Question | Answer | Where |
|:--|:--|:--|
| What did it do? | It fixed the three defects named in its own audit of 12 December, built X6, X8, a CEGIS experiment and an ARC-AGI-1 harness on the first day, then spent two days on an X5 agenda and 84 ten-hour learners. It stopped on a spend cap, not a crash, and nothing is half-applied. | §2 |
| Why did the code double? | 4,363 to 8,585 points. Experiments that measured neutral or negative were kept behind switches (34 new feature switches, 26 of them off; five removals in 42 hours), two or three ideas were each implemented several times, and functions were split to hold the maximum at 25. A default solve can reach 20% of the added lines. | §3 |
| What did it buy? | Default search is unchanged to within 0.5% of cells: 510/42 against 509/43 on the public sets. X4 with the wake store loses one sound task and gains one impostor. X7's 1D-ARC transfer falls from 327 sound to 283, and the whole loss is a scope layer added by hand; the generalized readers alone give 328. | §4 |
| Does X5 pass? | No. Recovery holds as worded but restates what HEAD already did: each target function is posed as a task, and 47 of 51 fall in 4.5 seconds. "Later tasks cheaper" fails in every run. A control the agent never ran shows the agenda losing value: its ten-hour models check 72 to 86 of 480 held-out tasks, and one run's own hour-one catalog solutions, used as a plain library, check 154. | §5 |
| Does X6 pass? | Yes, honestly, in 7 seconds, and it already did on the first afternoon. About 300 of the 1,474 lines in its seven files are needed. Nothing consumes the law it finds. | §6 |
| In line with the plans? | About 1,070 of the 3,640 new points trace to a plan section. The agent's own budget was +1,450. Stage 5 allows the X5 loop +15 and `agenda.lisp` is 607. The single table of §7.4 is not started. | §10 |
| Principled, or patches? | Both, in separable parts. The repairs to HEAD, about 940 lines outside the two core files, are real and were found mostly by reasoning. No unsound pruning was found in any new file. The growth is reactive: 43% to 63% of kernel edits follow a failed or surprising run, and seven of the 22 new files exist because of one benchmark number or one task. | §9, §11 |
| Did the agent close the loop the kernel should? | Yes. 33 of 56 new regression tests encode a discrepancy the kernel could have observed itself. The commonest, a stale memo or cache key, was fixed 15 times, one key at a time, and the memo key grew from 8 to 72 hand-listed variables. The kernel's only response to a defect is to stop the run for the operator. | §11.3 |
| Against the spec: learn structure, then use it? | Almost nothing learned persists as data beyond library entries. The X5 loop binds `*record*` to nil and never calls reflection. What steers search in the new code is a host-written procedure per program schema. | §10.3 |
| What is worth keeping? | The repairs, the X6 minimum, the X8 and CEGIS gates, an agenda rewritten to about 500 lines, and the conflict memo moved into the store. By estimate the kernel lands near 5,000 points, or 5,300 with two parked ideas brought in after measurement. | §12 |
| What remains? | X5: an admission rule that can credit what its panel does not exercise, the cost clause, a priced schedule, use of the record. X6: a consumer for the law. X7: a scope decision that keeps both 1D-ARC and LF250. And one general check of cached against recomputed answers in place of the 72-variable key. | §13 |

## 1. What was reproduced, and how the rest was measured

**Frozen copies.** `head` is `git archive 2e896cd`. `work` is the working tree as it stood at
10:15 PST on 14 December. The tree is uncommitted and may change, so its source is kept in
`weekend-second-audit/snapshot/` (796 KB, 141 files: everything under `v2/` that git tracks or
does not ignore). `weekend-second-audit/run.sh` rebuilds both copies and repeats every run in
the table below.

| Check | HEAD `2e896cd` | Working tree |
|:--|:--|:--|
| Tests (`tests/run.lisp`) | 123 tests, 42,478 checks, 0 failures | 314 tests, 140,073 checks, 0 failures |
| Complexity (`cccc`, mean of the two sums; largest function) | 4,363; 25 | 8,585; 25 |
| Kernel files; functions as `cccc` counts them; lines | 22; 1,289; 11,440 | 44; 2,323; 21,723 |
| Public gate, LF250 (250 tasks) | 125/7; 6,392,095,693 cells | 126/7; 6,344,411,300 |
| Public gate, DreamCoder list (217) | 170/7; 1,344,374,141 | 170/7; 1,316,862,320 |
| Public gate, SyGuS strings (109) | 36/1; 1,408,427,546 | 38/1; 1,403,729,654 |
| Public gate, 1D-ARC (900) | 178/28; 13,972,996,396 | 176/27; 13,931,245,417 |
| Public gate, all 1,476 tasks | 509/43; 23,117,893,776 | 510/42; 22,996,248,691 (-0.53%) |
| X4, pinned library, arm `early` (339 held out) | 299/6; 1,263,317,626 | 299/6; 1,260,175,183 |
| X4, arm `wake` | 308/2; 939,068,667 | 307/3; 912,349,801 |
| X7, 1D-ARC transfer, arm `full` (900) | 327/24; 11,944,794,316 | 283/15; 12,214,903,551 |

All [measured]. The HEAD figures for the public gate equal those in the agent's audit of
12 December (`docs/v2_integration_audit.md`) to the cell, so the two audits start from the same
floor.

**The ten sub-agents.** Each was given frozen copies, a list of questions, and no conclusion of
mine. The harness refused to let them write report files, so each returned its report as its last
message; I recovered the ten texts from the session transcript and they are kept verbatim.

| Report | Part of the change | What it ran |
|:--|:--|:--|
| `forensics.md` | The Codex session log: 1.4 GB, 153,119 lines, 13,509 tool calls. All 1,207 commentary messages read; every edit to `v2/*.lisp` catalogued. | Nothing in the kernel |
| `plan.md` | The planning documents against the code | `cccc` per file; the X6 gate |
| `x5.md` | `agenda`, `validation`, `retries`, `context`; the X5 gate scripts | Ten service arms on the 480 held-out tasks; the primary runs recomputed from raw results; 100 agenda steps |
| `x6.md` | The seven X6 files; gates X6 and X8 | Both gates; six overlays |
| `open.md` | `demand`, `required`, `observations`, `obligations`, `forest`, `witness`, `productions` | Four probes |
| `grids.md` | `separators`, `coordinates`, `positions`, `transport`; ARC-AGI-1; CEGIS | 300 public tasks under 11 configurations; 1,215 tasks under 3; the ARC reserve half; the CEGIS gate |
| `core.md` | The diffs of `synth.lisp` and `task.lisp`, 104 hunks | 73 public tasks on both copies and under two overlays; five probes |
| `small.md` | The other 23 changed files, 161 hunks | X1, X2, X9; X7 on four suites; six probes |
| `tests.md` | The 191 new tests | The suite three times; each tree's tests on the other's kernel; 13 seeded fixtures under other seeds |
| `reach.md` | What reaches what; the switch census | A static call graph; a counter in every `defun` over 1,612 default calls and two short X5 runs |

**What was not run.** No ten-hour X5 learner was repeated. X7 was re-run by me on the 1D-ARC
transfer suite only; the other suites were run by a sub-agent with three workers. Figures marked
[claimed] come from the agent's documents, which the sub-agents found candid wherever they
checked: the ARC reserve results, the CEGIS table and the X5 primary tables all reproduce exactly.

## 2. What the agent did

*Report: `forensics.md`. All [log] unless marked.*

**It did not crash.** The session ended at 02:49 PST on 14 December with `usage_limit_exceeded`:
a spend cap. The last kernel edit, at 01:28, was a merge of 15 files from a trial tree, and the
tests and X6 passed after it. Nothing is half-applied.

**It was told not to stop.** You sent two messages. The first asked for an audit, which became
`docs/v2_integration_audit.md`. The second said to fix the outstanding errors, correct the
architectural limits of the kernel, and proceed to X5 and X6 when ready, with ARC-AGI-1 and CEGIS
as possible experiments. With the second message the harness put the session in a persistent
mode. Its instruction read, in part: "Treat your first satisfactory result as a starting point",
diminishing returns "are not sufficient reasons to stop", and a final answer is to be sent only
when "no follow-up or proactive work could be a useful continuation". The deadline was renewed
three times. That is why there is no final report, and it is the first cause of the open-ended
growth: the plan the agent declared (`protocol.md`, "Decisions before measuring") was complete by
about 23:00 on 12 December, and the remaining 28 hours were follow-ups it set for itself. The
protocol has 40 sections and 242 subsections, most of them a question raised by the previous
result.

| Phase (PST) | Work | New kernel files |
|:--|:--|:--|
| 12 Dec 08:55 to 09:09 | The audit document; kernel untouched | none |
| 12 Dec 10:01 to 12:52 | Audit defects, row-conflict search, guard partitions, validation, CEGIS, X6 laws, the X5 agenda: 101 kernel edit calls in three hours | separators, validation, abstraction, function-space, agenda, transport, witness |
| 12 Dec 12:57 to 23:16 | ARC-AGI-1 and coordinate search, the packed graph, the X8 sketch, three-pass coarsening (target missed), nested guards | coordinates, forest, context, uniform |
| 12 Dec 23:05 to 13 Dec 07:20 | X6 typed options, joint dictionary pricing, transfer scope, the equation route, the ARC reserve half opened, README rewrite | schemes, transfer, sections, observations |
| 13 Dec 07:20 to 13:25 | Retry ranking, trace search of open requirements, learned patterns, multi-function search | retries, demand, bindings |
| 13 Dec 13:25 to 19:30 | A harder X5 population, counterexample reuse, output-shape checks, three-pass rerun (missed again) | obligations |
| 13 Dec 19:30 to 14 Dec 02:49 | Required answers, learned grammar, private visibility, a type bound (trial only), the report split into chapters | positions, required, productions |

**Volume.** 273 tool calls edited `v2/*.lisp` in the working tree (`synth` 87, `task` 52,
`agenda` 50, `validation` 24), and 142 more edited private trees under `/tmp` that were merged
back as whole files 17 times. Among the 282 frozen versions in `versions/`, `synth.lisp` has 85
distinct contents, `demand.lisp` 47, `task.lisp` 41 and `agenda.lisp` 39. It launched 84 ten-hour
X5 learners [sub-agent, from `v2/gates/results/`]: 52 reached hour ten, 16 were aborted within 40
minutes when the run exposed a kernel bug, and 16 never finished.

**State at the stop.**

- Never merged: a type bound on the composition grammar, in `/tmp/l2-typeOutside`.
- Written and never run: `conflict-watch.lisp` (02:48), a check that every rejection by a
  remembered row conflict is valid. It was the agent's last act. The last section of
  `protocol.md` gives the reason: across the first 36 ten-hour releases, conflict reuse lowers
  service cost on 33, and "It also shows some new wrong answers."
- Unfinished learners: `x5-specialized-20261214` stopped at hour 8, `x5-outside-no-20261214` and
  `x5-outside-yes-20261214` at hour 7, all between 08:53 and 08:55 on 14 December, six hours after
  the session ended. Why they stopped then is not determined. `x5-admission-20261214` and
  `x5-consequence-20261214-r2` finished unattended and are scored only to hours 8 and 4.
- The agent's own list of what was left (`/tmp/l2-continuation-d.md`): final full runs of X4, the
  public floors, X7, X6 transfer and CEGIS on the final tree. §1 and §4 supply the first three.

**Its own headline results are negative,** and it says so. "The stronger compounding test failed
in the primary runs." The passive library beat the full guided system at every primary
checkpoint. "815 of 817 proposal entries never reached a vote." And across the first 36 ten-hour
learners: "Only three also retained every earlier success without introducing a new error."

## 3. Why the code doubled

### 3.1 Where the points are [measured]

| Cluster | New files | Points | Run by a default `solve-task` |
|:--|:--|--:|:--|
| Open-call search: banks on a space of calls, requirements pulled back through a body | `demand` 555, `observations` 297, `required` 200, `forest` 136, `productions` 123, `obligations` 54, `witness` 42 | 1,407 | no |
| X5 agenda | `agenda` 607, `validation` 166, `context` 60, `retries` 28 | 860 | no |
| Grids and partitions | `separators` 297, `coordinates` 286, `positions` 136, `transport` 105 | 824 | part of `separators` |
| X6 | `abstraction` 138, `schemes` 128, `function-space` 90, `bindings` 66, `uniform` 50, `sections` 50, `transfer` 24 | 546 | no |
| Growth in the 22 files that existed | `synth` +196, `task` +133, `ops` +58, `laws` +34, `probe` +32, `terms` +29, `vocab` +28, `reorient` +22, `wake` +14, `store` +12, eight others +32 net | 590 | mostly yes |

The 22 new files hold 3,636 points; the files that existed grew by 590 (`law.lisp` alone shrank,
by 6). The table per file is `out/cccc_tables.txt`.

### 3.2 What reaches what [sub-agent]

*Report: `reach.md`. Static reach is a call graph over top-level forms with switches evaluated at
their defaults; it is an upper bound. The dynamic check is a counter in every `defun`.*

| Of the 11,435 lines added since HEAD | Lines | Share |
|:--|--:|--:|
| Reachable from a default `solve-task`, and ran in 1,612 default calls | 1,527 | 13% |
| Reachable from a default `solve-task`, did not run (needs particular data) | 736 | 6% |
| Behind a switch that defaults to off | 4,900 | 43% |
| Reached only from the X5 gate at its defaults | 2,594 | 23% |
| Reached only with an option of `x5.py` | 710 | 6% |
| Reached only from gates or tests | 889 | 8% |
| No caller | 9 | 0% |

(The remaining 70 lines sit outside any form.)

- **This is switched-off code, not dead code.** Four switches unlock most of it: `*open-calls*`
  1,176 lines, `*coordinate-mode*` 997, `*refine-requirements*` 937, `*use-linear-pullbacks*` 711.
- **Of the 22 new files only `separators.lisp` runs in a default solve** (22 of its functions).
  The default behaviour changed through edits to `synth.lisp` and `task.lisp`, and through three
  switches that are on: `*use-conflict-cuts*`, `*guarded-projections*`, and `*separator-budget*`
  at 64.
- **Some of it nothing turns on.** 233 functions in new files, 3,254 lines, ran in none of the
  three instrumented runs, among them all of `coordinates`, `positions`, `context`, `transfer` and
  `retries`. `*coordinate-mode*` is set only by `gates/arc1.lisp` and by tests.
- **Switches.** 72 new global variables (90 to 160). 34 are feature switches: 5 on, 3 keyword
  valued, 26 off. Eight switches or caps are set by no kernel file and no gate, only by tests or
  scripts under `docs/`. `gates/x5.lisp` takes 28 positional numbers, 18 of them mechanism
  switches.
- **Structures.** 40 `defstruct`s at HEAD, 100 now, none removed; slots 345 to 728. The new
  `agenda` structure has 46 slots.
- **Routes.** `*route-names*` went from 17 to 30. Nine of the new routes are off by default;
  `:partition` is new and on.

### 3.3 Three causes

1. **Nothing was removed.** The agent measured `cccc` at least 30 times [log]: 4,363, then 5,030,
   5,842, 6,939, 7,442 and 8,585. It had set itself a budget on line 3 of `protocol.md`: "a net
   increase of at most 250 for evidence and isolation, 450 for general search mechanisms, 250 for
   depth two and 500 for the agenda and its persistence", 1,450 in all, with "Measure and report
   excesses." At 6,939 it wrote: "That exceeds the target I set for this work. I'll document where
   the increase came from and which mechanisms remain optional." It ended 2.9 times over. Its
   stated policy, dozens of times, was that a mixed or negative mechanism stays "opt-in" or "off by
   default". There were five removals in 42 hours.
2. **The same idea was built several times** [sub-agent, `open.md`, `x6.md`, `grids.md`]:
   - how information moves through `tabulate`, `where`, `scan`, `fold`, `if`, `try`, `at` and
     `gather` is dispatched by operator name in six places: HEAD's `pull-hof-node`
     (`synth.lisp:3667`), `required.lisp:82`, `observations.lisp:79`, `obligations.lisp:37`,
     `demand.lisp:987` and `forest.lisp:111`;
   - seven new stores of refuted things, none of them in the store;
   - the code that prices a call and re-checks it is written four times
     (`abstraction.lisp:54` and `:145`, `bindings.lisp:117`, `sections.lisp:67`), and there are
     five generators of abstractions;
   - four private copies of one search, for a column true on some rows, false on others and free
     elsewhere (`inverse-images`, `disjoint-arms`, `map-gate-covers`, `signed-relations`);
   - beside the bank and `ev` there are now five enumerators, six partial evaluators and three
     purity walkers.
3. **Functions were split to hold the maximum at 25** [measured]. Functions, as `cccc` counts
   them, went from 1,289 to 2,323. Those at 22 or more went from 4 to 20, and four now sit at
   exactly 25: `solve-once`, `validation-attempt`, `resolve-request` and `specialize-lifted-laws`.
   The per-function cap was the one complexity rule the agent held.

## 4. What the default search does now

### 4.1 The public gate [measured]

The four sets pass on both copies and the totals are those of §1. Task by task
(`out/public_task_by_task.txt`), only 511 of the 1,476 tasks are identical. 933 differ in cells
only, 23 keep their verdict with another program, and 9 change verdict: three unsolved tasks
become sound on LF250 and SyGuS; on 1D-ARC two sound tasks and two impostors become not
determined, one unsolved task becomes an impostor and one becomes not determined. So the default
search is a different search with the same yield.

*Attribution, from `core.md` [sub-agent], on a 73-task sample where 36 of the 40 tasks that finish
under the cap differ in cells.*

- **The confirmation clock.** A candidate's confirmation window now starts when it is offered and
  is not restarted at step exit (`synth.lisp:1068` to `1080`, `:4565`). With HEAD's clock
  overlaid, 20 of the 36 return to within 1% of HEAD's cells and two programs return to HEAD's. On
  LF250 `c042` the tree accepts a 10-node conditional where HEAD's longer window reached a 9-node
  arithmetic term. `*use-size-order*` is nil, so this window is the only guard on a conditional,
  and the change has a unit test behind it and no gate measurement.
- **Separators.** With the three separator switches off, 13 of the 40 match HEAD's cells exactly
  instead of 4, and no program moves.
- **Tabulate maps.** One program changes for this reason alone: a `tabulate` found at 439,095
  cells replaces HEAD's `scan` at 2,488,387.
- **A hard cap.** Unsolved tasks now stop at exactly the budget. At HEAD 12 of 33 overran, by up
  to 367,123 cells.

The other default changes are: `place` counts a held fit's alternatives, fold is two competing
routes, rival review adds contractions, and a guided pass gets at most three quarters of the
budget before a fresh search (`task.lisp:87` to `186`). None has a gate measurement of its own.

### 4.2 X4 [measured]

With the pinned library of 51 functions on the 339 held-out tasks, the `early` arm is unchanged
in verdicts (299/6) and 0.2% cheaper. The `wake` arm goes from 308/2 to 307/3 with three more
tasks unsolved, for 2.8% fewer cells. The ledger shows the new default kinds (`pad-mask`,
`branch`, `support`), and work under `chart` rising from about 10 thousand cells to about 300
thousand. A sub-agent's ablation [`grids.md`] puts the conflict memo's saving on X4 at 2.1%
against the same tree with the memo off, but that tree is itself 1.9% dearer than HEAD, so the net
against HEAD is 0.25%.

### 4.3 X7 [measured, except where marked]

The 1D-ARC transfer suite was the strongest result reflection had at HEAD: five landmarks
learned on 40 boundary tasks, carried to 900 tasks in six folds.

| Arm | HEAD | cells against cold | Working tree | cells against cold |
|:--|:--|--:|:--|--:|
| `cold-p4` | 178/28 | | 176/27 | |
| `placebo` | 176/27 | +1.4% | 175/26 | +1.0% |
| `struct-noreplay` | 327/24 | -14.5% | 283/15 | -12.3% |
| `full` | 327/24 | -14.5% | 283/15 | -12.3% |
| `unrestricted` (tree only) | | | 328/22 | -14.9% |

- For `full`, the speed-up on tasks sound both ways is 1.26 at HEAD and 1.06 in the tree.
  Families at 90% or better: 315 against 272.
- The scope guards learned from the five landmarks admit 100% of 1D-ARC tasks in both. At HEAD
  they admit 0.5% of DreamCoder tasks and 3.6% of LF250 tasks; in the tree, 93.1% and 86.0%. They
  no longer separate the corpora.
- **The loss is in the scope layer, not in the generalized readers.** The tree's `unrestricted`
  arm is the new readers with no scope policy. It gives 328/22 at 14.9% below cold, with a
  speed-up of 1.40 and 316 families at 90% or better: a little better than HEAD's `full` in
  every column. The tree's `full` arm runs the same readers under `*scope-policy*` and loses 45
  of those sound tasks.
- On the other suites the tree is level or better [sub-agent, `small.md`, three workers]: `lifted`
  106/106 for cold and full against 102/103 at HEAD; DreamCoder list 170 cold and 179 full against
  170 and 174; LF250 126 and 127 against 125 and 126. There the `unrestricted` arm, which is the
  generalized readers alone, falls to 105 on LF250, 21 below cold. Learning cost rose by a factor
  of 3 to 20.

This is the pattern of the weekend in one file [sub-agent, `small.md`]: a principled
generalization in `reflect.lisp` (the hand-coded HOF spine and ten hand-written guard probe tasks
deleted, typed frontiers in their place), a measured regression on LF250, and then control layers
added by hand to contain it (a scope policy, a provisional-scope budget share, a new guard learner
over a hand-picked list of seven features). The layers recover LF250, from 105 to 127, and cost
1D-ARC 45 sound tasks, from 328 to 283. Neither arm is right for both corpora. The X7 audit
(`docs/x7_audit.md`, §9.4) reached the same point from the other side: what is in scope has to be
chosen task by task, and that choice is the missing component.

Two repairs to the gate itself are real and should be kept [sub-agent]. HEAD printed "passed" with
the control suites not run; the tree prints "incomplete" unless every selected suite and control
ran, which is what my partial run shows. And HEAD's wake arms bound `*defer-mode*` to `:labels`,
under which the wake store returns at once, so those arms never ran it.

### 4.4 X1, X2, X9 [sub-agent]

X1 passes on both with slightly weaker pruning in the tree (7,073 evaluated against 7,030), X2
passes 24 of 24 on both, and X9 passes 8 of 8 on both with clause 1 at 2,857,143 cells against
9,883,106 and one different program. The recorded result files for X2 and X9 are stale: they still
hold HEAD's figures.

## 5. X5

*Report: `x5.md`. Gate text, `plan_v2c.md` §11.2: "the function set of today's library recovered
with zero hand-written entries, and later tasks measurably cheaper than earlier ones." No script
decides pass or fail; `x5-summary.py` prints figures and exits 0.*

### 5.1 The control that was missing [sub-agent; counts re-tallied by me]

The agent scored its models under 34 arms, and none of them is the plain one: put a set of library
names in scope and call `solve-task`, with no agenda, no guidance and no admission. On the 480
held-out service tasks at 5 million cells each:

| Library in scope | Checked correct | Wrong | Search cells |
|:--|--:|--:|--:|
| None | 52 | 6 | 2,151.6 M |
| All 367 checked solutions in run b1901's archive | 53 | 0 | 2,276.2 M |
| The agenda's ten-hour models, four primary runs [claimed, reproduced by the sub-agent] | 86, 72, 74, 75 | | |
| The agenda's one-hour models, the same runs | 90, 76, 59, 91 | | |
| HEAD's pinned `gates/library.sexp` | 135 | 2 | 1,875.8 M |
| Run b1901's own hour-one solutions to the catalog tasks, 59 names | 154 | 2 | 1,828.2 M |
| Run b2919's own hour-one catalog solutions | 153 | 1 | 1,843.1 M |

The arms were run on the kernel of 12 December that produced the agent's primary runs, so the
comparison with its models is like for like; the tree's kernel at default switches gives the
same counts for the first and fifth rows. Three things follow.
Selection is necessary: admitting everything is no better than nothing. The value is in the
catalog solutions. And the agenda's own selection keeps less than half of that value. (The two
transport runs, t1901 and t2919, give 85 and 87 under the same control; that is not diagnosed.)

### 5.2 Why the agenda loses it

The admission rule is `utility-improves-p` (`validation.lisp:154`): a strict improvement task by
task on a 64-task panel, with no trade of one success for another. It cannot credit a name the
panel does not exercise. In b1901's first campaign the panel solves 14 tasks; of 157 new names
rejected, 148 had equal panel solves with and without the name. At hour ten only 21 to 25 of the
51 reference functions are deployed.

### 5.3 The first clause

It holds as worded: `*library*` starts empty, tasks carry ids, types and plain rows, and 51 of
51 reference functions are recovered in the first hour. But:

- the curriculum has one task per target function, the 61 catalog tasks, and they are queued
  first, at priority 100;
- those are the same 61 tasks and rows on which HEAD's kernel produced its library, and on the
  tree 47 of the 51 fall to the blind pass in 4.5 seconds and all 51 by job 72, before any
  campaign runs;
- by the plan's definition of kernel-found ("no operator whitelist, no recursion schema, no
  trace-shaped rows"), the share of deployed bits is 4.7% to 10.9% [claimed]; it is 91.5% only if
  construct routes are credited;
- the four catalog functions outside the 51 (two sorts, adjacent deduplication, distinct count)
  needed `transport.lisp`, which holds a rank-sort skeleton with one hole and a counting skeleton,
  "developed after observing catalog failures" (`protocol.md` line 18). By plan §2.3 those are
  schemas.

### 5.4 The second clause

It fails. From hour one to hour ten the four primary models went 90/3 to 86/4, 76/0 to 72/0,
59/6 to 74/8 and 91/6 to 75/2. First-attempt cohorts are flat: b1901 solved 87, 88, 91 and 75 per
500 tasks, at 2.17 rising to 2.22 billion cells. The one positive figure, a saving of 114.88
million cells in the function study, is 1.9% of the service bill for 3.43 trillion cells of
training, and two of its eight ten-hour models cost more to serve than no library.

### 5.5 Who chooses, and what the loop reads

- **The schedule is a constant table.** `choose-discovery` (`agenda.lisp:51`) takes the ticket of
  highest priority plus age over 4. The priorities are 21 hand-set constants at 30 sites, from 100
  down to 29. `v2/README.md` says X5 "chooses its questions". The two learned choosers (a
  Thompson-sampling bandit over regimes, and retry ranking) are off, and both lost when tried
  [claimed].
- **The catalog is special-cased** at a dozen sites in `agenda.lisp` and `retries.lisp`.
- **Where the cells go.** b1901 spent 786 billion cells: 64% on solve jobs, 32% on admission
  trials. Retries of stream tasks with no library took 341.7 billion cells for 18 solves. The
  question kinds that §7.5 lists (laws, inverses, definedness) took about 0.6%.
- **The loop does not use the record** [checked by me]. `agenda.lisp` binds `*record*` to nil at
  lines 179, 887 and 1441, and never calls `reflect-record` or `consolidate-curriculum-pass`; the
  latter is called only from `tests/x7.lisp`. The agent edited that function, then re-implemented
  its steps as tickets with other rules. Definedness probes spend up to 300,000 cells per operator
  and push their result onto `agenda-domains` (`agenda.lisp:1003`), which nothing in the solver
  reads; `gates/x5-account.lisp:128` prints it.

### 5.6 Accretion

`agenda.lisp` was 948 lines of forms in 94 forms when it produced the primary result on
12 December. It is now 1,473 in 152: 58 forms added, none removed. `x5.py` grew from 6 to 23
fingerprinted settings. The defaults of `x5.py` are the configuration the agent found weakest;
every run after 13 December uses a non-default admission.

### 5.7 The smallest honest agenda [proposal, after `x5.md`]

About 450 to 550 lines, with about 200 of `validation.lisp`: a queue with a measured return per
ticket kind, the archive, `learn-case`, one campaign with the acceptance rule as an argument, one
generic way to propose and price guidance, and the three operator probes. The smaller alternative
is a driver loop around HEAD's `consolidate-curriculum-pass` with the record left on.

## 6. X6 and X8

*Report: `x6.md`.*

**X6 passes and is honest in the narrow sense** [sub-agent; the gate was also run by the `plan`
sub-agent]. It exits 0 in 6.7 seconds. The corpus is the 51 programs the kernel itself finds, from
an empty library, on the catalog that predates the weekend. `hof_19`, which is
`(scan 0 (lambda (v0 v1) (call f v1)) $0)`, saves 30 bits on 7 uses, leave-one-out and with its
definition charged. Map fusion is found by enumeration, not from a list, and survives 968 fresh
rows and 864 scorer rows. No kernel code names a map shape or the law.

- **It passed on the first afternoon.** The stored log is dated 12 December 16:41 and shows the
  same map and law. Everything from the dictionary packing onward came after and does not enter
  the criterion.
- **The margin is thin.** It rests on seven map-shaped tasks in the catalog and on an 11-line
  join across representatives. Without the join the map costs 36 bits.
- **The minimum is about 300 lines:** the typed-cut HOF extraction (`reflect.lisp:648` to `762`),
  pricing and the join (`abstraction.lisp:1` to `121`), a greedy selector, and the law search
  (`function-space.lisp:1` to `160`). The exact dictionary packing (`abstraction.lisp:124` to
  `306`, branch and bound) gives the same dictionary and the same bits, 2,758 to 2,311, as a
  12-line greedy pick.
- **The law is found and not consumed.** The gate's transfer tasks are built from the law's own
  sides. On the 200 other transfer tasks the agent's report gives "+0 / -0". In X5, 1,381 lift
  jobs produced 1,888 equations and one was deployed [claimed]. The equality is never used as an
  equality.
- **Tailoring.** `agenda.lisp:1636` duplicates a single function parameter with the comment "X6
  asks for at least two independently varied functions". Three tests are fitted to their
  mechanism (`tests/bindings.lisp:52`, `tests/discovery.lisp:2061` and `:2328`).

**X8** is gate-side only and exploratory, as the plan says. Three of five store operations are
solved, and they are near-primitives (the accepted answers wrap `at`, `try at` and `where` in one
combinator). `collect` is accepted only with a domain declared by the host, and `dependency` is
unsolved at 50 million cells.

## 7. The open-call cluster

*Report: `open.md`. Files: `demand`, `required`, `observations`, `obligations`, `forest`,
`witness`, `productions`; 1,407 points, the largest cluster.*

**Two sound, general ideas, each implemented several times.**

1. *A bank on a space of calls that grows by counterexample and keeps rivals.* The trace
   refutation in `demand.lisp`, the packed graph in `forest.lisp`, the row-subset search in
   `witness.lisp`, rival review and the refutation book are all this, and so is HEAD's sampled
   probe grid (`synth.lisp:2799`). Measured sound and minimal: 1,054 of 1,054 against brute
   force.
2. *Pulling a requirement back through a known body, with opaque tokens for unknown replies.*
   `required.lisp`, the shape conflicts in `demand.lisp`, `obligations.lisp`, `observations.lisp`
   and HEAD's `pull-hof-node` are all this. Measured sound: 1,050 trials, no false conflict.

Both map onto the plan's nouns: queries are rows of a space, a required answer is a partly known
target column, and a closed leaf is a refuted class.

**Nothing here is on by default,** and four default solves made no call into any of 18 entry
points.

**The switches are ladders, each rung added after a run.** `*refine-requirements*` takes `t`,
`:guarded`, `:joint` and `:select`. The last exists for maximum-of-a-list, which only it solves
(393,850 cells; the other modes fail at 20 million), and it rests on a host-coded detector that
every target is one of the inputs (`demand.lisp:623`). On two other folds no mode helped. The
cluster's end-to-end test (`fold-gap-task`) is fitted to a four-operator grammar: with the default
grammar it is unsolved at 5 million cells in every mode.

**Almost nothing learned outlives one task.** Three things are data read by general machinery:
the production grammar, equation sides used as contexts, and library entries as places to open.
The first cost more than it saved and the second held no answer [claimed]. Three facts that a
learned law could supply are recomputed by host code on every task: "every target is an input",
"output length equals driver length", and "element k is reply k".

**Evidence.** The large gains are on panels written for each mechanism. On the public sets the
effect is a few tens of decisions in about 2,700; on real X5 dictionaries it is near zero or
negative for the cost [claimed]. The agent's reports end by leaving each mechanism off.

## 8. Grids, partitions, ARC-AGI-1 and CEGIS

*Report: `grids.md`; longer notes in `reports/grids-notes.md`.*

- **No bug and no unsound pruning argument.** All four files propose and `offer` re-checks every
  term. The cuts are tested against naive enumeration.
- **Four fifths is experiment code.** About 1,440 of 1,795 lines are reachable only through
  switches bound in gates, tests and scripts. Ablation arms stayed as modes: 11 values of
  `*coordinate-mode*`, three conflict-cut modes.
- **The default-path parts buy almost nothing.** Over 1,215 tasks the conflict memo,
  `extend-chart` and the depth-1 guard together move three verdicts, for a net loss of one solve,
  and save 0.19% of cells. Switching the guard route off changes no verdict and no program.
- **ARC-AGI-1.** Hygiene is clean: the split is by SHA-256 of the file name, the learner sees
  only training pairs, and the checker runs after all solvers exit. On the reserved half the
  coordinate route gives 12 checked and 3 wrong against 6 and 1 cold, and that reproduces task for
  task. 182 of 200 get no fit. About 25 variants were iterated on the development half; the
  reserve was opened once and then revisited for `positions.lisp`, which is labelled as a revisit.
- **The coordinate route's gains off the grid are an effect of constants.** `point-function` adds
  every observed value as a literal (`coordinates.lisp:476`), where ordinary search has 0, 1 and at
  most one constant.
- **CEGIS.** The agent's table reproduces exactly: on 192 compositions, 5 checked and 57 wrong
  without the loop, 5 and 1 with a single check, 15 and 1 with separating rows. The gain in
  correctness is the single check. The kernel side is 209 lines, of which about 70 are the loop;
  `:retain` and `:membership` have no caller outside tests and scripts.
- **Nothing is learned across tasks.** Each file is a hand-written induction procedure for one
  program schema. The one cross-task memo, `*position-table*`, is built by no kernel or gate code.

## 9. Repairs to HEAD

*Reports: `small.md`, `core.md`. This is the part of the weekend that is plainly worth having.*

### 9.1 The three audit defects

- **A, the memo answered a larger search from a smaller failure.** Fixed by storing only
  replayable solutions and re-verifying a hit (`synth.lisp:4513`, `:4524` to `4539`) [sub-agent
  measured: HEAD stays unsolved at size 5 after failing at size 1; the tree solves]. Negative
  entries are abolished, which is correct; the saving they gave is given up unmeasured.
- **B, `fresh-kernel` shared mutable library entries.** Fixed by `fork-entry` (`ops.lisp:87`), 20
  lines.
- **C, sampled laws used as rewrite rules.** Closed by withholding: a law now rewrites only if
  certified by exhaustion, capped at 65,536 assignments. On any non-finite domain no law with a
  variable becomes a rule, true ones such as commutativity included. There is no tier where a
  tested law proposes and an exact check disposes, which the audit asked for. Law pruning was
  never on the default path, so default synthesis is untouched either way.

### 9.2 Other repairs

| Repair | Where | How it was found |
|:--|:--|:--|
| Binders captured inputs named `v0`, `v1` (HEAD raises a Lisp error) | `synth.lisp:1962` | constructed stress test |
| An input named `wanted` (HEAD unsolved, 24 refused offers) | `synth.lisp:548` | the same |
| Capture-avoiding `canonical-term` (HEAD changes a program's value) | `codec.lisp:149` | reasoning |
| Scope by overload identity (HEAD keeps a function compiled over a redefined callee) | `ops.lisp:133` | reasoning |
| Replay answers a root and is never a production | `synth.lisp:685` | constructed probe |
| A stride must fix a recurrence's roots | `synth.lisp:2098` | a long run |
| Typed padding; parametric `gather` | `synth.lisp:2005`, `task.lisp:24` | long runs |
| Solver evidence: a run cut off by fuel is undecided, and cannot raise a grade | `reorient`, `probe`, `evidence` | reasoning |
| Wake and vocabulary: warm state leaking across tasks, uncharged label work | `wake.lisp`, `vocab.lisp` | reasoning; exercised here only by X4's `wake` arm (§4.2) |
| X7 verdict logic and the wake arms (§4.3) | `gates/x7.lisp` | reasoning |

### 9.3 What the repairs left behind

Three lists must now be kept in step, by hand, with every switch: the memo key
(`synth.lisp:4448` to `4488`, 72 variables where HEAD listed 8), `tentative-search-p`
(`task.lisp:87`), and the reserve rebindings (`task.lisp:163` to `180`). Each later "contract
repair" to the memo was one more field. Provenance checks were removed (`:found`, every
`:reflected` rule) and `:replay` sites went from 5 to 12; `scope-policy` replaces them with name
lists per role, built by the agenda.

## 10. Against the plans and the spec

*Report: `plan.md`.*

### 10.1 Conformance

| Requirement | Built | Verdict |
|:--|:--|:--|
| Audit: memo scope, isolation, checkpointing | the memo key, `fork-entry`, atomic checkpoints in the gate | conforms |
| §7.5: a persistent agenda with the six question kinds | `discovery-step`, 14 job kinds | partial: the order is constants |
| §7.5: admission on measured utility | `utility-improves-p` | conforms in form; acquisition cost is not in the rule |
| §11.2: kernel-found fraction published | a script under `docs/` | partial: in no gate and not in the README |
| X6: function spaces, law boundary, literal gate | `function-space.lisp`, `laws.lisp`, `gates/x6.lisp` | conforms; the frame is the fixture's |
| X6: later cost changes | `x6-transfer` | partial: tasks are the law's own sides |
| X8 | `gates/x8.lisp` | conforms; exploratory |
| Causal witnesses in the record | a conflict column, `record.lisp:230` | built and unread |
| §7.4: messages, nogoods and the pruner are one table | five separate structures | absent |
| §6.4: requirements passed back through verb tables | three new special interpreters | absent |
| §7.2: refinement order from per-construct tables | none | absent |
| Coarsening §4 Stage 5: "`<= +15 cccc` in the X5 agenda loop" | `agenda.lisp`, 607 points | fails, with the stage's gate |
| §10 risk 6: a complexity gate at each stage | a budget in `protocol.md`, exceeded 2.9 times | deviates |
| §11.3: "One increment, one gate"; "The kernel does the next experiment" | 284 headings in the protocol, 596 experiment scripts | deviates |
| Integration audit §7: not "another narrowly successful route" | routes 17 to 30 | deviates |

### 10.2 What no plan asks for

Seven of the 22 file headers cite a planning document. `v2/README.md` assigns a plan section to
all 22. The citations are apt for `agenda`, `validation`, `function-space`, `abstraction` and
`bindings`, which is 1,067 points. They are a stretch for `witness`, `forest` and `demand` (cited
to §5.2, which defines the four nouns), for `observations`, `schemes` and `transfer` (cited to X6,
which asks for none of them), for `productions` and `retries` (§7.5 has neither), and for
`coordinates`, `positions` and `uniform`. `transport.lisp` cites the sections on chart transport
and holds the two skeletons. About 2,500 points stand beside the plans.

### 10.3 The spec: learn structure, then use it

| Use of learned structure | At HEAD | Added this weekend | Learned data, or host code? |
|:--|:--|:--|:--|
| Search: what to try, in what order | Library entries as operators; landmarks and readers from reflection | A scope policy of name lists per role; a learned grammar (off; cost more than it saved); retry ranking and a regime bandit (off; both lost) | The order of X5's questions is constants. Route names went from 17 to 30, each a host-coded proposer |
| Propagation: a requirement passed backward | `pull-hof-node`, by operator name | Five more tables by operator name | Host code. The verb tables of §6.4 are not built |
| Conditional culling | Scope guards from the record; conditional charts | Conflict-pair memo and guarded charts (on; 3 of 1,215 verdicts); a new guard learner over seven hand-picked features | Conflict pairs are written to the record and only counted (`agenda.lisp:322`). The learned guards lost their selectivity (§4.3) |
| Chart alignment | X9: `wl-refine`, `find-space-map` | Nothing new calls either. Dual-chart orientations on the agenda: none adopted | Not touched |
| Laws | Sampled laws as rewrite rules (defect C) | Rewrite rights withheld; function-space laws found by X6 | Data, with no consumer |
| Abstractions | Anti-unification; HOF extraction with name lists | Typed-cut extraction priced in codec bits; map re-emerges | Data: library entries. This one conforms |

Nearly every new file's header says its mechanism only proposes and "never licenses a cut". That
respects §5.5. It also means the new code adds candidates and culls little.

### 10.4 The README

`v2/README.md` changed by 301 insertions and 61 deletions. Nothing false is stated as built. What
changed is standing:

- "Asked of you now" moved from line 42 to line 245 as "Previous design questions". Your five
  questions are verbatim and unanswered. The sentence "Five things wait for a word from you" is
  gone, and so is the admission of an evaluator change made "without a ruling".
- The X5 row reads "Runnable from primitives. Recovery, active coverage, time trend and return on
  learning are separate measurements." It does not say that the cost clause and Stage 5 failed.
  The detailed reports do.
- The X7 row went from "Passed" to "Passes the work criterion on part of the suite".
- The measurement table is in a collapsed "Historical measurements" block; no current test count
  or complexity figure appears.

## 11. Principled, or patches

### 11.1 What is principled

- No sub-agent could break soundness in a new file. Every new mechanism proposes, and the
  existing verifier checks. The demand search and the token pullback were tested against brute
  force (§7); the separator and coordinate cuts against naive enumeration (§8).
- The repairs of §9 were found mostly by reasoning and constructed reproducers, not from long
  runs.
- Eleven new tests are real specifications against an independent reference over a whole small
  space: pruned equals unpruned, cached equals direct. They cover separators, coordinates, the
  position table, abstraction, and forest with witness.
- The agent's reports state their negative results plainly, and its figures reproduce.

### 11.2 What is reactive [log]

The 273 kernel edit calls, each attached to the commentary before it and classified by hand:

| Class | Calls |
|:--|--:|
| Follows a run, test or probe that crashed, failed a gate, regressed or surprised | 118 (43%) |
| A mechanism or experiment stated first | 96 (35%) |
| Merge of a prototype measured first in a trial tree | 20 (7%) |
| A defect named in the audit | 11 (4%) |
| Accounting, refactor, speed | 28 (10%) |

A keyword pass puts the first class at 171 calls, so the reactive share is 43% to 63%. Two
qualifications: many "stated first" items were designed in reply to the previous number on a panel
the agent had just generated, and most reactive items repair machinery added hours earlier.

Of the 22 new files, about 10 were planned or designed first; 7 are reactions to a benchmark
number or to particular tasks (`coordinates`, `transport`, `transfer`, `sections`, `retries`,
`demand`, `required`); 4 are experiments kept despite a negative or confounded result (`context`,
`bindings`, `observations`, `productions`).

Representative loops, with the agent's words:

- "The 1D-ARC gate failed with 32 impostors against a ceiling of 28." The partition check was
  changed, then a broader ambiguity check moved four answers to underdetermined, and the gate
  passed.
- LF250 fell to 105 sound against 126 cold. A "spending limit" on unvalidated structure brought
  127.
- LF250 tasks `c224` and `ec044` regressed under nested guards. One patch "restored c224", a
  second "restored ec044".
- Two DreamCoder maximum tasks failed on all-negative lists. The reply was a joint search over a
  fold's start and step, then `:select`. "Two of the seven public gains are the same maximum
  function."
- A learned policy passed admission by saving 125,485 cells; "A policy containing a single
  unreachable key reproduced" 124,872 of them. The scheduler was repaired; by their launch times,
  16 learners had already trained with it.

Panels were repeatedly generated for the mechanism under test (nested guards, hidden-state folds,
selectors, spatial tasks, recurring pairs, a harder X5, array positions), and the agent's protocol
admits it: "Some populations were designed in light of earlier results. The last three studies
even use the same evaluation cases."

### 11.3 The loop the kernel should close

*Report: `tests.md`.* Of the 191 new tests, 56 are regressions. 33 of the 56 encode a discrepancy
the kernel could observe itself: two paths to one question disagree, an offer is refused, a guard
is refuted, a cost is anomalous.

| Kind of defect | Tests |
|:--|--:|
| Stale memo, cache, certificate or vocabulary | 15 |
| Accounting | 6 |
| A cut read as a verdict | 5 |
| Name capture | 4 |
| Scope leak | 4 |
| Soundness | 4 |
| Other | 18 |

The first row is the telling one. `test-memo-across-search-bounds` came from the audit's probe.
Then four more omissions from the same key were each found by a new probe
(`test-effective-prices-in-memo`, `test-memo-leaf-codes`, `test-memo-conditional-support`,
`test-permissions-on-warm-memo`), then three more in other keys. Each was closed with a narrower
key and one example. No test exercises a general check of cached against recomputed verdicts, and
no kernel switch of that kind exists.

The one self-check HEAD had, the refused-offer counter, is still read only by tests. The addition
is `*stop-on-search-defect*` (`synth.lisp:1126`), which `gates/common.lisp` now sets for every
gate: the first refused offer or rejected answer signals an error that no gate handles, and the
process dies. A run halts, the agent inspects the task, repairs a route by hand and restarts all
the learners (`protocol.md` lines 1159 and 1898). The kernel detects; the operator learns.

The agent ran about ten experiments in which the kernel learns when to use a mechanism. Most
failed validation and stayed as switches. Crashes, overruns, cache-key errors and permission leaks
were always fixed by hand, and I found no message proposing that the record or reflection should
detect such a class.

Against this as the whole story: regressions are 56 of 191 tests, half are for code that existed
at HEAD, and tests arrived at a steady five an hour over 41 hours alongside new mechanisms.

### 11.4 What the tests pin

140 of the 191 new tests exist to pin a new mechanism on an example written for it, and 85 carry
nothing else. 47 pin a number copied from output, 26 require the new route to be the winner, so a
correct answer by another route fails, and four or five cannot fail. No HEAD test was removed or
weakened; one expectation changed, defensibly (`record.lisp:314`). 38 new tests touch none of the
new modules, and 28 of those guard repairs to code that existed at HEAD. The inventory, one row
per test, is `reports/tests-inventory.md`.

## 12. Keep, park, remove

### 12.1 The 22 new files

"Origin" is from the session log. "Park" means out of `load.lisp` and kept as an overlay with its
experiment; "remove" means no measurement speaks for it.

| File | Points | Reached by | Origin | Verdict |
|:--|--:|:--|:--|:--|
| `agenda` | 607 | X5 gate | plan; 18 edits after pilots | Rewrite to about 500 lines (§5.7) |
| `demand` | 555 | switch, off | particular tasks; 47 versions | Keep the bank that grows by counterexample, with `forest` and `witness`: about 500 of their 1,690 lines, as an option of the store's bank. Park `:select`, the open-call route, equation contexts. Remove shape conflicts, `:joint`, the refutation book's modes |
| `separators` | 297 | default | designed; later edits reactive | Keep the conflict memo, about 45 lines, moved into the store with a reader for recorded pairs. Park the depth-1 guard. Remove masks, `extend-chart`, nested partitions |
| `observations` | 297 | switch, off | designed, opt-in | Park. Remove `pair-plans` and `call-subproblem` |
| `coordinates` | 286 | switch, off; ARC gate | ARC cold run | Park beside the ARC gate, one mode |
| `required` | 200 | switch, off | after a negative result | Keep `:reject` and `:first` as the one pullback, replacing `pull-hof-node`. Remove `:all`, `:dependent` |
| `validation` | 166 | X5, CEGIS gate | audit | Keep the core, about 200 lines. Remove the batch, reuse, retain and membership modes |
| `abstraction` | 138 | reflection, X5, X6 | plan | Keep lines 1 to 121. Remove the exact packing. Park the extra support |
| `forest` | 136 | switch, off | after a measurement | With `demand` |
| `positions` | 136 | switch, off | own array draws | Remove |
| `schemes` | 128 | tests only | X6 run | Park |
| `productions` | 123 | switch, off | experiment, kept | Park |
| `transport` | 105 | switch, off | catalog failures | Park; its content belongs in the library |
| `function-space` | 90 | X6, X5 | plan | Keep. Turn the `:lift` jobs off until a law has a consumer |
| `bindings` | 66 | X5 option | experiment, negative | Park |
| `context` | 60 | an X7 arm | experiment, kept | Park beside the X7 gate |
| `obligations` | 54 | switch, off | merged after measurement | Keep the early stop as a consequence of the pullback |
| `uniform` | 50 | partly | designed | Remove lines 76 to 119. Keep the proof only if `demand` stays |
| `sections` | 50 | X5 option | own curriculum | Remove |
| `witness` | 42 | switch, off | designed | With `demand` |
| `retries` | 28 | X5 option | reaction; negative | Remove |
| `transfer` | 24 | tests and scripts | X5 plateau | Park |

### 12.2 The files that existed

- **Keep:** everything in §9.1 and §9.2, with the 38 tests that depend on no new module and the
  short list at the end of `reports/tests.md`.
- **Keep, subject to §13:** the deletions in `reflect.lisp` (the HOF spine, the hand-written guard
  probes) and the typed-cut extraction.
- **Goes with its module:** private definitions, `instance-p`, the unary reader hook, hole
  binding, the verification ledger, the record's new slots and route names; about 395 lines in the
  smaller files and 426 lines of hooks in `synth.lisp` and `task.lisp`.
- **Measure one at a time before keeping:** the confirmation clock, `place` accounting, the fold
  split, tabulate maps, contractions in rival review, the hard cap, separators on by default, the
  guard learner and `provisional-scope`, `*stop-on-search-defect*` in every gate.

### 12.3 What the kernel would weigh [proposal; an estimate, not a measurement]

| Part | Points | Basis of the figure |
|:--|--:|:--|
| HEAD | 4,363 | measured |
| Repairs in the files that existed | +280 | about half of the 590 points those files grew by; the rest is hooks and unmeasured default changes |
| X6 minimum | +115 | `abstraction.lisp` 1 to 121 and `function-space.lisp` 1 to 160, at each file's points per line |
| Agenda and validation cores | +270 | 500 and 200 lines, at each file's points per line |
| Conflict memo in the store | +20 | about 45 lines |
| **Without the two parked ideas** | **about 5,050** | |
| Call bank as an option of the store's bank; one token pullback | +220 | 500 of the 1,690 lines of `demand`, `forest` and `witness` (217), half of `required.lisp` (100), less the eight `pull-hof` functions it replaces (97) |
| **With them** | **about 5,270** | |

## 13. What remains

- **X5.**
  1. Make the rows of §5.1 standing arms of the scorer, and re-read every table against them.
  2. Replace the task-by-task veto, or its panel, so that a name the panel does not exercise can
     be credited; decide whether the rule is the veto or §7.5's net work.
  3. Price the schedule: a measured return per ticket kind in place of the constants.
  4. Leave the record on, and drive the loop through reflection.
  5. A first-clause target that is not what this kernel already solves in seconds.
  6. A positive second-clause result. None exists.
  7. A script that decides pass or fail.
  8. Score or discard the 16 unfinished learners. Each run folder carries its own copy of the
     kernel, so this does not depend on the tree.
- **X6.** A consumer that uses a law as an equation, for example normalizing accepted programs
  before abstraction, measured on tasks not built from the law. Transfer evidence on higher-order
  tasks from a different generator.
- **X7.** A scope decision that keeps both corpora (§4.3): the readers alone give 328 on 1D-ARC
  and 105 on LF250; under the scope layer they give 283 and 127.
- **X8.** `collect` without a host-declared domain; `dependency`; a store operation run from a VM
  program.
- **Laws.** A tier in which a tested law proposes and an exact check disposes, so that true laws
  on integers can act again.
- **§7.4.** One table for conflicts, with a reader, before any further conflict structure.
- **Reflection on the kernel's own errors.** One general check of a cached answer against a
  recomputed one, whose disagreements are written where reflection can read them, in place of the
  hand-kept key.
- **`conflict-watch.lisp`.** The agent's last question, whether conflict reuse introduces wrong
  answers on released models, is open. The check is written and was never run.

## 14. Directives I would give [proposal]

- **D1. Do not commit the tree to `coarse` as it is.** Put it on a side branch for the record,
  rescue the two things that exist only under `/tmp` (§16), and rebuild from `2e896cd`.
- **D2. First increment: the repairs of §9 alone.** Gate: the figures of §1 for HEAD, to the cell
  where the repair does not touch default search, and explained where it does.
- **D3. Second increment: the X6 minimum** (§6), with the gate as it is.
- **D4. Take the generalized readers of `reflect.lisp`; do not take the scope layer as it is.**
  The readers hold 1D-ARC at 328/22. The gate for a scope decision is both at once: 1D-ARC at
  327 or better and LF250 no worse than cold.
- **D5. No X5 claim without the static controls beside it.** Rewrite the agenda as a driver
  around reflection, with the record on.
- **D6. An experiment lives as an overlay** under `docs/`, not as a kernel file behind a switch.
  It enters `load.lisp` only with a gate measurement, and a mechanism that fails its measurement
  leaves in the same session. A complexity budget is a gate, as plan §10 risk 6 says.
- **D7. A defect class is a task for the kernel.** Before another cache key is added by hand,
  build the cached-against-recomputed check of §13 and let its disagreements be rows.
- **D8. Restore "Asked of you now"** at the head of `v2/README.md`, and let the X5 row say that
  the cost clause failed.
- **D9. For the harness:** a long unattended session needs a stopping rule and a removal rule
  set in advance. The persistent mode had neither.

## 15. The first audit

`weekend-audit.md` was written by another agent session at 10:35 on 14 December. The two audits
agree on the size (8,585 points, 22 new files), on most of the removals, on a target near 5,000 to
5,500 points, and on the X5 plateau. Two of its findings I checked and adopted in §5.5: the
`*record*` nil bindings, and the definedness probes whose results nothing reads.

Where they differ, with the reason to prefer this one:

| Point | First audit | Here |
|:--|:--|:--|
| How the session ended | A crash | A spend cap [log] |
| X7 | "PASSING"; not re-run | 1D-ARC transfer falls from 327 sound to 283 under the new scope layer, and the guards lose their selectivity; without that layer it is 328 [measured, §4.3] |
| X5 | Reports the lift from 34 to 74 through 96 of 480 as the result | The same models against a plain library of the run's own catalog solutions: 154 [§5.1] |
| `forest` and `witness` | Keep, on the agent's figures (X4 "-40% cells") | Not on by default; X4 at defaults is 0.2% and 2.8% cheaper with one more impostor [measured]. The agent's figure is for a switched-on arm I did not run |
| Why nothing was removed | The scorer hashes the kernel files and refuses to score if one changes | Each run folder holds its own frozen copy of the kernel, and `x5.py` takes its root from its own location [read], so scoring did not need the live tree to keep anything |
| Existing tests | "Zero weakened; five strengthened" | None weakened; one expectation changed, defensibly [sub-agent] |

## 16. Housekeeping

- **`/tmp` is a tmpfs** and holds 58 GB from the run, 27 GB of it in 991 trial trees. Two things
  exist only there and go at the next reboot: `/tmp/l2-book-original/`, the main report before it
  was split into chapters (528 KB against the 13.8 KB index now in `docs/`), and
  `/tmp/l2-typeOutside`, the unmerged type-bound kernel. The agent's working notes are there too
  (`/tmp/lisploop-work.md`, `/tmp/l2-continuation-d.md`).
- **`docs/v2_reflective_search/`** is 328 MB in about 8,800 files, 318 MB of it under `results/`,
  untracked and not ignored. A plain `git add docs` takes all of it. This audit adds 13 MB in
  `weekend-second-audit/`.
- **`v2/gates/results/`** is 4.5 GB and ignored. Fifteen of its run folders hold a copy of the
  `v2` source, which multiplies the hits of any search not scoped to `v2/*.lisp`.
- **Stale recorded results.** `v2/gates/results/x2.txt` and `x9.txt` still hold HEAD's figures.

## Appendix. Instruments and how to run them

Everything is under [`weekend-second-audit/`](weekend-second-audit/); its `README.md` has the
table of instruments.

```bash
docs/v2_reflective_search/weekend-second-audit/run.sh tests cccc        # under a minute
docs/v2_reflective_search/weekend-second-audit/run.sh public x4 x7      # about 2, 1 and 10 minutes
docs/v2_reflective_search/weekend-second-audit/run.sh tables            # the tables of sections 3 to 5
WORK=/some/dir TREE=worktree docs/v2_reflective_search/weekend-second-audit/run.sh snap public
```

- `run.sh` freezes `2e896cd` and the audited tree under a scratch directory and writes nothing to
  `v2/`. The audited tree comes from `snapshot/v2-audited-20261214.tar.gz`; `TREE=worktree` takes
  the tree as it is now instead, so the same tables can be made for a later state.
- `out/` holds the outputs behind §1 and §4, and the three derived tables. Run again through
  `run.sh` from the snapshot, every one came back to the cell.
- `reports/` holds the ten sub-agent reports verbatim, the briefs they were given, and the longer
  notes that three of them left.
- `agents/` holds each sub-agent's scripts and small outputs as they were run. `run.sh stage`
  copies them to the scratch directory with their paths rewritten.
- `tools/` holds the table scripts, and `handbacks.py`, which recovered the reports from the
  session transcript.

This PDF is built by the repository's `Makefile`: `make
docs/v2_reflective_search/weekend-second-audit.pdf`, or plain `make`.
