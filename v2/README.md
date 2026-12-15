# The topology-geometry kernel (`v2/`)

This directory holds the kernel written from `../docs/plan_v2c.md`. The Common Lisp sources are listed [below](#what-is-here). Nothing here loads code from `v1/`, and what was carried over is named in the file that carries it. (The copy of v1 that used to be in this directory, with the changes of the earlier v2 plans, is in git history: `git show a4e19fa:v2/...`.)

The [integration audit](../docs/v2_integration_audit.md) describes the revision at `2e896cd`. The [follow-up](../docs/v2_reflective_search.md) tracks the changes since then, including the cost of learning and losses on harder tasks. See the [reproduction guide](../docs/v2_reflective_search/README.md) for pinned revisions, command lines and per-task results. Older measurements and rulings are retained below for context.

## Where things stand (14 December 2026)

A solve checks the observations available to search. The gates also score the result on independent rows. Distinguish entries in a solution archive from the smaller dictionary admitted for future search. Names and the policy for using them can move transfer in opposite directions.

| Plan | Question | Stage | State |
|---|---|---|---|
| X1 | Classes and laws | A | Passes `make x1`. |
| X2 | Solvers from tables | A | Passes `make x2`. |
| X3 | Ladder from rows | B | Passes `make x3`. Of the 16 ladder questions, 11 have sound answers and five are underdetermined. |
| X4 | Vocabulary and verb tables | C | Gate relaxed by the [3 December ruling](notes/x4-gate-relaxed-2026-12-03.md). Measured separately on a supplied library and on learned ones. |
| X5 | Compounding over hours | C | Runnable from primitives. Recovery, active coverage, time trend and return on learning are separate measurements. See the [results](../docs/v2_reflective_search.md). |
| X6 | Abstraction over spaces of functions | D | Passes `make x6`. A learned map saves 30 bits, and map fusion survives fresh rows. |
| X7 | Reflection | D | Passes the work criterion on part of the suite. Replay, caching and transfer across families give different answers. |
| X8 | Self-description | D | `make x8` compares five operations on store data. Exploratory. |
| X9 | Maps between spaces | C | Passes `make x9`. |

### What runs in a solve

| Use | Interface | Meaning |
|---|---|---|
| Ordinary task | `solve-task` | A checked fit of the given rows. Rival sampling can make the solver abstain. No training or private test examples. |
| Local conflict | `*separator-budget*`, `*guarded-projections*` | Retain conflicts that rule out a family of projections. One guarded split by default. A positive integer above one allows deeper paths. |
| Counterexamples | `solve-with-counterexamples` | An explicit caller-supplied oracle, with solving and checking paid from a common cap. The default solver has no oracle. |
| Open requirement | `demand-search`, `*refine-requirements*` | A failed execution refutes completions reproducing the same calls under that requirement. Success can expose rivals. Use `t` for strict operations, `:guarded` to add `if` and an in-scope `try`, `:joint` to try a fold's start and update together. Off by default. |
| Input origin | `*refine-requirements*` set to `:select`, `--select-inputs` | If the observed results occur among the original inputs, try a joint grammar restricting where the answer can come from. Positions and tests can still compute. Otherwise use guarded search. The ordinary search remains available. |
| Composition | `*scope-policy*`, `*use-packed-witnesses*`, `*stage-witnesses*` | License names in separate grammars. A packed search can split the class of the target on the next counterexample. A staged prefix gets up to one quarter of the budget. |
| Unknown function | `*use-linear-pullbacks*` | Ask which observations of calls suffice for the target. Try candidates under the resulting constraints and replay in the VM. Off by default. |
| Array coordinates | `*coordinate-mode*` | Try index maps or factor a value through one or more readings. The optional `:factor-coupled` uses proposed dimensions to suggest additional addresses. |
| Sets of positions | `*coordinate-mode*` | `:position` adds decisions on statistics along an axis to `:factor-coupled`. `:position-single` uses one test. `:position-direct` includes pairs but omits sharing between equivalent tests. See the [comparison](../docs/v2_reflective_search/position-results.md). |
| Selection by position | `*position-table*` | An optional cache shared across service requests. Work on validation panels and in a workshop is independent of its warm state. |
| Discovery | `discovery-step`, `gates/x5.py` | Charge for one task or one question about the library. Only a separate admission decision can make a proposal eligible for deployment. |
| History of programs | `--learn-productions` | Learn a grammar from checked solutions. Admission, service and withdrawal are all paid. Off by default. |
| Visibility | `call-with-private-definitions` | Retain a compiled dependency and withhold it as a separate search choice. |
| Retry order | `*rank-retries*`, `--rank-retries` | Optionally learn from failures. Reorder only stream questions at equal visit count. Search limits, eligibility and checking are unchanged. |
| Rectangular grids | `gates/arc1.py` | Exploratory [ARC-AGI-1 study](../docs/v2_reflective_search/grids.md#arc-agi-1-on-the-reserved-half) on public training tasks, with separate development and reserved halves. |

**A short run.** From `v2/` the following exercises a learner and then a separate scorer. Use `state` for a job limit and `h01` for the first completed hour. This example selects experimental features explicitly. Its 260 jobs exercise the interface and can stop partway through admission. The [full protocol](../docs/v2_reflective_search/protocol.md) uses independent expression sets, matched orders and controls.

```bash
make x5-tasks
run=$(mktemp -d)
python3 -I gates/x5.py --out "$run" --steps 260 --seed 1901 \
  --packed --split --admission witness-first --acquisition roots --relations
python3 -I gates/x5-score.py "$run" --checkpoint state --jobs 2 \
  --skip-ablations --arms cold library full no-relations
```

Use `--resume` with the original training options and a higher cumulative limit to extend a run. The runner checks the source, settings, data, checkpoint and committed journal. Scoring under the same destination has a separate resume check. Omit `--skip-ablations` for every deployed name and its transitive callers. The complete archives and commands are in the [reproduction guide](../docs/v2_reflective_search/README.md).

For a fixed amount of work, use `--cells N` instead of `--steps` or `--seconds`. If you supply several limits, the first one reached ends the run. One complete job may overshoot. To publish additional releases without stopping, add e.g. `--at-cells 30000000000 240000000000`. Score the first with `--checkpoint c30000000000`. Repeat the desired future thresholds when resuming. The runner cannot publish a past crossing retroactively.

To price the same model under different local searches, add `--arms cold full no-requirements guarded-requirements select-inputs` to the scorer in place of the arm list above. `full` and `cold` both inherit the training setting. The other three hold the full library and guidance fixed. The `d-` columns in `info/jobs.tsv` and `tasks.tsv` describe work inside the reported totals. `d-hit` counts returned candidates in subproblems. See the [trace experiments](../docs/v2_reflective_search/requirements.md#the-value-can-move-even-if-the-rule-examines-it) for gains, mistakes and limits.

### What a learned name permits

A name has an implementation and a scope. Removing an active
definition also makes programs that rely on it unavailable. To
keep the implementation for existing callers, use
`(call-with-private-definitions names ledger thunk)` after any
omissions, with the owning kernel and library bound. Each name
must still be active at entry. Within the thunk public callers
may execute their private helpers. Search cannot choose those
helpers directly. The scope affects the solver's memo and policy
inputs. See [the omission tests](../docs/v2_reflective_search/x5-releases.md#is-a-good-dependency-a-good-search-choice).

A function value written as `(:fn name type)` refers to a particular
operator overload. This form can also occur in a sequence or tuple.
Read it against the dictionary that wrote it. A name alone cannot
identify a changed implementation. A stored term retains its
dependencies and the kernel checks their identities when using
the term. [The literal tests](../docs/v2_reflective_search/contracts.md#when-a-constant-can-call-code)
cover changed definitions and the limits of exchanging binary codes.

### Learning how programs are constructed

X5's `--learn-productions` enables `*learn-productions*` and
selects `--packed --split`. The agenda can propose, retain,
replace or withdraw a grammar built from checked solutions.
A release records the history prefix that earned the decision.
An archived expression can supply a way of building a program
even if that expression never became a library entry. Individual
operations still need permission to run.

After a packed composition search completes with no fit, an
installed grammar can use part of the remaining allowance to
propose other spellings. An interrupted search does not license
this attempt. The VM and the usual evidence test check proposals.
Compare `full` with `no-productions` at one checkpoint for the
direct effect. Compare independent learners with the option
enabled and disabled for its effect on discovery. See [the
grammar study](../docs/v2_reflective_search/learned-grammars.md)
and [the training design](../docs/v2_reflective_search/protocol.md#learning-the-grammar-inside-x5-on-higher-order-compositions).

### Learning and calling operations with unknown functions

The agenda can independently learn higher-order definitions and try
to infer their arguments. Both options default to off. For an X5 run
add `--infer-callbacks` to nominate definitions from accepted programs
and `--open-calls` to try the new search. The latter also works with
existing library entries. On the same checkpoint use the scoring
arms `full no-calls same-trace open-calls` to compare turning this
search off, reviewing within an observed trace, and looking for
competitors with other traces. The [paired experiments](../docs/v2_reflective_search/open-programs.md#does-the-learned-dictionary-pay-for-itself)
show how to separate increased coverage, errors and common costs.

In Lisp, `learn-callbacks` takes a solver record or a list of
accepted instances with distinct task IDs, plus a ledger. Use the
same kernel and scope that own the source terms. Its first value is
a list of proposed abstractions. The second describes the joint
description saving and learning work. A cutoff returns no definitions.
Binding `*infer-callbacks*` to true adds this step to a discovery
cohort. Definitions must still earn admission by measured utility.
Binding `*open-calls*` to `t` tries all missing function arguments
together. Use `:branch` to review other successful traces at the
winning price. Both reviews are bounded. A missed rival can still
mean a wrong prediction. `solve-with-counterexamples` treats every
row as a constraint, even if ordinary solving allows exceptions.

There are three further independent options, all initially `nil`.

* Under `:branch` set `*call-contexts*` to `:short`, `:long` or
  `:both` to try general expressions from the tested function
  equations in scope. A list of typed terms supplies explicit
  expressions. Occurrences of the same function variable share
  one body. Terms propose programs, with no rewriting rights.
  [Opening a learned equation](../docs/v2_reflective_search/open-contexts.md)
  describes the checks and fallback.
* With joint calls, `*required-answers*` can be `:reject`, `:first`,
  `:all` or `:dependent`. Interpret the context on unknown replies.
  Reject a placement only on contradiction. The middle two settings
  split the body grammar on one or all necessary replies when available.
  With [dependent questions](../docs/v2_reflective_search/open-contexts.md#when-a-reply-determines-the-next-question)
  the first reply can determine what to ask next. For example,
  `g(f(x)) = y` constrains `g(v)` only in the branch where `f(x) = v`.
  A fault or interrupted proof leaves the question open. X5's
  `--required-answers dependent` implies `--open-calls`. Compare
  `required-off`, `required-reject`, `required-first`, `required-all`
  and `required-dependent` on one release.
* `*nominate-contexts*` (`--nominate-contexts`) can offer one
  expression from a higher-order equation experiment as an
  ordinary proposed definition. The agenda can reject it.
  The `no-contexts` score removes deployed definitions of
  this origin and their callers. It cannot undo the effects
  of having learned with them.

[The paired tests](../docs/v2_reflective_search/open-contexts.md#what-must-an-unknown-body-return)
show why these decisions are separate. An answer required by one
task can be useful even when learning another definition is costly.

Within joint search, `*observe-steps*` selects how to interpret
a counterexample. The default `:predicate` stops at a necessary
mismatch and tests different replies against that same step. A
partial evaluation that asks for an unknown reply leaves the
branch open. `:prefix` only stops early. `:slice` also drops earlier
replies. `nil` runs the whole row. These modes share the same VM
check on every proposed solution. See [step constraints](../docs/v2_reflective_search/open-programs.md#which-part-of-a-failed-call-must-persist)
for the conditions on the constructor and the cost of rival review.

Any ordinary demand search can now test another reply against the
same [failed requirement](../docs/v2_reflective_search/open-programs.md#reusing-one-row-when-an-answer-changes).
This also covers joint searches without a more specific step test.
A class refuted at the root remains available as an argument. At
the winning price, review may continue through other successful
histories. For a joint step and initial value it keeps the two
substitutions together. The same work cap and `*alternates-kept*`
bound this comparison. No exhaustive uniqueness claim follows.

For a comparison of library placement, use `--admission general-first`
to evaluate the general and composition grammars in that order.
`--admission probe-unseen` adds an individual trial for each
otherwise uncalled proposal eligible for exactly one grammar. A
trial still needs both a checked use and a measured benefit. On
a staged passive panel the learner can reuse the names observed in
a checked trial at an identical allowance. It repeats any such
measurement for which only the price was recorded. This optimization
also requires the same eligible grammar and immutable panel. See
[the placement comparison](../docs/v2_reflective_search/learning-arguments.md#does-the-extra-vote-help-a-deployed-model)
and [price reuse](../docs/v2_reflective_search/learning-arguments.md#what-can-be-reused-from-a-price).

The finite teacher is a separate, opt-in experiment. Pass
`:reuse t` to reconsider a candidate after the oracle refutes a
rival. Independently, `:retain :traces` lets the next refinement
use failed executions of a matching requirement on a prefix of
its rows. `:retain :levels` also skips fully exhausted prices of
an unchanged grammar. `:retain :graph` also keeps the associated
partitions within the graph's link limit. These options affect
demand search, including open calls. No positive verdict transfers.
Each teacher session starts empty. Indexing and checking retained
evidence spend the same cap as solving and oracle queries.
Success means agreement with this finite teacher. See the
[checks and measurements](../docs/v2_reflective_search/counterexamples.md#can-a-counterexample-preserve-the-work-of-a-search).

If you have an independent evaluator for new inputs, pass
`:membership function` in counterexample mode. When a concrete
rival survives the finite oracle, the solver can ask about the
input on which they differ. The function receives a read-only
list of typed input values and the remaining cell allowance.
Return `(values label cells-used answered-p)`. A decline also
costs the reported work. A Boolean false label needs a true
third value. A new observation spends one of the remaining
rounds, even when it refutes both programs. The [measured
effect](../docs/v2_reflective_search/counterexamples.md#which-question-should-the-solver-ask)
depends on whether there is an explicit rival. The solver
cannot obtain labels from a task with demonstrations alone.

The keyword `:require-defined` controls review on generated inputs
in both `solve-task` and `solve-with-counterexamples`. By default
(`nil`) a fault is recorded and can distinguish a rival. Use `t` to
require a value from the candidate on every probe. Use `:total`
only when the input contract guarantees an answer on every such
input. This additionally requires a rival to exhibit a different
value. Both settings withhold on an interrupted definedness check.
Passing sampled checks does not establish totality.

<details>
<summary>Historical measurements through 12 December, including the original 13-arm X7 study</summary>

The figures in this file are of the kernel with the scheduler's predictions of cost corrected, at your ruling of 3 December. That correction changes the order in which every search works, and what the figures were before it is in `notes/scheduler-predictions-2026-12-03.md`. Three changes made after it move none of the figures of X1 to X4: the law route, which is off by default; a mend to the problems that are posed under a projection; and the comparison of a held term's own level for rivals, which is made only while the law route is on. With all three in the kernel, the default search of X4 does the same 1,814,944,227 cells as before, and each spec of the ladder does the same cells as before (measured on 4 December, `notes/laws-and-symmetry-2026-12-03.md`).

| Measure | At that revision |
|:-------------------------------|:-------------------------------------------------------------------|
| Tests | 123, all passing (`make test`: 42,478 checks, 0 failures) |
| Kernel | 22 `.lisp` files; `4,363` points (`max = 25`) on `../measure_complexity.sh v2/` (down from `4,382`, `max = 55`; `3,783` excluding `wake.lisp` at `581`, non-Stage-4 kernel `-101.0` pts), of which `synth.lisp` is `1,689` (`-140.5`), `reflect.lisp` is `411`, `store.lisp` is `357`, and `vocab.lisp` is `227` |
| X3, the ladder of 16 specs | Default (`*use-size-order*` off, `*strict-conditionals-only*` on): 11 sound, 5 not determined, 0 impostors; 44 million cells, 2.4 seconds (`make x3-quick`) |
| X4, the default search (arm 2) on 339 held-out tasks | 297 sound, 2 impostors, 22 not determined, 18 unsolved; 1,815 million cells, 56 seconds (strict); current floor (`*use-size-order*` off, `*use-determined*` on): 300 sound, 3 impostors, 1,464 million cells |
| X4, with passes by type and verb tables (arm 6) | 298 sound, 2 impostors, 22 not determined, 17 unsolved; 1,771 million cells, 50 seconds (strict); current floor + cheap probes (`:max-cost 3`): 303 sound, 2 impostors, 1,361 million cells |
| X4, in-tree multi-step coarse-fiber wake store (`wake.lisp`, `*use-wake*` on) | All routes, 51 library functions in scope (`1.67 s` vocab build): **308 sound, 2 impostors, 27 not determined, 2 unsolved in 903.3 million cells** (`-28.3%` vs prior `wake.lisp`'s 1,260.6M, `-38.3%` vs default); on 300-task `Deep` (depths 2–6): **205 sound in 4,180.8 million cells** |
| X7, reflection under 13-arm / 4-column orthogonal ablation (`make x7`) | `replay` cohort (51 ops): `-8.2%` total cells (`2.35x` `replay+memo`, `2.21x` `full`); 120-task 51-op `lifted` (6-fold LFO): `102 -> 103` sound (`1.11x` `counts-all`, `1.06x` `full`); `eclist` (6-fold LFO): `170 -> 174` sound (`7 -> 6` impostors); `lf250` (5-fold): `125 -> 126` sound (`7 -> 3` impostors, `1.27x` mutual speedup); Stage-1 $\to$ `1darc-xfer` (6-fold LFO): **`178 -> 327` sound (`156 -> 315` `fam>=90`, `96.3%`), impostors `28 -> 24`, `-14.5%` (`-2,028M` total cells, `1.26x` mutual speedup)**; Stage-3 `:problems` scope guards admit `100.0%` `1D-ARC` and reject `99.5%` `DreamCoder` / `96.4%` `LF250` (`+0.11%` / `+0.94%` cross-domain overhead) |
| The panel for symmetry and reorientation, the default search on 227 held-out tasks | 135 sound, 1 impostor, 4 not determined, 87 unsolved; 4,751 million cells, 192 seconds |
| The panel, with the law route switched on | 153 sound, 1 impostor, 4 not determined, 69 unsolved; 3,957 million cells, 156 seconds |
| The four task sets from outside, the default search with no library (`make public`) | All four gates pass (`23,118` million cells, `-3,083` million vs record): List Function 250 `125` sound and `7` impostors of 250 (record `116` and `10`); DreamCoder lists `170` and `7` of 217 (record `168` and `13`); SyGuS strings `36` and `1` of 109 (record `34` and `1`); 1D-ARC `178` and `28` of 900 (record `118` and `28`) |

Work is counted in *cells*: one cell is one operator applied on one row. Four words are used for what a search returns. A program is *sound* when it is right on every held-out row. An *impostor* is a program returned as the answer that fits the given rows and fails held-out rows. A task is *not determined* when the kernel reports that its rows do not decide the answer, and *unsolved* when the budget ends with nothing to return.

The figures in the table are from the 3 December measurement runs summarized in `notes/scheduler-predictions-2026-12-03.md` and `notes/x4-gate-relaxed-2026-12-03.md`. The two rows of the panel were measured on 4 December (`notes/laws-and-symmetry-2026-12-03.md`). The row of the four sets from outside is the record of 8 December 2026, made at commit `8518320`; `make public` compares the kernel with it.

</details>

## Previous design questions

The questions below record decisions pending on 12 December. The lifted set, public splits, disjoint compositions and function-space experiments now test the first one. The remaining options are independent of running the gates.

1. **Whether to build a new task set for reflection, and of what kind.** It is item 1 of "To decide before reflection is built further". The battery and the ladder cannot test what reflection is for, and most of the parked questions wait on the same set.
2. **Whether I read "grouping readers of record" as you meant it.** Your ruling of 2 December said "If this means grouping readers of record, then do that." That phrase is not in the record of my session. I took it for the audit's group-by readers of the record, and built those (`reflect.lisp`).
3. **Whether to measure, and then retire, the arms that lost their test and are still in the kernel.** It is item 3 of the same list.
4. **Whether a term from a law is sized by the law or by its own nodes.** The question was "Is a term from a law sized by the law?", and you wrote "Yes, size it by itself." I read it as a yes, so the default sizes the term by the law. Sized by its own nodes the route solves 149 tasks of the panel where it solves 153, with the same impostors. The setting is `*law-size*`, and the other value is one word.
5. **Whether a product too long for the fuel that is left should be the out-of-fuel cell.** It now is (`times` in `ops.lisp`, 2 points). You asked for the index row and the selection to ask where their requirement determines them. In the first form of that which I measured, 38 of the 900 1D-ARC tasks stopped for more than two minutes each inside one multiplication of integers; before it one did, and 15 of the 109 SyGuS string tasks. The cause is under "What has been learned". To undo it, give `*` its old maker again: `(numeric-maker #'*)`.

## How to run it

The kernel needs only SBCL. `make tasks` also needs Python 3 (using the vendored `gates/seqlib.py`). `make public-tasks` needs Python 3, git and, the first time, the network: it downloads 7 MB. Run one target at a time: several ask for a heap of up to 20 GB. Each gate builds its baseline data if it is absent. Each gate and each measurement prints what it measured and writes the same text to `gates/results/`, which is not under git.

The pinned library of 51 functions that X4 and the other measurements read (six of them replaced by hand on 2 December) is tracked in git at `gates/library.sexp`. `make clean` removes `gates/results/` and generated baseline data safely without touching `gates/library.sexp`. `make library` writes a fresh run (52 or 53 functions) to `gates/results/library.sexp` without overwriting `gates/library.sexp`; copy it over only when intentionally updating the benchmark library.

The tests, the gates and the experiments:

| Target | What it does |
|:--------------------------|:--------------------------------------------------------------------------|
| `make test` | Kernel contracts including isolation, accounting, learning and multi-pass consolidation. |
| `make gates` | X1, X2, X3 and the four task sets from outside. Each exits with a code other than 0 when it does not pass. |
| `make x1` | Gate X1: classes and laws, against the recorded baseline. A minute and a half. |
| `make x2` | Gate X2: solvers and guards from operator tables. |
| `make x3` | Gate X3: the 16-spec ladder, with its ablations. Several minutes. |
| `make x3-quick` | The gate's own run of the ladder only. Under a minute. |
| `make x5-quick` | Finite smoke test of paid agenda jobs. |
| `make x5` | Train for an hour. Set `X5_OUT` to a fresh path, `X5_SEED` to the task order and `X5_SECONDS` to a cumulative limit. Resume with the same settings and `X5_EXTRA=--resume`. |
| `make x5-score X5_RUN=path X5_CHECKPOINT=h01` | Evaluate a saved learner in new processes including controls and ablations. Use `make x5-report` with the same arguments to summarize. |
| `make x6` | Abstraction, its code price and a two-function law with new checks. |
| `make x6-transfer` | Transfer on new function spaces. Add `X6_EXTRA="--three --controls"` for three functions and controls. |
| `make x8` | Compare VM programs and written store operations on finite data. |
| `make cegis` | Compare four treatments of a finite oracle at three initial sample sizes. |
| `make x7` | Gate X7: reflection under 13-arm / 4-column orthogonal ablation (`cold-p4`, `placebo`, `struct-noreplay`, `full`, plus `memo`, `replay`, counts, and `full-noguard`) across `replay`, `lifted`, `eclist`, `lf250`, and `1darc-xfer` (`Total Cells = Learn + Search`). |
| `make x7-quick` | Quick sampled smoke test of Gate X7 across `replay`, `lifted`, and `eclist`. Half a minute on 16 cores. |
| `make x7-tasks` | Generates `x7-lifted.sexp` (120 tasks, 12 families) and `x7-replay.sexp` (24 tasks) via `gates/make-x7-tasks.py`. |
| `make x9` | Gate X9: colour refinement (`wl-refine`), space-map search (`find-space-map`), `order-fiber`, and operator-table analogies. |
| `make public` | The four task sets from outside, each compared task by task with its record under `gates/public/`. A minute and a half on 16 cores. `make public SETS=lf250` runs one set. |
| `make public-quick` | Each tenth task of those sets, compared with its lines of the record. A quarter of a minute. |
| `make public-record` | Writes the records again. Run it when a change is meant to move them, and commit them with the change. |
| `make public-tasks` | Downloads the four sets, each at a pinned commit, and writes their task files to `gates/results/tasks/public/`. `make public` runs it when the files are absent. |
| `make x4` | Experiment X4: arms 1, 2 and 6, each in a process of its own. Several minutes. |
| `make x4-all` | All ten arms of X4. About seventeen minutes. |
| `make record` | The record of a search as two spaces, and what the readers of it give. A minute. |
| `make symmetry` | The panel for symmetry and reorientation: its held-out half in three arms, each in a process of its own. Not a gate. About ten minutes. |
| `make tasks` | Writes the task files of the library and the battery to `gates/results/tasks/`. |
| `make symmetry-tasks` | Writes the task file of the panel for symmetry and reorientation to the same place. `make symmetry` runs it when the file is absent. |
| `make baselines` | Regenerates and verifies the baseline data in `../baselines/`. `make baselines-full` does all of it. |

`sbcl --script gates/x4.lisp ARM` runs one arm of X4; `plain`, `early` and `tentative` are arms 1, 2 and 6, and `laws` is arm 2 with the law route switched on. While the law route is on, a held term's own level is compared for rivals, so `laws` makes that comparison; `laws-no-own` is `laws` without it, and `own` is `early` with it. `sbcl --script gates/symmetry.lisp ARM` runs one arm of the panel (`off`, `law` or `term`). The arms `law` and `term` make the comparison and `off` does not. The word `own` after the arm makes it in any arm, and the word `no-own` in none. With the word `all` both halves of the panel are run. Ten targets read `gates/library.sexp`: `x4`, `record`, `predictions`, `naming`, `unfound`, `vocabulary`, `ceiling`, `anatomy`, `symmetry-tasks` and `symmetry`.

The other targets are measurements, not gates. They are listed here under the note that describes them.

In `notes/routes-and-requirements.md`:

- `make rows`: what the decode, index and scan rows buy, on tasks made for them.

In `notes/measurements.md`:

- `make distractors`: the ladder with 20 and with 40 distractor functions in scope.
- `make library`: the 61 functions of the Python library posed as tasks, and saved. See the warning above.
- `make unfound`: why ten of those functions were not found.

In `notes/naming.md`:

- `make naming`: a fit measured by its place, by the flat price of its names, and by their use.
- `make x4-measures`: arm 2 of X4 under the two other measures. It needs `gates/results/x4-plain.txt`.

In `notes/constants-sizes-rows-energy.md`:

- `make constants`: what a constant should count for.
- `make sizes`: the size-order rule with a conditional sized three ways.
- `make alignment`: selection with the output aligned to the input.
- `make sufficiency`: how many rows each library task gets. `make tasks` runs it.
- `make energy`: wrong programs beside the truth, by nodes, graph size, bits and energy.

In `notes/x4.md`:

- `make vocabulary`: the words the kernel chooses for its library, and their verb tables.
- `make ceiling`: what putting off the level below an answer could save. It needs `gates/results/x4-bylevel.txt`.
- `make anatomy`: where arm 6 spends its cells, by route. About ten minutes.

In `notes/scheduler-predictions-2026-12-03.md`:

- `make predictions`: what each step of the default search cost, beside what its route predicted, by what the step did. About a minute.

In `notes/laws-and-symmetry-2026-12-03.md`:

- `make symmetry`: the panel, family by family, in its three arms.

## What is here

The whole structure is the four nouns of the plan's §5.2. A **space** is a finite set of rows. A **column** has one cell for each row. A **term** is an operator applied to terms, and is stored once. A **class** is all the terms that denote one column on a space.

| File | Lines | What it holds | Plan |
|:---------------------|-------:|:-------------------------------------------------------|:-------------|
| `ledger.lisp` | 61 | Exact accounting of work, carried over from `v1/vm.lisp`. | §9 |
| `values.lisp` | 202 | Cells and types. A cell is a value, which may be a term; a reference to a row of a space; or a status. The statuses are `none` (nothing to hold, and nothing went wrong), a fault, out of fuel, and pending. | §5.2, §7.1 |
| `kernel.lisp` | 99 | The tables that outlive a search, as one struct: the definitions of the operators, the table that stores each term once, the numbering of spaces, and the tallies that the gates read. `*kernel*` is the kernel in force, and `fresh-kernel` gives one with the same operators and no terms. The table of terms holds its terms weakly, so a long process does not keep every term it ever built. | §5.2 |
| `ops.lisp` | 447 | The operators: `+ - * / mod < =`; `if` and `try`, which do not evaluate every argument; the six on sequences (`length`, `at`, `tabulate`, `fold`, `scan`, `where`); pairs and `call`. Arithmetic works on the integers and on prime fields. `/` rounds down, as Python's does. Also which library definitions are in scope. | §7.1 |
| `terms.lisp` | 376 | Terms stored once, with variables, constants, applications, lambdas and holes. A term has no cost of its own: `term-size` reads its size under the prices in force. | §5.2 |
| `eval.lisp` | 195 | The evaluator: one term in one environment, metered, with a fuel limit. It is the reference semantics: requirements are checked with it and every finished program is verified with it. | §7.1 |
| `store.lisp` | 951 | Spaces, and maps between them as ordinary columns; re-index and collect along a map; the group-by and the dependency test; banks of classes; evaluation by column; enumeration in order of cost, which can be stopped and resumed with the same result; and a count of what each operator has cost in the search in hand, from which a step is predicted. | §5, §7.2 |
| `codec.lisp` | 259 | A prefix code for terms, directed by types. It gives a term its length in bits. The design is v1's; the prices are not. | §9 |
| `laws.lisp` | 303 | Laws from collisions, certification on finite domains, and rewriting by kept laws. | §5.3, §8.3 |
| `reorient.lisp` | 569 | Table-based operator/term inversion (one-step ends-means reorientation): inverses and their guards from an operator's table. | §5.3, §7.2 |
| `evidence.lisp` | 85 | The three grades of a claim, and certificates that lapse when a definition they depend on changes. The rule is v1's. | §5.5 |
| `vocab.lisp` | 615 | Words and verb tables: probe rows across dynamic types, VM-metered 1-pass `*library*` candidate words, cross-signature word scoring, 12-bank Knuth replay word selection, verb tables, and pre-evaluation label tests. | §6.4, §6.5 |
| `probe.lisp` | 181 | Fuzzing: rows that the kernel makes up, and the checks that use them. | §5.5, §7.5 |
| `synth.lisp` | 4625 | The synthesizer: problems and requirements, root-once coordinate evaluation moved via `reindex`, compositional AST fiber pullbacks for higher-order `*library*` entries (`pullback-ast-fiber` / `:hof`), Stage 3 `:problems` scope-guard evaluation, coarse `target-mask` pullbacks, canonical problem memo (`:memo`), two-mode Kraft conditional evidence guard, and scheduler. | §5.6, §7.2, §7.4 |
| `wake.lisp` | 1422 | Multi-step wake-sleep coarse-fiber store (`*use-wake*`, off by default for ablations): dynamic-type `vbundle`s, set-valued `target-mask` bitmask Knuth (1977) forward-backward hyperpath DP across exact and `:target nil` sub-problems, pre-evaluation candidate sleeping, and lazy row-0 labelling. | §6.5, §7.2 |
| `law.lisp` | 261 | The law route, which is off by default. A relation that holds on every row of a problem and has the wanted value inside it is found as two classes with one column (reusing compiled scalar arity-$\le 2$ `*library*` entries), and is solved for the wanted value by composing the solvers of `reorient.lisp` through a term. | §5.3; §10, risk 2 |
| `record.lisp` | 264 | The record of a search as two spaces of the store: the problems posed (with interned semantic paths, invariant signatures, reason codes, winners, and root problem handles) and the steps taken. | §7.4 |
| `reflect.lisp` | 1173 | Readers and self-referential learners over the record: `route-calibration`, `construct-table`, `names-used`, `unnest-answer-subterms`, `anti-unify-terms`, `extract-hof-entries`, `reflect-library-entries`, `reflect-policy`, self-referential `learn-scope-guards` + `vet-entries-counterfactually`, `reflect-record`, and Stage 5 `consolidate-curriculum-pass`. | §7.4, §7.5, §11.2 X7 |
| `task.lisp` | 676 | Tasks from rows, bounded-residual Kraft MDL, per-task problem memo, Pass-1 reserve fallback when Stage 3 scope guards defer entries, verification at the root, and checks made with fuzzed rows. | §5.5, §7.2, §7.4 |
| `library.lisp` | 110 | Dual-representation `*library*` persistence and runtime compilation: `define-entry` compiles forward native closures via `compile-term-fn` (`(compile nil ...)`, exact `*spent*`/`*fuel*` metering) while retaining `entry-program` ASTs for backward fiber pullbacks and compiled Stage 3 scope guards. | §7.5 |
| `separators.lisp` | 635 | Row contradictions, guard partitions, and bounded charts of nested tests. | §5.6 |
| `witness.lisp` | 131 | Rebuilds classes on distinguishing rows selected from the observations. | §5.2 |
| `forest.lisp` | 349 | Retains multiple ways to derive an observed value and refines the relevant classes on more rows. | §5.2 |
| `productions.lisp` | 359 | Learns, prices and interprets a grammar of earlier solutions. | §7.5 |
| `demand.lisp` | 1210 | Splits products of typed grammars on observed calls. Fits all function arguments of a call together and reviews alternative traces. | §5.2 |
| `obligations.lisp` | 146 | Derives required step results from constructor outputs and checks new branches using partially known functions. | §5.6 |
| `required.lisp` | 398 | Deduces necessary replies under partial assignments to unknown functions. | §5.6 |
| `bindings.lisp` | 206 | Aligns checked programs under binders, verifies the resulting calls and selects compatible definitions. | §7.5 |
| `coordinates.lisp` | 606 | Optional factorization of rectangular arrays through synthesized index maps. | §5.9 |
| `positions.lisp` | 306 | Identifies sets of positions from observations within a row or column. | §5.9 |
| `transport.lisp` | 248 | Optional search over ordering relations for permutations. | §5.9 |
| `context.lisp` | 131 | Learns a tentative policy for using names from input sequences. | §7.4 |
| `validation.lisp` | 403 | Paired utility trials, checks against reserved observations and accounting. | §7.5 |
| `agenda.lisp` | 1663 | Schedules acquisition, repair, compression, admission, policy trials and reuse. Saves resumable state. | §7.5 |
| `retries.lisp` | 95 | Predicts the return of revisits from partitions of previous search records. | §7.5 |
| `abstraction.lisp` | 411 | Fits reusable higher-order definitions across accepted programs and measures net code savings. | X6 |
| `function-space.lisp` | 199 | Searches for identities over functions and their compositions. | X6 |
| `sections.lisp` | 139 | Proposes common computations above a cut in several derivations. | §7.4 |
| `uniform.lisp` | 119 | Checks independence of element type and specializes selections on positions. | §5.9 |
| `schemes.lisp` | 290 | Infers type schemes for proposals and recompiles the definition at each instance. | X6 |
| `transfer.lisp` | 110 | Builds and assesses candidate scopes for a new problem from an earlier model. | X6 |
| `observations.lisp` | 677 | Pulls constraints back to distinct calls of an unknown function and shares residual questions. | X6 |

Two more files, `package.lisp` and `load.lisp` (18 lines together), name the package and load the files in order. `wc -l *.lisp` gives 21,723 lines in all.

`tests/` holds the contracts. `gates/` holds the scripts behind the make targets. `gates/ladder.lisp` reads the 16 specs and scores them on held-out rows, `gates/make-tasks.py` writes the task files for the library and the battery, and `gates/make-symmetry-tasks.py` writes the panel for symmetry and reorientation. The baselines of X1 to X3 were recorded from `v1/` before this kernel was written, and are in `../baselines/`.

## How a search works

**A problem and its requirement.** Every problem has a requirement, which is a Boolean term with a hole (§5.6). It must come out true on every row once the hole is filled. The root problem's requirement is `(= ?h wanted)`: the hole is to equal the column of outputs. A sub-problem's requirement is its parent's with a construct put in the hole, such as `(= (fold ?init (lambda (v0 v1) ?step) x0) wanted)`. The root's form is checked by comparing columns. Every other requirement is checked by one function, which runs the evaluator with a candidate in the hole.

**Routes.** Several cursors can work on one requirement (§7.2). Eligibility depends on the grammar, problem, settings and learned scope. The following describes the original routes. A record also distinguishes the newer moves listed in `*route-names*`. See [what runs in a solve](#what-runs-in-a-solve) for the switches.

- The *leaf route* enumerates terms over the problem's inputs in order of cost, in a bank that keeps one term for each class. The terms of one cost are a *level*. Before a level is evaluated in full and stored, each of its candidates of the wanted type is compared with the target, one row at a time, stopping at the first row that differs. A candidate can be compared as soon as the classes it takes as arguments are stored. This is the *early comparison*.
- Nine *construct routes* put a construct in the hole and pose sub-problems for its parts: `tabulate` (a length and an element), `fold` (a start and a step, coupled), `scan` (a step, for which the output so far is known), an aggregate (a library function applied to a tabulated sequence, of which the element is to be found), selection in two forms (a predicate, with a wanted column from aligning the output to the input, or checked forward), `where` (the positions at which a predicate holds), a tuple (its slots), and the index row (`(at xs ?j)`). Where the construct allows it (a tabulate, a tuple, a scan), the requirement is split, so that each part has a wanted column of its own. Elsewhere the candidates for a part are checked forward through the construct. The index row and the aligned selection stand between the two. Each gives its hole a wanted column on the rows where the requirement determines the hole, and on those rows alone (`determined-problem`; the switch is `*use-determined*`, on since 7 December 2026). For the index that is a row on which one position alone of `xs` holds the wanted value. For the selection it is a position of `xs` that every way of taking the output from `xs` keeps, or that none keeps. A term found on those rows is checked on every row before it is offered. If it fails there, the route goes on with the problem it asked before that date: the index checked forward with no wanted column, and the selection with the leftmost alignment taken for the only one.
- The *projection route* (`:project`, `projection-route`) solves the problem on a few cheap columns alone, when those columns determine the target. (Earlier notes under `notes/` called this "the reorienting route"; it performs functional-dependency projection rather than ends-means or conservation-to-generator reorientation.)
- The *law route* (`:law`, `law.lisp`) is made only while `*use-laws*` is true, and that switch is off by default. A *law* of a problem is an equation `L = R` that holds on every row, where `L` reads the wanted value and `R` does not. Every other route looks for the law whose left side is the wanted value alone. This route keeps a second bank for the other left sides: the wanted value with operators around it that can each be undone, such as `(+ x1 (* x0 wanted))` or `(reverse (dec_all wanted))`. A law is a class of that bank that has the column of a class of the problem's own bank. A left side with one value on every row is a law too, with that value on its right: a conserved constant that no row shows. The law is then solved for the wanted value from the outside inward, one operator at a time, with solvers that `reorient.lisp` found: `(+ x1 (* x0 wanted)) = 12` gives `(/ (- 12 x1) x0)`. The caller gives the solvers in `*law-solvers*`. The gate scripts find them once at the start of a run, those of the integers and those of the library's functions (`law-solvers` in `gates/common.lisp`). While the route is on and the size-order rule is strict (`*use-size-order*`, off by default), a term that is held ahead of its size has the level of its own size compared for rivals before it is accepted (rule 3 of "When a fit is accepted" below).

Three more rows of the plan's table are not routes. They are tried inside the leaf route, on the classes it stores, and each reads a term off columns instead of enumerating. The *decode row* takes a class near the target and reads the correction: a constant offset, a scale, or a small residual. The *inverse row* applies a solver found by `reorient.lisp`. The *split* builds `(if g a b)` from three classes already in the bank.

**Passes.** A level can be gone through in several *passes*. Each candidate is given a rank before it is evaluated, the candidates of the best rank are evaluated first, and the level above is compared on what is there before the next pass is made. A candidate that waits is *put off*, not dropped. The default search makes one pass. X4 measures two ways of ranking: by type alone, and by type and verb tables.

**Scheduling.** Each route predicts the cost of its next step in cells. The scheduler uses local costs, eligibility, and any enabled route priorities. The local estimates start fresh on a new solve. A learned table can change the order in later solves. Advice yields at a step boundary in the last quarter of the allowance. An individual step can still spend the whole remainder. A tentative filter instead reserves work for a plain retry after a miss. The [budget comparison](../docs/v2_reflective_search/contracts.md#when-a-policy-has-nothing-to-say) explains why the distinction matters.

**When a fit is accepted.** A term that fits every row is not yet an answer. Four rules stand between the two.

1. *Evidence.* A fit is described by its place in the order of search, which costs about the logarithm of the number of candidates compared so far. It is accepted only if that is fewer bits than the best description of the target without it. Otherwise a fit would be expected by chance, and the problem is closed as not determined.
2. *Confirmation.* The default `*use-size-order*` is off under the 7 December decision. Finding a fit early can leave only a bounded confirmation period. A non-strict fit can survive a cutoff even when a smaller term remains possible. With `*strict-conditionals-only*` the rule stays strict for selected conditionals, including those on small unprojected supports. See `needs-strict-conditional-p` in `synth.lisp`. Setting `*use-size-order*` extends strict ordering to fits found ahead of their size. `*law-size*` defaults to `:law`, counting both sides less one occurrence of the wanted value. Use `:term` to size just the proposed term.
3. *Rivals.* A competing fit that disagrees on a generated admissible input can make the problem underdetermined. Review is bounded. It cannot prove that all programs agree. `*compare-own-level*` defaults to `:with-laws` for a fit held under strict ordering. An optional input contract constrains generated examples.
4. *Verification.* The finished program is run by the evaluator on the given rows.

## The record of a search, and its readers

This is the part of reflection that is built (§7.4). While `*record*` holds a record, each problem is written as it is posed and each step of the scheduler as it ends. `(derivation record)` gives two spaces of the store. Keeping a record does not change what a search does or what it costs.

The problems have one row for each problem posed:

| Column | Type | What it holds |
|:--------------------------|:--------------------|:---------------------------------------------------|
| `parent` | row of the problems | The problem in whose step this one was posed. A root has none. |
| `construct` | term | How it was posed: the parent's requirement with the construct in its hole. |
| `requirement` | term | What it must make true. |
| `rows`, `context` | integer | The rows of its space, and the number of its inputs. |
| `spent`, `classes` | integer | The work spent under it, and the classes stored during its steps. |
| `outcome` | integer | 0 still open, 1 solved, 2 every route at an end, 3 closed as not determined. |
| `answer` | term | The requirement with the accepted term in its hole. |
| `bits` | integer | The bits of the best description of its wanted column. |

The steps have one row for each step of the scheduler:

| Column | Type | What it holds |
|:--------------------------|:--------------------|:---------------------------------------------------|
| `problem` | row of the problems | The problem it was a step of. |
| `route` | integer | The route that was stepped. |
| `predicted`, `spent` | integer | What the route said the step would cost, and what it cost. |
| `classes` | integer | The classes stored during it. |
| `ended` | Boolean | True when the route had nothing left to try after it. |

Two kinds of cell exist for this: a cell may hold a term (the type `(:term T)`), and a cell may refer to a row of a space (`(:row S)`), so that a column may be a map.

Three readers are kernel functions in `reflect.lisp`. The first two are group-bys on these spaces, and each returns its table as a space with columns, so that a table can be read by the store in turn. The third walks the answers and returns a list.

- `route-calibration` gives, for each kind of problem and each route, the steps, the cells predicted and the cells spent.
- `construct-table` gives, for each way a problem was posed, how many were posed, how many were solved, and the cells spent under them.
- `names-used` gives how often each operator is used in the answers of solved root problems. Names are priced from such counts only when a caller sets `*name-counts*` and switches on the measure of a fit by use.

On the 339 held-out tasks of X4 in the default search, the record has 5,450 problems and 22,589 steps, and the cells of the root problems' steps add up to the ledgers' total. The first reader gives this:

| The problem's hole | Route | Steps | Cells spent, for each cell predicted |
|:-----------------------------------|:---------------|-----------:|-----------------------------------:|
| root | leaf | 2,171 | 0.6 |
| root | tabulate | 5,940 | 1.1 |
| root | aggregate | 1,363 | 0.6 |
| root | scan | 247 | 1.1 |
| root | project | 362 | 63 |
| length of a tabulate | leaf | 904 | 1.0 |
| element of a tabulate | leaf | 885 | 0.8 |
| element under an aggregate | leaf | 4,774 | 0.8 |
| start and step of a fold | leaf | 633 | 1.0 |

So on every line of the table but one, a step costs between 0.6 and 1.1 times what its route predicted. The scheduler only compares predictions with each other, so what matters is that these figures are close to each other, and they are within a factor of two. A prediction is for a whole level, so it is high for a step that finds the answer, or that the budget ends, before the level is done. The projection route is the line apart: for the step that makes its test it predicts the number of rows of its problem, which is far too low. At the root it spends 0.1% of the run, and on every kind of problem together under half a percent. The two selection routes are also predicted too low, by 100 and 4,000 times; they have 113 steps between them, too few for the table, and spend under 0.1% of the run. `notes/scheduler-predictions-2026-12-03.md` gives the cause of each. The record does not hold what a step did. `make predictions` adds that: the enumeration of a level costs 0.5 to 1.0 times its prediction, and a comparison 0.7 to 1.0 times.

The second reader shows where problems are posed in vain. A fold posed 601 problems of which 83 were solved, with 450 million cells spent under them. An aggregate posed 4,012 of which 76 were solved, with 414 million cells. The element of a tabulate was posed 172 times and solved 18 times, with 736 million cells. (The work under a problem includes the work under its sub-problems, so these overlap.)

These two reports are diagnostics. Other readers of the same record propose typed entries, guard observations, route priorities and a scope order. `learn-scope-guards` invokes `solve-task` on a derived Boolean problem. `reflect-policy` estimates route and operator preferences. The agenda prices the proposals separately. See [the policy intervention](../docs/v2_reflective_search/joint-learning.md#what-did-the-route-policy-actually-buy) and [the record tests](notes/record-of-a-search.md).

## Decisions beyond the plan

Twenty-one choices were made that the plan does not make, and you have ruled on each. Where a choice has a switch, the switch and its default are given. The reasons and the measurements are in `notes/decisions-beyond-the-plan.md`, for 19 and 20 in `notes/laws-and-symmetry-2026-12-03.md`, and for 21 under "What has been learned".

| | Decision |
|:---|:------------------------------------------------------------------------------------------------|
| 1 | `try` is in the grammar, so no spec of the ladder needs a conditional. |
| 2 | The evidence rule, with a fit measured by its place in the order of search. Switch: `*price-by-names*`, off. |
| 3 | A requirement is projected onto the cheap columns that determine it, as one route among the others (`:project`). Switch: `*use-projection*`, on. |
| 4 | Smallest first across routes. Strict for a term found ahead of its size only while the switch is on. Switch: `*use-size-order*`, off since 7 December 2026. |
| 5 | Rivals of the same size are checked on made-up rows, and the level is finished after a fit. Switch: `*finish-the-level*`, on. |
| 6 | The scheduler steps the route whose predicted step is cheapest. |
| 7 | A bound on the classes stored for each task, so that a long search does not exhaust the heap. |
| 8 | A fuel limit for each cell when a bank evaluates by column. |
| 9 | A function found for one task is in scope for a later search only while the library lists it. |
| 10 | The early comparison is part of the search. Switch: `*use-early-comparison*`, on. |
| 11 | A word on integers is scored by the bits it tells about a result, not by a share of them. Setting: `:int-score :bits`. |
| 12 | Two cells that hold terms are equal when the terms are written the same, not when they compute the same column. |
| 13 | The record says how a problem was posed by giving its parent's requirement with the construct in the hole. |
| 14 | `none` is a status of its own, distinct from a fault. |
| 15 | A route and an outcome are written in the record as numbers, since a cell cannot hold a name. |
| 16 | Every map is an ordinary column, and a space keeps none. |
| 17 | The steps of a search are a second space, beside the problems. |
| 18 | An integer constant that a search writes for itself counts by the bits of its code, at 4 bits to a node, so 2 counts a node and a quarter. |
| 19 | A relation on a problem's rows that has the wanted value inside it is solved for that value, as one route among the others (the law route). Switch: `*use-laws*`, off. For the size-order rule a term from a law is sized by the law. Setting: `*law-size*`, `:law`. |
| 20 | While the law route is on, a term found ahead of its size has the level of its own size compared for rivals before it is accepted, for as much work as it took to find, from the classes already stored. Setting: `*compare-own-level*`, `:with-laws`; `t` makes the comparison in every search, and `nil` in none. |
| 21 | The index row and the aligned selection ask for their hole on the rows where the requirement determines it, and fall back to what they asked before when the answer fails on another row. You asked for it on 7 December 2026. Switch: `*use-determined*`, on. |

## The experiments

The tables below record earlier experiments on the stated dates. For the current measurements, controls and cost of discovery see [Reflective search](../docs/v2_reflective_search.md).

**X1, classes: passed.** All 187 baseline equations have both sides in one class of the store, and all follow from the store's own collision equations. Distributivity is found and certified. The store keeps 274 classes where the v1 kernel keeps 3,477 trees. The gate asks for ten times less work. Counted like for like, in operator applications on rows, the store does 9.9 times less at four leaves and 38.9 times less at five; you ruled that this accounting is tangential and not to be made more exact. Pruning by laws already found reaches the same classes with 3.2 to 4.6 times fewer cells, and takes far longer than classes alone (0.52 s against 0.016 s at six leaves), because on 27 rows matching a candidate against the laws costs more than evaluating it. Nothing but this gate collects laws.

**X2, table-based inversion (reorientation): passed.** All 24 baseline solvers (`+ - * /` in each argument, on GF(5), GF(7) and the integers) come out with the same answer term and a guard with the same truth table, from the operator's table and the operators in scope alone. The sixteen field solvers are certified. The eight integer solvers are fuzzed, and checked against a search for every solution. The baseline was recorded for a division that truncates, so the gate script defines that division for itself and compares on it. For the kernel's own `/`, which rounds down, the solver for the dividend is the same and none is found for the divisor.

**X3, the ladder: passed, on the reading you chose.** Of the 16 specs, 11 programs are sound on all 201 held-out rows, and no impostor is returned. Five are reported as not determined, each for a stated reason: `foldl` because its function argument has one value in every row; `seq-corr` and `map-adjacent` because two programs of one size fit and differ on made-up rows; `best-shift` and `argmax-corr` because a fit would be expected by chance. The gate's text counts such a report as sound, which gives 16 of 16 against the 14 asked for. Counting sound programs alone it is 11. The audit holds that only `foldl` is undetermined in fact; two of the five are in the parked list below (the projection route, and the narrow routes). The v1 kernel is sound on 7 to 10. The ladder takes 161 million cells and 10 seconds, at a budget of 400 million cells for each spec. No distractor is in scope in this gate. These are the figures with the size-order rule strict. With it off, the default since 7 December 2026, `sum-all` and `seq-corr` are returned as impostors (right on 33 and 14 of the 201 held-out rows, each with under 7 bits of evidence), 10 programs are sound and 4 specs are reported as not determined, in 32 million cells. You ruled that day to mark the gate as passing for now: the script accepts an impostor on those two specs while the rule is off (`*impostors-accepted-for-now*` in `gates/x3.lisp`), says so in the line that reports the gate, and fails on any other.

**X4, a vocabulary inside the kernel: measured, gate relaxed.** The tasks are a battery of compositions of two to four functions of a Python library of 61. In scope are the 51 of those functions that the kernel had found for itself when the battery was made. A task uses two to four of them, and the others in scope are its distractors. Of 679 tasks that have an answer in scope, 340 are kept for whatever an arm learns and 339 are held out. The budget is 50 million cells for each task. The plan's arms are these:

- *Arm 1* (`plain`): the search without the early comparison.
- *Arm 2* (`early`): the default search.
- *Arm 3* (`types`): arm 2 with each level in two passes, ranked by type. A candidate waits when no operator takes its type to the target's type in one step.
- *Arm 4* (`counts`): arm 1 with the library ordered by counts of past use.
- *Arm 5* (`ordered`): the verb tables used only to order the comparisons of the last step.
- *Arm 6* (`tentative`): arm 2 with each level in three passes, ranked by type and by the verb tables. A candidate also waits when the tables say that no operator could take its labels to the labels of the target.

Three arms are not the plan's. `laws` is arm 2 with the law route switched on, and with it the comparison of a held term's own level. `laws-no-own` is `laws` without that comparison, and `own` is arm 2 with it.

On the 339 held-out tasks:

| Arm | Sound | Impostors | Not determined | Unsolved | Cells, in millions | Seconds |
|:--------------------------|--------:|------------:|-------------:|-----------:|-------------:|----------:|
| Arm 1, plain | 269 | 5 | 7 | 58 | 4,531 | 134 |
| Arm 2, the default search | 297 | 2 | 22 | 18 | 1,815 | 56 |
| Arm 3, passes by type | 297 | 2 | 22 | 18 | 1,803 | 54 |
| Arm 6, passes by type and verb tables | 298 | 2 | 22 | 17 | 1,771 | 50 |
| Arm 1, the library in a random order | 269 | 6 | 7 | 57 | 4,437 | 123 |
| Arm 1, in a second random order | 269 | 10 | 6 | 54 | 4,444 | 124 |
| Arm 4, ordered by counts of past use | 266 | 10 | 6 | 57 | 4,444 | 124 |
| Arm 2 with the comparison made a level at a time | 285 | 4 | 22 | 28 | 2,479 | 71 |
| Arm 5, the tables order the last step | 283 | 4 | 22 | 30 | 2,432 | 86 |
| Arm 6 in its first form, the tables filter the last step | 282 | 4 | 21 | 32 | 2,592 | 90 |
| Arm 6 with integer words by the plan's score | 298 | 2 | 22 | 17 | 1,784 | 49 |
| Arm 2 with the law route | 296 | 2 | 22 | 19 | 2,076 | 63 |

The first four rows are from runs that took turns in one block, and the next seven are from a later block, so seconds are compared within each group only. The last row was measured on 4 December in turn with arm 2, which took 51 seconds in that block. `notes/x4.md` says in full what each arm is.

The plan's gate has four clauses. As measured on 3 December:

- *Arm 6 takes at least three times less time than arm 1:* not met. It takes 2.65 times less.
- *No answer is lost after the fallback:* met. Every task that arm 2 or arm 3 solves soundly, arm 6 solves soundly too.
- *The one-off cost is repaid within the task set:* not met. The vocabulary takes 18 seconds to build, and arm 6 saves 5 seconds against arm 2 and 4 against arm 3.
- *Arm 6 takes less time than arm 2:* met, by 9%.

You relaxed the gate on 3 December. The words and the verb tables stay in the kernel, and `notes/x4-gate-relaxed-2026-12-03.md` lists what is to be measured again on harder tasks.

On 7 December the probes behind the vocabulary were cut: `observe-library` now enumerates its bank to size 3, where it went to size 5. The vocabulary takes 6.8 million cells and 0.3 seconds to build, against 599 million and 18 seconds. With the size-order rule off, as it now is by default, arm 6 on the held-out tasks solves 300 soundly with 2 impostors in 1,548 million cells (1,559 million after `*use-determined*`), against 297 and 3 in 1,629 million (1,642 million) for arm 2; with the old probes it took 1,575 million. `../docs/multistep_reach.md`, section 5.1, has the same comparison on three other task sets.

On 8–9 December multi-step label reach (a word chooser, `words.lisp`, and a wake-sleep store overlay that keeps sleeping classes out of the indexes instead of restarting in rounds) was measured in `../docs/multistep_reach/` across four library-in-scope task sets (X4 held-out, 300 deep compositions of depths 2 to 6, DreamCoder lists, and LF250) and the four no-library public sets (`../docs/multistep_reach.md`, sections 8 to 10):

- *A first post-evaluation store (`wake.lisp`, section 9) only tied arm 6* (four-set leaf-route mean `0.672` with hand words and `0.681` with chosen `kl0` words, against arm 6's `0.656`), because it evaluated every penultimate-level candidate before sleeping its class (inflating held-ahead `decode`/`if` confirmation debt), flattened two-argument steps to unrestricted size-1 partners with a hardcoded `(:bool . 1)` clamp (`from-branch = 3`), and labelled every row of every sleeping class eagerly.
- *Restoring the plan's pre-evaluation verb-table sleeping (§7.2), per-row Knuth (1977) shortest-hyperpath DP, and lazy row-0-first labelling (`wake_plus.lisp`, section 10) overturns that tie wherever a library is in scope,* with all verb-table lookups and word reads charged against the 50M budget:

| Setting (51 library functions in scope, 50M budget) | Default / Leaf | Arm 6 (1-step) | Post-eval store (`wake.lisp`: `handj` / `kl0`) | Restored store (`wake_plus.lisp`: `handj` / `kl0`) |
|:----------------------------------------------------|:--------------:|:--------------:|:----------------------------------------------:|:--------------------------------------------------:|
| Leaf route, 4-set solved-task work / leaf (mean) | `1.000` | `0.656` | `0.672` / `0.681` | **`0.482` / `0.480`** |
| Leaf route, `Deep` (300 tasks, depths 2–6): sound / imp; whole | `193 / 18; 1.000` | `197 / 18; 0.910` | `201 / 18; 0.896` / `198 / 20; 0.911` | **`213 / 15; 0.775` / `213 / 15; 0.818`** (`214 / 15` on `klb`) |
| All routes, `X4` held-out (339 tasks): sound / imp; whole (`SoundBoth`) | `297 / 3; 1.000` | `300 / 2; 0.949` (`0.884`) | `298 / 2; 0.978` / `300 / 2; 0.971` | **`304 / 3; 0.690` (`0.638`) / `304 / 2; 0.774` (`0.710`)** |
| All routes, `Deep` (300 tasks): sound / imp; whole (`SoundBoth`) | `184 / 25; 1.000` | `185 / 25; 0.965` (`0.913`) | `186 / 23; 0.988` / `186 / 23; 0.979` | **`197 / 22; 0.846` (`0.624`) / `198 / 21; 0.874` (`0.637`)** |

- *With no library in scope (`make public`), no leaf-bank bound pays on its own* (`1.012` to `1.141` of the record with table reads charged, `0.799` to `0.944` in concrete cells without reads): 1-cell primitive operators give no lever over 1-cell table lookups (`vocab.lisp` itself builds no vocabulary when `*library*` is empty), and 62–64% of enumeration sits in `:target nil` child banks (`fold` step, `where`, forward `select`) that only the unbuilt coarse row (§7.2) and problem-label construct tables (§7.4) can reach.

What was found:

- *The tables are right, and there is little left for them to do.* On none of 259 tasks do they put off a class that an answer needs. But the level below the answer, in the bank of the root problem, is 5.3% of the cells of the default search, and no vocabulary can save more than that there.
- *The early comparison does most of the work, with no vocabulary.* It takes 2.5 times fewer cells than arm 1 and is the default.
- *Passes by type alone add almost nothing to it.* Arm 3 solves the same 297 tasks as arm 2, with 0.7% fewer cells.
- *The cost is in the choice of route.* Three fifths of the cells go to routes other than the leaf route, which finds nearly every answer of this battery. Measured in a script and not built: with each route's predicted cost weighted by counts of how often it gave an answer on the other half of the tasks, arm 6 goes from 298 to 308 sound and from 1,771 to 1,327 million cells.
- *The order of the library hardly matters,* and counts of past use buy nothing there.
- *The law route does not pay on this battery.* With it the search solves 296 tasks where the default search solves 297, returns the same 2 impostors, and does 14% more cells. The verdict differs from the default search's on 3 of the 339 tasks: the route solves one task that the default search leaves unsolved, and two tasks that the default search solves end unsolved at the budget. The battery's tasks are random compositions of two to four functions. Few of them have functions on the outside that can be undone, and none has a conserved constant. The panel described next is made of tasks that have them. Without the comparison of a held term's own level (`laws-no-own`), the route gives 299 sound, 3 impostors, 18 not determined and 19 unsolved, at 2,045 million cells. Three of those sound answers and one of the impostors are answers that the rows do not decide: with the comparison each is reported as not determined, which is the default search's verdict on all four.

**X7, reflection: passed (`make x7`).** Evaluated across five suites and thirteen orthogonal ablation arms (`gates/x7.lisp`, `gates/make-x7-tasks.py`, `../docs/coarsening_physics_and_biology.md` §4.1–§4.4) with unified `Total Cells = Learn + Search`, strict whole-family holdout (leave-family-out) on `lifted`, `eclist`, and `1darc-xfer`, 5-fold holdout on `lf250`, and zero domain ASTs in the harness:

- *Compiled `*library*` Step-1 replay (`:replay`) and canonical Problem Memo (`:memo`)* are first-class metered mechanisms (`*use-replay*`, `*use-problem-memo*`). On `replay` (12 train $\to$ 12 fresh-draw/permuted test tasks with 51 library functions in scope), `:memo` cuts total cells by `-0.8%` (`1.06x`), `:replay` by `-8.0%` (`2.26x`, paying `6,738` learning cells), and `replay+memo` by `-8.2%` (`2.35x`).
- *On the 120-task, 12-family multi-route 51-operator `lifted` battery (6-fold leave-family-out)*, empirical route-policy and operator-scope ordering combine in `counts-all` to `102 -> 103` sound (`-0.7%`, `1.11x`), while `struct-noreplay` (`1.09x`) and `full` (`1.06x`, including `1,007,094` learning cells) maintain `103` sound vs `102` cold.
- *On the whole-family-holdout public benchmarks (`*library* = '()`)*, Stage 2 arity-$\le 2$ anti-unification and 1-hole higher-order `(:fn ...)` AST-fiber routes (`:hof`) paired with Stage 3 `:problems` scope guards lift `eclist` from `170` to **`174` sound (`7 -> 6` impostors)** across 56 held-out families and lift `lf250` from `125` to **`126` sound (`7 -> 3` impostors, `1.27x` mutual speedup**, vs `full-noguard`'s `123` sound / `4` impostors) for **`+5` net new sound tasks and `-5` fewer impostors** combined; and unseeded Stage-1 boundary synthesis (`37/40` sound) transferred to 900-task `1darc-xfer` lifts sound tasks by **`+149` (`178 -> 327`, vs `placebo`'s `176`)**, sibling-family-general programs by **`+159` (`156 -> 315` `fam>=90`, `96.3%`)**, cuts impostors from `28` to **`24`**, and saves **`-2,028.2M` total cells (`-14.5%`, `1.26x` mutual speedup)** (`struct-noreplay` gives the same `327` sound, `24` impostors, and `315` `fam>=90`). Stage-3 `:problems` scope guards synthesized via self-referential `solve-task` admit `100.0%` of `1D-ARC` while rejecting `99.5%` of `DreamCoder` (`+0.11%` cross-domain overhead, `0` sound lost) and `96.4%` of `LF250` (`+0.94%` cross-domain overhead, `+1` sound gained / `0` lost).

**The panel for symmetry and reorientation: measured, and it has no gate.** It is not one of the plan's nine experiments. You asked for it on 3 December, to test the law route and to measure where the kernel stands on tasks that have a symmetry. `gates/make-symmetry-tasks.py` writes 450 tasks in sixteen families, and computes every output in Python, so the kernel is shown rows and nothing else. 227 tasks are held out, and 223 are kept for whatever a later arm learns; no arm reads those yet. A task has 8 rows and is scored on 100 held-out rows. The budget is 50 million cells for each task. A task made from library functions is solved with the 51 functions of `gates/library.sexp` in scope, and the others with no library at all.

Seven families have the output inside a *law*, a relation that holds on every row. In `peel` the output is under functions that can be undone, and `blunt` is its control, with outer functions that cannot. In `implicit` the task is given as a law, such as `shift1(y) = neg_all(xs)`, and at least one function around the output has no inverse in the library. In the two `conserved` families a sum of terms equals a constant that no row shows, such as `a - b*c = 15`, and in the two `balance` families a sum equals a term. Each variable of such a law is asked for in turn, on the same rows. Nine families have a *symmetry*, and nothing in the kernel looks for one, so on those the panel measures where the kernel stands. `fold` is a conditional that the symmetry of exchanging two inputs would shorten, and `branch` is its control. `fold-seq` is the same inside a sequence. `step` and `recur` build each element from the one before. `reflect` and `period` repeat the input along the output. `paired` gives rows in pairs under a symmetry of the function, and `unpaired` is its control. A task of `fold` or `branch` whose test compares two inputs has one row in which those two are equal, and a task of either family has one or two rows more than 8 where another conditional of the same shape would otherwise fit its rows.

On the 227 held-out tasks, in three arms that took turns in one block:

| Arm | Sound | Impostors | Not determined | Unsolved | Cells, in millions | Seconds |
|:--------------------------|--------:|------------:|-------------:|-----------:|-------------:|----------:|
| `off`, the default search | 135 | 1 | 4 | 87 | 4,751 | 192 |
| `law`, with the law route | 153 | 1 | 4 | 69 | 3,957 | 156 |
| `term`, the same with a term from a law sized by its own nodes | 149 | 1 | 4 | 73 | 4,255 | 167 |

Sound programs by family, of the held-out tasks:

| Family | Tasks | `off` | `law` | `term` |
|:---------------------|------:|------:|------:|------:|
| `peel` | 30 | 18 | 19 | 19 |
| `blunt` (control) | 30 | 12 | 12 | 12 |
| `implicit` | 24 | 6 | 19 | 15 |
| `conserved-sum` | 5 | 4 | 4 | 4 |
| `conserved-factor` | 12 | 0 | 4 | 4 |
| `balance-sum` | 17 | 17 | 17 | 17 |
| `balance-factor` | 22 | 22 | 22 | 22 |
| `fold` | 11 | 11 | 11 | 11 |
| `branch` (control) | 11 | 11 | 11 | 11 |
| `fold-seq` | 8 | 0 | 0 | 0 |
| `step` | 10 | 10 | 10 | 10 |
| `recur` | 8 | 2 | 2 | 2 |
| `reflect` | 9 | 2 | 2 | 2 |
| `period` | 6 | 0 | 0 | 0 |
| `paired` | 12 | 10 | 10 | 10 |
| `unpaired` (control) | 12 | 10 | 10 | 10 |

What was found:

- *The law route gains where the output is inside a law, and nowhere else.* It solves 13 more tasks of `implicit`, 4 more of `conserved-factor` and one more of `peel`. The control `blunt`, whose tasks are as large as those of `peel`, does not move. So the gain comes from the functions that can be undone and not from the size of the tasks.
- *It saves work where the default search finds the answer by a longer way.* On `balance-factor` both solve all 22 tasks, the route in 1.0 million cells and the default search in 8.7 million. On the six tasks of `implicit` that both solve, the route takes 4.2 million cells and the default search 39.3 million. Over all 134 tasks that both solve, the route takes 4% more cells (347 million against 334 million). Without the comparison of a held term's own level, which the next two items describe, the two are within 2%.
- *Its answers are held to the default search's standard on rivals.* A term from a law is found ahead of its size. Such a term is accepted once every smaller term is ruled out, and the level of its own size was never compared, so a rival of its own size would not be met. While the route is on, that level is compared before the term is accepted, for as long again as the term took to find and from the classes already stored. This is the setting `*compare-own-level*`, and you ruled on 4 December that the comparison is made whenever the route is on. Without it the route returns two impostors that the default search does not. Both are one function, which the default search reports as not determined because it meets a rival of the answer's own size. With the comparison the route reports both as not determined too, and loses no sound task. The one impostor that stays is the default search's own.
- *That comparison costs about 1% of the cells.* The arm `law` does 3,957 million cells with it and 3,924 million without it, which is 0.8% more. On the 153 tasks that are sound either way it is 7% more. Of its 107 comparisons, 35 covered the whole level, 33 covered the part that takes nothing from the level below, and 39 stopped when the work allowed ran out. In the default search the comparison is not made, and making it there would change no verdict of the panel.
- *Comparing that level exactly costs more than it saves.* It was measured in a scratch copy and is not in the kernel (`../docs/symmetry_audit/own-level.patch`). On the panel it leaves no impostor, and 147 sound tasks where the route as built has 153. On X4, with the law route on, it gives 283 sound tasks and 2,789 million cells, where the default search without the route gives 297 and 1,815 million. A level can be compared in full only when the level below it is stored in full, and the default search does not do that for an ordinary answer. The patch could also miss rivals, as the note says, so these counts of sound tasks are a ceiling.
- *Sizing a term by its law is the better of the two sizings here:* four more tasks of `implicit`, 7% fewer cells, the same impostors.
- *What the route does not reach.* The two conserved laws of five variables, whose left side has 9 nodes. The five tasks of `implicit` whose right side needs 5 nodes: a right side is a class of the problem's own bank, so the default search must have stored it. And 7 tasks on which a law gave a term that met the rows, and the terms smaller than it were not all ruled out within the budget.
- *Where the kernel stands on symmetry.* It finds a symmetric conditional of this size as readily as an unrelated one (11 of 11 each), and gains nothing from the symmetry. It finds no such conditional inside a sequence (`fold-seq`, 0 of 8), and little where the output repeats the input (`reflect` 2 of 9, `period` 0 of 6) or is built with no sequence to scan (`recur` 2 of 8). Rows that come in pairs under a symmetry help no more than four ordinary rows.
- *A fold pays through its name, and the library has the names.* The panel poses `fold` and `fold-seq` with no library in scope. The library that the kernel found holds `min`, `max` and `abs`. With the 51 functions in scope the 11 tasks of `fold` take 224,278 cells in all where they take 31.8 million as posed, which is 140 times fewer: `(if (< x1 x0) (+ x1 x2) (+ x0 x2))` becomes `(+ x2 (min x0 x1))`. Inside a sequence those names are not enough, and `fold-seq` is 4 sound of 8. It is 8 of 8, at 20.6 million cells in all, once the four sequence folds are in scope as well: `zip_min`, `zip_max`, `map_adj_min` and `map_adj_max`, the four functions of the Python library that the kernel does not find. It does find all four, sound, when they are posed with only `min` and `max` in scope (0.6 to 9.7 million cells each), and it does not find them at 50 million cells with all 51 in scope. So the names build on one another, `max` then `zip_max` then `(sq_all (zip_max xs ys))`, and what keeps the four out of the library is the scope in which they are posed.
- *What a mechanism for symmetry could add on these tasks, as a ceiling.* Posed with the smaller and the larger of the two inputs given as two more leaves, `fold` takes 7,165 cells and `fold-seq` is 6 sound of 8 at 2.0 million cells. That is about 30 times fewer cells than the library's names give on `fold`, and about 10 times fewer on `fold-seq`. It is a ceiling because the work of finding the symmetry is not counted, and because the fold counts as one node. A swap of two inputs cannot be seen in the rows of these tasks, since no two rows are swaps of one another.

**The four task sets from outside: gated on a record.** These are not among the plan's nine experiments. They are the sets that `../docs/datasets.md` and `../docs/reflection_datasets.md` measured on, and that the figures of 7 December under "What has been learned" were taken on. On 8 December 2026 you asked for them to be fixtures of the kernel: gates that are run when something is added, and against which an ablation is read. `gates/make-public-tasks.py` says what each set is and how its rows are split, and its task files are the files of those measurements byte for byte. A task is solved alone by the default search, from its rows and nothing else. No library function is in scope, and the solvers of the inverse row are those of gate X3.

| Set | What it is | Tasks | Rows given and held out | Cells a task | Sound | Impostors | Not determined | Unsolved | Cells, in millions |
|:---------|:--------------------------|------:|:----------------|------:|------:|------:|------:|------:|-------:|
| `lf250` | The List Function 250 | 250 | 8 and 3 | 50 million | 116 | 10 | 2 | 122 | 6,984 |
| `eclist` | DreamCoder's list tasks | 217 | 10 and 5 | 50 million | 168 | 13 | 16 | 20 | 1,561 |
| `sygus` | The SyGuS strings by example | 109 | 3 to 8, and the rest | 20 million | 34 | 1 | 2 | 72 | 1,449 |
| `1darc` | 1D-ARC | 900 | 3 and 1 | 20 million | 118 | 28 | 16 | 738 | 16,207 |

These are the record, made at commit `8518320`. Each set has one under git, `gates/public/SET-record.sexp`, with a line for each task: its verdict, its cells and the program returned. Cells are exact and repeat from run to run, and the number of processes changes nothing but the time, so `make public` compares a run with the record task by task and prints every difference: the verdicts that moved and on which tasks, the programs that changed, and the cells that changed. A change that is meant to be mechanical leaves no difference.

The gate of a set passes when the run has no fewer sound programs than the record, no more impostors, and no defect. Work may drift: a difference in cells is printed and fails nothing. When a change is meant to move the figures, `make public-record` writes the records again, and they are committed with the change, so that their diff says what moved.

An ablation or an arm is run against the same record, with a form that each process evaluates once the kernel is loaded:

    sbcl --script gates/public.lisp lf250 sygus jobs=16 label=off with='(setf *use-determined* nil)'

That run gives 108 sound and 13 impostors on the List Function 250 and 20 and 3 on the strings, which are the figures of 7 December for that switch, and it fails both gates. It lists the 12 and the 14 tasks whose verdict moved. The lines of a run are written to `gates/results/` in the form of `../docs/datasets/bench.lisp`, so the scripts there read them (`summ.py` gives the counts by family).

What the gate does not do:

- *It has no limit on time.* A search that does not end stops the run. At commit `d924c21`, before a product was bounded by the fuel that is left ("Asked of you now", item 5), one process of sixteen on 1D-ARC had not ended after seven minutes.
- *It runs one arm.* The List Function 250 in the paper's form of trials, the arms with the library in scope, and the ladder of functions accepted are still run from `../docs/datasets/`.
- *The held-out rows are few:* 3, 5 and 1 on three of the sets. An impostor can pass as sound there, as `../docs/datasets/README.md` says.
- The four suites here use 1D-ARC. The later [ARC-AGI-1 experiment](../docs/v2_reflective_search/grids.md#arc-agi-1-on-the-reserved-half) uses two-dimensional grids from the public training split.

## What has been learned

Each of these is a measurement with its script. The note named has the figures and the date; most were not run again after later changes.

- **The size-order rule is dear.** On five small tasks whose answer is a conditional, ruling out every smaller term costs 1.4 to 240 times the work of finding the conditional. A conditional of more than 13 nodes cannot be confirmed at all, since the enumeration stops at 12. That keeps four functions of the Python library from being found: `map_adj_min`, `map_adj_max`, `zip_min` and `zip_max`. (`notes/gates-x1-x2-x3.md`, `notes/measurements.md`)
- **Without the strict size-order rule the rows that find a term ahead of its size pay, and impostors rise where no library is in scope.** Measured on 7 December 2026, when the rule was switched off by default, over 1,061 tasks with the library in scope (the X4 held-out tasks, 480 compositions under twelve functions of two arguments, 80 under `zip_add`, and 162 that need a function withheld from the library). With the library's solvers and their readings, sound programs go from 423 to 609 at 8 rows and from 412 to 581 at 32 rows, and impostors from 31 to 76 and from 3 to 6. With the integer solvers alone, sound programs go from 422 to 495 and from 435 to 516, and impostors from 36 to 63 and from 4 to 7. X4 alone, integer solvers, 8 rows: 297 sound and 2 impostors become 297 and 3, with 10% fewer cells. With no library in scope it costs: the ladder of gate X3 goes from 11 sound and no impostor to 10 and 2 (the gate is marked as passing for now), the 61 library tasks, each alone at 50 million cells, from 48 and none to 51 and 4, and the held tasks of the symmetry panel, posed with no library, from 93 and 2 to 106 and 10 (with the law route on, from 97 and none to 110 and 7, since the level of a term's own size is no longer compared). Under the strict rule, of the terms still held when the budget ended, no conditional was right (0 of 53) and 508 of 558 other terms were. Keeping the rule strict for conditionals alone gave 609 and 66, and 579 and 4, on the first pair of figures, and left gate X3 as it was. The runs were made out of tree, on a copy of the kernel, and no script for them is here.
- **A hole is worth asking for where its requirement determines it.** Measured on 7 December 2026, when the index row and the aligned selection came to do so (`*use-determined*`), over 2,684 tasks with the integer solvers, at 50 million cells a task (20 million on the strings and on 1D-ARC). Sound programs go from 1,249 to 1,274 and impostors from 91 to 85, in 2.8% fewer cells. The gain is where an index is an offset or a conditional that the enumeration would otherwise have to spell out. With no library in scope, List Function 250 goes from 108 sound and 13 impostors to 116 and 10, the DreamCoder list tasks from 161 and 14 to 168 and 13, and the SyGuS string tasks from 20 and 3 to 34 and 1. Nearly all of it is the index row: the selection adds two sound programs and takes away two impostors. With the library in scope no verdict changes and the cells rise by up to 1%: the X4 held-out tasks stay at 297 sound and 3 impostors, in 1,642,218,005 cells where they took 1,629,470,704, and at 314 and none on 32 rows. It costs where some row leaves the index open. The problem on the other rows then has a bank of its own, and its answer is confirmed twice, there and in the problem it serves. `map_adj_min` and `map_adj_max`, each posed alone, are now found as `(at x0 (if ...))`, which is smaller than what was found before, at 105 million cells where that took 23 million. At 50 million they are lost, so the 61 library tasks go from 51 sound to 49, and the panel with no library from 106 sound and 10 impostors to 105 and 11 (with the law route on, from 110 and 7 to 109 and 8, on the same two tasks). With the library's solvers and their readings no verdict changes either: the X4 held-out tasks stay at 298 sound and 4 impostors, in 0.7% more cells, and the 80 tasks under `zip_add` at 60 and 1, in the same cells. On 1D-ARC the rows that determine an index are few: of 602 such problems, 530 gave an answer that failed on another row, and none gave one that held. The fall-back to the leftmost alignment is what finds `dedup_adj` on rows with equal neighbours (sound, at 968 million cells): the positions that every alignment agrees on say only "keep" there. With the switch off, 2,670 of the 2,684 searches cost what they did before, to the cell, and the other 14 differ by the next item alone. The four sets from outside are run with `docs/datasets/bench.lisp`.
- **Multi-step vocabulary reach pays when paired with pre-evaluation verb-table sleeping, per-row Knuth hypergraph DP, and cheap 1-pass words — and only when a library is in scope.** Measured on 8–9 December 2026 in `../docs/multistep_reach/` (`../docs/multistep_reach.md`, sections 8 to 10). Merging 3–4 orthogonal words into one 56–89-state abstraction (found from the library alone by `words.lisp`) carries multi-step horizon signal (`33.6%` of pairs at `H >= 3` under Knuth per-row hypergraph DP), whereas an initial post-evaluation wake-sleep store (`wake.lisp`) forfeited penultimate-level savings, clamped `H <= 3` via a hardcoded `(:bool . 1)` conditional shortcut, and inflated confirmation debt on held-ahead `decode`/`if` fits, tying 1-step arm 6 (`0.67–0.68` vs `0.66`). Restoring pre-evaluation candidate sleeping, Knuth per-row hypergraph DP, and lazy row-0-first labelling (`wake_plus.lisp`) cuts four-set leaf-route solved-task work to `0.482` (`handj`) and `0.480` (`kl0`) (`0.248–0.363` on plain compositional answers), solves `+16` to `+21` more `Deep` tasks, and in full all-routes search with the 51 library functions in scope reaches `304` sound on X4 at `0.690` / `0.774` whole-set work and `197–198` sound on `Deep` at `0.624–0.637` solved-task work. Metering actual inner-VM `*spent*` cells inside composite `seqlib` words (`strict-word=1`) shows that interpreted multi-pass library words cost ~13–28 inner-VM cells per AST node (`wake.lisp` `kl0` rises from `0.781` to `1.228` on X4 when metered strictly, vs `0.762` under `wake_plus`), confirming §6.1 of the plan: kernel words must be cheap 1-pass observations. Where `*library*` is empty (`make public`), 1-cell primitive operators and `:target nil` child banks (62–64% of enumeration) leave no net saving without the unbuilt coarse row (§7.2) and problem-label construct tables (§7.4).
- **One unit for a product was no bound on the work.** A step that squares what it is given doubles its length at each element, so a fold of it over 30 elements ran for minutes within the fuel of one cell. Before 7 December that stopped one 1D-ARC task of 900 and 15 SyGuS string tasks of 109 for more than two minutes each, under 20 million cells; with a wanted column on the index, which gives more integer problems a fold to try, it stopped 38 of the 900 (in the first form of those routes that I measured; the form that is built was not run without the remedy). A product that would take more work than the fuel that is left is now the out-of-fuel cell (`times` in `ops.lisp`), and none stops. No product is charged for its length: 14 of the 2,684 searches change in cells and none in its verdict. You have not ruled on this ("Asked of you now", item 5).
- **A row that finds a term ahead of its size changes no verdict** while that term must wait for every smaller one. This holds for the inverse row and the index row on the ladder. In cells, the ladder takes 14% less with the inverse row than without it, and the same with the index row as without it. (`notes/decisions-beyond-the-plan.md`, `notes/scheduler-predictions-2026-12-03.md`)
- **The scan and decode rows pay where a task needs them,** by orders of magnitude. On the ladder each changes no verdict and under 2% of the cells. On a task that looks like a scan and is not one, the scan row costs three times the cells. (`notes/routes-and-requirements.md`)
- **Distractors widen the search.** With 40 distractor functions in scope the ladder went from 12 sound programs and no impostor to 11 sound and 2 impostors, at 4.4 times the cells (measured on 2 December, before that day's rulings). (`notes/naming.md`, and an earlier run in `notes/measurements.md`)
- **The measure of a fit by its place depends on the size of the library and on which route enumerates first.** Two prices of names were measured in its place, flat and by use. Either returns no impostor on the ladder with distractors in scope, where place returns up to two. But each refuses four sound programs of the ladder that place accepts, and removes none of the battery's impostors. A spec of four rows is refused under both, because a fold costs more bits than four outputs. (`notes/naming.md`)
- **Of the 61 library functions the kernel finds 52,** all sound, when the tasks are posed in passes. Posed as a ladder it finds 38 and returns one impostor, because each function found widens the next search, and because a term still held when the budget ends is returned. A 53rd, `half_all`, is found when posed alone, since `/` rounds down. (`notes/measurements.md`, `notes/audit-2026-12-02.md`, `notes/rulings-2026-12-02.md`)
- **A constant has a price.** With 2 in scope at one node, impostors appear. A constant that a route writes for itself counts by its bits. (`notes/constants-sizes-rows-energy.md`)
- **Sizing a conditional as a graph** finds the withheld functions, admits an impostor, and makes the size-order rule a judgement and no longer exact. (`notes/constants-sizes-rows-energy.md`)
- **Energy is ruled out as the order of acceptance.** It prefers a wrong program that fits by a special case, because that program does less work. It was not tried as the order of search, or as a tie-break. Between two programs that fit, the graph size chose the truth most often. (`notes/constants-sizes-rows-energy.md`)
- **Whether a task's rows suffice can be asked before any search,** and the task files are made by that rule, at a margin of 12 bits. (`notes/constants-sizes-rows-energy.md`)
- **Seconds are compared only between runs that took turns,** each in a process of its own. The place of a run in a process, and the hour, each moved the seconds by 12 to 16% with every cell the same. (`notes/x4.md`)

## Open questions, sorted

This section preserves the earlier design discussion and the evidence available at the time. For what is implemented today, see the [status table](#where-things-stand-13-december-2026) and [current experiments](../docs/v2_reflective_search.md).

The rule of sorting is yours, of 3 December: a decision that costs neither complexity nor time need not be made; one that does cost needs evidence, and a comparison of the arms with what the kernel is for; and some evidence will come only from larger problems.

### Settled

You have ruled on each of these, and nothing in this list waits for you.

- The twenty decisions beyond the plan (the table above). On the nineteenth, one reading of mine of your words waits for a yes or a no, under "Asked of you now".
- The ten items that the audit left for your decision, on 2 December (`notes/rulings-2026-12-02.md`).
- Three of the four decisions on X4, on 3 December: correct the scheduler's predictions (done); integer words scored by bits (confirmed); the gate (relaxed). On the fourth, passes by type as a default, you asked what it costs in complexity. The answer is in `notes/scheduler-predictions-2026-12-03.md`, and the item is in the parked list below.
- Threads are not a priority. Each thread needs a kernel of its own, and that works. A kernel that threads share is not pursued, and the settings (the grammar, the library in scope, the prices, the switches) are still variables.

### Closed without a ruling: the default costs nothing

Each of these is a choice of mine that I had flagged for you. None adds complexity or time, so by your rule each stays as built. None will be put to you again unless a result makes it matter.

- `try` replaces a fault and leaves `none` as it is, and does not replace both, because `try` is how a program observes a failure, and a missing cell is not one.
- Gate X2 compares its old baseline on a truncating division that the gate script defines, and no new baseline was recorded. The consequence: X2's pass is for the division that truncates. For the kernel's own `/` no solver is found for the divisor.
- The place of a fit that an aggregate route puts together is multiplied by the number of aggregate routes, and not left as it is, because the search chose among that many.
- The leaf route ends at once when no operator of the bank can make the wanted type, and does not stay open with nothing to try.
- The tentative pass puts candidates off inside the one bank. The plan's working copy and its reserve are not built: this form is simpler, evaluates nothing twice, and can lose no answer to a wrong table entry.
- The tallies that gates read are kept in the kernel struct and not in the search. A kernel keeps the ledger of its last search and not that search's whole state.
- The count of what each operator costs, from which a step is predicted, belongs to one search and starts empty. Carrying it from task to task would be a first thing read from past searches, and the predictions are even without it.
- The projection route still predicts the step that makes its test at one cell for each row, and a route that works through one sub-problem predicts the same for the step that makes that sub-problem. Both are a hundred times or more too low. Together those steps are under 0.6% of the cells of the default search.
- X7 runs the record readers on a training partition. X5 schedules its own lessons and comparisons between checkpoints (`agenda.lisp`).

### Parked until larger problems give the evidence

Each of these has a default that works today. None blocks reflection. Each item says what is known, and then what would decide it.

- **The measure of a fit: its place, or names priced by use.** Place solves more on the ladder and the battery. With distractors in scope it returns one or two impostors on the ladder where names return none (`notes/naming.md`). *Decided by:* a run in which the library grows (X5).
- **The projection route: among the others, or alone.** The two give the same verdict on all 339 battery tasks. They differ on one spec of the ladder, `map-adjacent`, which only the second keeps (`notes/rulings-2026-12-02.md`). *Decided by:* a task set on which they differ on more than one task.
- **The size-order rule for a term found ahead of its size.** You ruled on 7 December 2026 that the strict form is off by default (`*use-size-order*`), to be revisited; what that buys and costs is under "What has been learned". What follows is about the strict form. It is dear, and it keeps four library functions from being found when they are posed with no library in scope, or with all of it. Posed with only `min` and `max` in scope, the four are found and sound, because each is then a term with no conditional (`notes/laws-and-symmetry-2026-12-03.md`). The rule is exact against the plain enumeration only: a term from the decode row can be accepted while another route would still find a smaller one. The graph size finds the four and admits an impostor (`notes/constants-sizes-rows-energy.md`, `notes/audit-2026-12-02.md`). *Decided by:* tasks whose answers are conditionals, and for the four functions by the scope in which the library's tasks are posed, which is X5's matter.
- **Constants in the enumeration beyond 0 and 1.** With 2 in scope at one node there are impostors, and fewer at a higher price (`notes/constants-sizes-rows-energy.md`). *Decided by:* a task that needs one. None of the library's does today.
- **Routes narrower than the plan's table.** Seven are listed in `notes/audit-2026-12-02.md`, item 3: the aggregate, inverse, `where`, fold, selection and tuple routes, and the split. `seq-corr` needs the smaller of two lengths, which the aggregate route does not read. *Decided by:* a count, on a larger set, of the tasks that need each.
- **The index route keeps the look-ahead off for its bank.** That costs work and no answer. It is low priority, at your ruling. *Decided by:* its share of the cells on a larger set.
- **X3 on the strict count.** 11 sound programs. On your reading, 16 of 16 (`notes/gates-x1-x2-x3.md`). You said to revisit it if it proves a problem.
- **Two limits of the rival check.** In the default search a strict term's own level is not compared, and a fit found before the level below it is complete has rivals that are not yet stored. 2 impostors remain in arm 2, and 2 in arm 6 (`notes/rulings-2026-12-02.md`). The first limit is closed while the law route is on, at your ruling of 4 December: the term's own level is then compared for as long again as the term took to find, as far as the classes already stored allow. Without that, the route lets through 2 impostors on the panel and one on X4, beside three right answers on X4 that the rows do not decide. In the default search the same comparison moves no verdict of the panel or of X4, so it is not made there. Comparing the level in full costs 14 sound tasks on X4 (`notes/laws-and-symmetry-2026-12-03.md`). The second limit is as it was. *Decided by:* the number of such impostors on a harder set.
- **The variables in scope under a projection.** A problem posed on a projection has only the projected terms for its leaves, and the inputs those terms mention are carried to its sub-problems as bound columns (the slot `bound` of a problem). A cleaner form is not built: fresh variable names for the leaves of a projected problem, with the terms put back when its answer is offered. It would change the sizes of terms inside such a problem (`notes/laws-and-symmetry-2026-12-03.md`). *Decided by:* a measurement on X3 and X4, if you want the slot gone.
- **A certificate on a function whose callee is defined again.** Nothing false is certified as built. Deferred at your ruling (`notes/audit-2026-12-02.md`, item 7). *Decided by:* X5, where functions are redefined.
- **Whether the laws could make the spelling of a term canonical** (your question on decision 12). They could, and nothing does so. `construct-table` groups by spelling. How many cells of a record would become equal was not measured (`notes/decisions-beyond-the-plan.md`). *Decided by:* that measurement, on the record of a larger set.
- **The benchmark.** Four things: the rule that sets a task's rows reads the kernel's own programs; X4 is not run on the ladder with distractors; no task needs a function never used before; and the library file has 51 functions where the kernel now finds 52 or 53 (`notes/rulings-2026-12-02.md`, item 9). Each can be mended, and each means making the library run and X4 again. *Decided by:* doing them together, when the next task set is built.
- **Operators that read a term or follow a map.** None exists. v1's family of them scores 433 points, a fifth of this whole kernel (`notes/record-of-a-search.md`). *Decided by:* the first experiment that needs the kernel's own search to work on terms (X8 or X9).
- **Labels in the record.** The plan's derivation space has the labels of a problem among its columns. They are not written, and how the labels of a whole column become one cell is not settled. *Decided by:* whether the second arm of item 2 below pays. Only then is the third arm worth its complexity.
- **Replay and the memo.** Replay tries every stored solution of the right type before any search; it reads the library and is small. The memo treats two problems with the same space, requirement and context as one. Neither is built. *Decided by:* tasks that recur or share parts, which the set of item 1 below should have.
- **The vocabulary beyond X4.** `vocab.lisp` is 212 points, a tenth of the kernel, beside the passes in `store.lisp` and `synth.lisp`, which are about 100 points. On the battery arm 6 takes 2.4% fewer cells and 9% fewer seconds than the default search (5.1% fewer cells after cheap probes and size-order off). The gate is relaxed (`notes/x4-gate-relaxed-2026-12-03.md`), and the multi-step wake-sleep overlay (`../docs/multistep_reach/wake_plus.lisp`, `../docs/multistep_reach.md` §10) now shows a 23–31% whole-set cell reduction and +7 sound tasks on all-routes X4 (and +13–14 sound tasks at `0.62–0.64` solved-task work on `Deep`) when `*library*` is non-empty. *Decided by:* whether to fold `wake_plus.lisp` (with 1-pass compiled words) into `store.lisp` / `vocab.lisp` alongside or after reflection's route/coarse-row work.
- **Passes by type as a default** (arm 3). You asked what it costs in complexity. Turning it on adds no code, and the mechanism it uses is about 100 points, which stay in the kernel while the vocabulary does, since arm 6 acts through them. With the predictions corrected it gives the same 297 tasks as the default search with 0.7% fewer cells, so it is left off (`notes/scheduler-predictions-2026-12-03.md`). *Decided by:* the same harder tasks as the vocabulary, or your word.

### To decide before reflection is built further

This list records the earlier debate. X7 now has a lifted set and family splits. X5 reuses records, costs and counterexamples across questions, with control arms in the scorer.

These cost complexity or time, so by your rule each needs evidence and a comparison with what the kernel is for.

1. **The task set.** The gate of X7 is "a measured reduction in work on problems not used to collect the counts". The battery shows it only in a trivial form. Counts taken on one half did cut the work on the other half, from 1,771 to 1,327 million cells, with ten more tasks solved. But the leaf route gave 273 of the 283 answers on the counting half (counted on 1 December, and not again since), so what was learned is "nearly always the leaf route", and that would hold the right route back on the ladder, where most answers need `tabulate`, `fold` or a selection. The ladder has 16 specs, too few to learn from and test on. Reflection needs a set in which the right route differs from task to task and can be told from the task. Three candidates, none of them built:

    - *Lifted tasks over the library.* For the functions the kernel has found, tasks of the kinds the ladder has: a function applied to every element, a selection by a predicate, a fold or a scan with a function as its step, two sequences combined element by element. Mixed with compositions, half to learn from and half held out. This is the one I would build. It costs a generator in Python beside `make-tasks.py`, a run of the rule that sets the rows, and a first run of the default search. It needs no kernel code.
    - *The battery with five or six functions in a task.* One argument to the generator. It tests depth, and the leaf route would still give every answer, so it would not test the choice of route.
    - *The ladder with the library in scope,* which is the plan's wording of X4. It is scripted already (`make distractors`), and it is 16 specs.

    *Asked:* whether to build the first, and whether its mix is right.

2. **What a search may read from past tasks.** The audit reads the plan's reflection as working at two speeds (its section 6.1). Between tasks, tables are made from the record; during a task, a search reads them and does not change them. The correction of the predictions is neither: it adjusts predictions inside one search from that search's own steps, and carries nothing to the next task. It does not conflict with the plan's form. It leaves two things that only knowledge of past tasks could remove. Three fifths of the cells on the battery still go to routes that do not give the answer. And problems are still posed in vain: a fold posed 601 and 83 were solved, an aggregate 4,012 and 76, the element of a tabulate 172 and 18. What is not yet shown is that a table carried from past tasks helps a new one by more than a single number does. Three arms would show it, on the set of item 1: nothing carried; a priority among routes from `construct-table`, by the kind of problem, which can be built on what exists; and the same by the labels of the problem, which is the plan's form. *Nothing asked until the set of item 1 exists.*

3. **What stays in the kernel.** Two kinds of thing cost complexity today without paying in the default search.

    - *Switches whose other arm lost the test it was given:* the flat price of names, the plan's score for integer words, the first forms of the label arms, and the early comparison made a level at a time. Two more lost one test and have untested uses: the energy meter, and the graph size of a conditional. I have not measured what each costs.
    - *Three mechanisms of the plan that no default search gains from yet.* `laws.lisp` (108 points) is read by gate X1 and by no default search. `reorient.lisp` (66 points) feeds the inverse row, which changes no verdict; the ladder takes 14% fewer cells with it. The law route uses both, the matching of patterns from the first and the solvers of the second, and it is off by default. `vocab.lisp` (212 points) is in the parked list above. Together they are a fifth of the kernel. Each is what a gate or an experiment was about, so I would keep all three until larger problems have had their say.

    *Asked:* whether to measure the first kind and retire those that have had their answer.

## What is not built

- **Reliable cross-family transfer from the record.** The kernel can read earlier solutions and scheduler steps. Benefits vary with the population and must be measured against the cost of learning.
- **Labels and seconds in the record.** The steps have cells predicted and spent, and no time.
- **A general interpreter for the store inside the VM.** X8 synthesizes operations on explicit data encodings. General decomposition of stored program terms and arbitrary evaluation of quoted syntax are still outside that experiment.
- **A source of genuinely new problems beyond a fixed environment.** X5 chooses its questions, including which failed tasks and decompositions merit more work. The supplied data and finite oracles still delimit the domain.
- **General use of maps in synthesis.** X9 searches maps between finite spaces. The optional coordinate and transport routes cover some factorizations. General map-valued holes and arbitrary alignments remain open.
- **An unrestricted self-call.** The grammar includes folds and scans. The experimental transport search can also express a sort by synthesizing a rank relation, with no recursive call.
- **General discovery of symmetries.** The optional law, transport and coordinate searches cover some cases. X5 can now propose and test solvers for learned definitions. Inferring a group action on a new problem and systematically using it for augmentation or compression remain open.
- **General guard search.** Bounded nested charts are optional. Unbounded nesting and general conditional search under arbitrary requirements remain open.
- **The splitting laws as terms.** Requirements are terms. The laws by which a construct splits one are Lisp code of the kernel (with higher-order `*library*` functions split compositionally by `pullback-ast-fiber` over their ASTs), checked each time by the evaluator.
- **The general residual of the decode row.** A residual is recognised when it is constant or the column of a class of up to three nodes. For a sequence, neither the near miss nor the residual may bind a variable.
- **Discovery of the input domain.** A caller may supply an admissibility predicate or declare rectangular inputs. The default draws can still violate implicit relations between arguments. Inferring and checking such relations from examples remains open.
- **Anti-unification of arbitrary execution graphs.** There are typed tree abstractions, common sections across cuts, and X6 tests on spaces of functions. Aligning reordered graphs with shared variable contexts is harder.
- **A simplifier of requirements.** There is none, so the contract on it has nothing to test.
- **For the vocabulary:** probes spread evenly over the pairs of labels, a judgement with more than two grades, a look-ahead on labels from a held answer, and tables for the kernel's own operators of two arguments.
- **Reliable returns from guidance.** A measured local reduction can be tiny compared with the cost of learning it. See [the hourly comparisons](../docs/v2_reflective_search/compounding.md#x5-recovers-the-reference-set-in-the-first-hour) for the cost test.
- **Two written forms.** The type of a row has no code, and a quoted term is printed and not read back.

## Notes

- [Reflective search and its tests](../docs/v2_reflective_search.md) covers the changes after the [12 December audit](../docs/v2_integration_audit.md).

The notes are a record. They are the whole text of this file as it stood at commit `01e2eb3`, moved on 3 December 2026 with no line changed and none left out, and they keep the figures of their dates. Each is listed with the titles of the sections that went to it.

- `notes/overview-as-it-was.md`: the head of the file (how to run it, the table of files) and "What is not built". This file restates both.
- `notes/gates-x1-x2-x3.md`: "The three gates", with how each figure moved.
- `notes/routes-and-requirements.md`: "The decode, scan and index rows", "Fuzzing", "Requirements are terms".
- `notes/record-of-a-search.md`: "The record of a search, and the two kinds of cell it needs". How it was built, what it was checked against, what it cost.
- `notes/decisions-beyond-the-plan.md`: "Decisions that the plan did not make". The eighteen, with their reasons, measurements and rulings.
- `notes/measurements.md`: "What the measurements showed", "A first look at the setting of X4: distractors in scope", "The Python library, posed as tasks", "Why ten operators are not found", "Enumeration by cost", "The composition battery", "Defects that the later measurements found".
- `notes/naming.md`: "The effect of naming".
- `notes/constants-sizes-rows-energy.md`: "Four follow-ups on the ten". What a constant counts for, the size of a conditional, selection with the output aligned, the rule for how many rows a task gets, energy as a price.
- `notes/audit-2026-12-02.md`: "The outside audit of 2 December 2026", up to your rulings on its list. What was mended, the rulings on its section 3.3, the list put to you, and what is not as the audit states it.
- `notes/rulings-2026-12-02.md`: the rest of that section. "Your rulings of 2 December on the list above" and "The larger matters (item 10)".
- `notes/x4.md`: "Experiment X4, as far as it is built". All ten arms, how the seconds were measured, what each arm is, the passes, where the cells go, integer words, the gate clause by clause.

Three notes were written on 3 and 4 December and were never part of this file:

- `notes/scheduler-predictions-2026-12-03.md`: your four answers on X4 in your words; why the scheduler's predictions were uneven; the correction and what it costs; every figure before and after; what a choice among routes would still give; passes by type and their cost in complexity; the memory that each run takes.
- `notes/x4-gate-relaxed-2026-12-03.md`: your ruling on the gate of X4; how its four clauses stand; why the vocabulary has little to do on the battery; and what to measure again on harder tasks.
- `notes/laws-and-symmetry-2026-12-03.md`: your three rulings on the law route in your words, and how I read them; what was built; the panel for symmetry and reorientation, family by family, and what each arm gives on it; sizing by the law beside sizing by the term; what the panel says about rivals, with the exact comparison of a term's own level measured in a scratch copy, the bounded comparison that is in the kernel, and your ruling that it is made whenever the law route is on; what a fold is worth as a leaf and as a name of the library; how the rows of the two families of conditionals are set; the defect in problems posed under a projection that the panel found, with its mend; and what it all costs in complexity. The audit that came before it is `../docs/symmetry_audit.md`, and the scripts of the note are in `../docs/symmetry_audit/panel/`.
- `notes/x7-reflection-2026-12-10.md`: your three rulings on preparing and completing Gate X7; the two-mode Kraft conditional evidence guard replacing `< (problem-root-n p) 8` in `offer`; Step-1 solution replay (`:replay`) decoupled from `:chart`; the row-order-invariant canonical Problem Memo (`:memo`); derivation-space count couplings (`reflect-policy`); Minton per-item `(saved - spent)` utility eviction; the 12-arm orthogonal ablation tables across `replay`, `lifted`, `eclist`, `lf250`, and `1darc-xfer`; and the `cccc` complexity breakdown (`4,381` points, `max = 55`).

Raw unversioned log dumps from 2–3 December under `gates/results/` were pruned on 3 December 2026; the notes above carry the recorded figures and scripts, and `make tasks` / the gate targets regenerate current outputs into `gates/results/`.
