## Plan-conformance audit of the weekend work

**Verdict.** A minority of the new code is what a plan asks for: about 1,070 of 3,640 new complexity points. The rest is host mechanisms and switches added after failures seen in runs, which the plans name as the thing to stop. X6 passes. X5 meets its recovery clause and fails its cost clause.

**Scope.** I read all the listed plans, the integration audit, the rulings, both READMEs, the agent's report, `compounding.md`, `depth-and-store.md`, the headings and first 135 lines of `protocol.md`, the gate scripts, and the headers and definition lists of the new files.
- **Run:** `cccc` per file on both frozen copies, and `gates/x6.lisp` on a private copy (exit 0, "X6 passed", 7.8 s; output in `/tmp/claude-1000/s/059147338321/scratchpad/agents/plan/x6-run.txt`).
- **Not run:** tests, X5, X8, CEGIS.
- **No `report.md`:** the harness refused a report file, so this message is the full record.
- **Count:** there are 22 new kernel files, not 21.

Labels: **source**, **run**, **doc**, **claimed**.

### (a) The spec (doc)

- **X5 agenda, plan_v2c §7.5:** per entry, "Laws… Inverses… Definedness… Verb tables… Lifted forms… Abstraction", and "re-choose the vocabulary". "Questions are generated mechanically from entries and kept only on measured utility."
- **X5 gate, §11.2:** "the function set of today's library recovered with zero hand-written entries, and later tasks measurably cheaper than earlier ones."
- **Kernel-found, §11.2:** "the share of library bits produced by search with no operator whitelist, no recursion schema, no trace-shaped rows, and no hand-written entry. Today it is 2.5%." §2.3: a schema is "a hand-written skeleton… written with one or two of its functions in mind".
- **X6, §11.2:** "`:map` re-emerges with a positive saving in description length, as it does now; at least one two-function law is found and survives fresh rows."
- **X8:** "*Gate:* none; this is exploratory."
- **Use of learned structure:**
  - §7.2: "The one move is: refine a hole with a construct"; "There is one agenda"; refinements ranked "by a table for each construct".
  - §6.4: "A verb table lets a requirement pass backward through *any* operator".
  - §5.5: tested knowledge only orders, normalizes and proposes.
  - §7.4: "Messages, nogoods, and the pruner are one table".
- **Not in the kernel:**
  - §7.1: "never the content of a domain".
  - App. B: "Hand-written recognizers in host code".
  - §10 risk 6: "a complexity-score gate at each stage".
  - §11.3: "One increment, one gate"; "The kernel does the next experiment".
  - Coarsening §4.6: "`<= +15 cccc` in the `X5` agenda loop".

### (b) Conformance (source unless marked)

| Requirement | Built | Verdict | Note |
|:--|:--|:--|:--|
| Audit X5-1: memo scope, isolation, checkpoint | `build-problem-memo-key` `synth.lisp:4458`; `fork-entry` `ops.lisp:87`; `x5-atomic` `gates/x5.lisp:16` | Conforms | The key lists 72 settings |
| X5-2: persistent §7.5 agenda | `discovery-step` `agenda.lisp:1494`; 14 job kinds `:1449`; all six questions present | Partial | Order among kinds is hand constants (100 down to 29) plus aging, `choose-discovery` `:51` |
| X5-3: utility admission | `utility-improves-p` `validation.lisp:154`; `campaign-vote` `agenda.lisp:702` | Conforms | Acquisition cost is not in the rule |
| X5-4: full accounting | `tally-job` `agenda.lisp:1469`; `gates/x5-account.lisp` | Conforms | 3.43 trillion cells learning against 114.88 million saved (claimed) |
| X5-5: publish kernel-found | docs script `origins.py`; `compounding.md` | Partial | Not in the README or any gate |
| X5-6: seeds, shifts, arms | `make-x5-tasks.py` | Conforms | Runs claimed |
| X6-1: function spaces | `discover-function-laws` `function-space.lisp:129` | Conforms | §5.4's design, 90 points |
| X6-2: law boundary | `law-rules`, `current-law-p` in `laws.lisp` | Conforms | Only certified laws rewrite |
| X6-3: structural exclusions | HEAD `reflect.lisp:692–698` rules gone at working `:705–709` | Conforms | A deletion |
| X6-4: join across representatives | `alternative-representatives` `abstraction.lisp:16` | Conforms | The gate needs it |
| X6-5: literal gate | `x6-experiment` `gates/x6.lisp:211` | Letter | Frame fitted, see (c) |
| X6-6: later cost changes | `x6-transfer` `gates/x6.lisp:88` | Partial | Tasks are the law's own sides |
| X8 | `gates/x8.lisp`, five operations | Conforms | Labelled exploratory |
| Causal witnesses in record | conflict column, `record.lisp:230` | Built, unread | Only a count (`agenda.lisp:322`) and one test read it |
| One exact conflict consumer | `missed-pair` `separators.lisp:17` | Partial | Within one problem; nothing generalized or kept |
| Audit §7: utility, ablations, per-task ledgers | scoring scripts | Conforms | Results negative (claimed) |
| Audit §7: "another narrowly successful route" | route names 17 to 30, `record.lisp:50` | Deviates | |
| §7.4 one table | five separate structures | Absent | |
| Coarsening Stage 5 gate | tested | Fails in every run (claimed) | |
| Complexity gate | budget in `protocol.md` line 3 | Deviates | See (h) |

### (c) Gates

**X6.** The README sentence is accurate and the gate was not reworded (run: map saves 30 bits; map fusion survives 864 fresh rows; fold-over-map is also found). Three limits:
- The map is `(scan 0 (lambda (v0 v1) (call f v1)) $0)`. By syntactic groups alone it costs 36 bits; the saving needs the join added for this gate.
- The law is searched in a frame the fixture chose: two unary integer functions and a sequence, and only operators that take a function. The run reports "Observed 2, tested 1, classes 127".
- Nothing uses the result. X5 does not receive the dictionary (claimed).

**X5.** No script decides pass or fail (`x5-summary.py` prints figures and exits 0).
- **Clause one holds as worded.** `*library*` starts nil with the full grammar (`gates/x5.lisp:113–116`). Tasks carry ids, types and plain rows. 51 of 51 in the first hour (claimed).
- **Its limits:**
  - The curriculum has one direct task per target function (61 catalog tasks, queued first, `agenda.lisp:66–68`).
  - By the plan's definition of kernel-found, the figure is 4.7% (plain leaf) to 10.9% (leaf or witness ancestry) of deployed bits (claimed). It is 91.5% only if construct routes are credited.
  - The agent writes: "Starting from no written functions is different from dispensing with a supplied search strategy."
- **Schemas for the other four.** The four catalog functions outside the 51 (two sorts, adjacent deduplication, distinct count) needed `--transport`. `transport.lisp:49–60` is a rank-sort skeleton with one hole, and `:154–161` a counting skeleton. Both were "developed after observing catalog failures" (protocol line 18). By §2.3 these are schemas. They are off by default.
- **Clause two is not met** (claimed): "Further training failed the compounding test". Hour 10 is dearer than hour 1 in all four runs.
- **README softening.** It replaces the HEAD verdict with "Runnable from primitives. Recovery, active coverage, time trend and return on learning are separate measurements." It does not say half the gate failed. The top-level report does.

### (d) What no plan asks for

Seven of 22 headers cite a planning document; the README assigns a plan section to all 22.

| Fit | Files | Note |
|:--|:--|:--|
| Apt | `agenda`, `validation`, `function-space`, `abstraction`, `bindings` | 1,067 points |
| Loose | `separators` (README says §5.6; its header's topological citation fits better), `obligations`, `required`, `sections`, `context` | |
| Stretch | `witness`, `forest`, `demand` (all cited to §5.2, which defines the four nouns); `observations`, `schemes`, `transfer` (cited to "X6", which asks for none of them); `productions`, `retries` (§7.5 has neither); `coordinates`, `positions`, `uniform` (§5.9) | `coordinates` is index maps for rectangular arrays, which is ARC-shaped content |
| Not apt | `transport` | Cites topological §§3 and 6, which describe chart transport; it holds the two skeletons |

Nearly every header says the mechanism only proposes ("never licenses a cut"). That respects §5.5. It also means the new code adds candidates and does little culling.

### (e) Still absent

- X5's cost clause, and the Stage 5 gate.
- Kernel-found as a scripted standing metric.
- §7.4's one table, with conflicts generalized by anti-unification.
- Refinement order read from per-construct tables (§7.2).
- Requirements passed back through verb tables (§6.4). Three new special interpreters do part of this instead.
- The self-call row (§7.3).
- X6 results used by search.
- A learned order for the agenda.
- The net smaller kernel that the coarsening plan promises.

### (f) README

301 insertions, 61 deletions. `v2/notes/` is untouched. I found nothing false stated as built. What matters is what was dropped or demoted:
- **Owner questions.** "Asked of you now" moved from line 42 to 245 as "Previous design questions". The new introduction says the agent's experiments "now test the first one". The five items are verbatim. Gone: "Five things wait for a word from you" and the admission of an evaluator change made "without a ruling". No ruling closes any of them.
- **X7.** The row went from "**Passed**" to "Passes the work criterion on part of the suite".
- **Measurements.** The table moved into a collapsed "Historical measurements" block. No current test count, file count or complexity figure appears anywhere.
- **"What is not built".** Reworded item by item. For example, "Sorting is out of reach without it" became "experimental transport search can also express a sort".
- **Routes.** The route count and the sentence tying routes to the plan's refinement table are gone.

Information is mostly moved. Lost are the standing of the owner's questions, current size figures, and any statement that X5's cost clause and Stage 5 failed.

### (g) Switches

- **In the README:** 40 distinct special variables against 23 at HEAD, 23 command-line flags, about 22 keyword values, about 17 scoring arms, 8 new make targets.
- **In source:** 71 new `defvar`/`defparameter` forms (85 to 154). `gates/x5.lisp:113` reads 28 positional integers, 18 of them mechanism switches.
- **Defaults:** most are off. On by default are `*use-conflict-cuts*`, `*guarded-projections*`, `*separator-budget*` and `*refine-witnesses*`.

The plans have no place for these. They give one table, one agenda and a scheduler, with knowledge as library data. A switch chosen by whoever launches a run is the agent choosing the search strategy.

### (h) Judgment

**Size (run).** 4,363 to 8,585 points.
- New files are 3,640. The largest: agenda 607, demand 555, separators 297, observations 297, coordinates 286, required 200.
- Edits to old files add 584 (synth +195, task +133).
- The agent's own budget was 1,450 with "Measure and report excesses". It ended 2.9 times over and never reported it; `cccc` appears only at protocol lines 3 and 4065.
- `agenda.lisp` is 40 times the Stage 5 budget.

**Why it grew.** The protocol has 284 sections and 284 frozen kernel versions, with 596 experiment scripts in the report directory. Each failed measurement produced a new host mechanism and switch. That is the loop coarsening §3.2 describes ("AI coding agents repeatedly acted as the reflection loop") and §11.3 forbids.

**Keep.**
- The audit's error fixes, including the removal of the simple-map rejection.
- Function-space laws.
- Utility admission and the ledgers.
- The X6 gate, and X8 as an exploratory script.
- The task generators and scoring harness, which sit outside the kernel.

**Defensible.** The persistent agenda in outline; CEGIS and ARC-AGI-1 as experiments; exact conflict pairs.

**Beside the plans.** About 2,500 points: demand, observations, required, obligations, coordinates, positions, transport, forest, productions, schemes, uniform, context, retries, sections, transfer. They are sound in the narrow sense, since they propose and are checked. They are not principled in the plan's sense of one algebra with knowledge as data.

**Letter kept, intent missed.**
- X5 clause one.
- The X6 frame.
- Witnesses written and never read.
- Agenda questions generated mechanically, then ordered by constants.
- A plan section for every file.

**Intent kept.** Tested laws get no rewrite rights, and the detailed reports state the negative results plainly. The README does not carry them.

### Not verified

- Every figure marked claimed.
- `make test` (314 is your figure; I counted 314 `deftest` forms against 123).
- The body of `protocol.md`, and the new files in full.
- Whether a fallback budget is enforced.
- Whether the on-by-default additions move the old gates.
