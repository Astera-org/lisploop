# Audit notes: separators, coordinates, positions, transport; ARC-AGI-1 and CEGIS

Auditor: "grids". Labels: **measured** = I ran it; **source** = I read the code; **claimed** = an
agent document or result file says so and I did not re-run it. Paths under `v2/` refer to the frozen
working copy `/tmp/claude-1000/s/059147338321/scratchpad/work/v2` (identical to the uncommitted tree
when frozen); "HEAD" is `/tmp/claude-1000/s/059147338321/scratchpad/head/v2` (commit 2e896cd).

## 1. Scope

Read in full: `v2/separators.lisp` (635 lines), `v2/coordinates.lisp` (606), `v2/positions.lisp` (306),
`v2/transport.lisp` (248), `v2/validation.lisp:195-403` (the counterexample loop), the call sites in
`v2/synth.lisp` (90-100, 273-282, 586-591, 2055, 2077, 3084-3093, 3250-3279, 4108, 4173, 4183-4196),
`v2/task.lisp` (rectangles slot, `check-input-domain`, `*require-defined*`, `find-rival`),
`v2/probe.lisp:67-95`, `v2/uniform.lisp:78-118` and `v2/forest.lisp:18,74-76` (`*position-table*`),
`v2/gates/arc1.py`, `v2/gates/arc1.lisp`, `v2/gates/cegis.lisp`, and the tests that touch them
(`tests/phase2.lisp:234-423`, `tests/discovery.lisp:334-356, 499-520, 686-730, 1950-2024, 2460-2520`,
`tests/observations.lisp:100-170, 540-690`).

Docs read: `docs/topological_synthesis.md` sections 2-3, 5, 6; `docs/plan_v2c.md` 5.9 and 6.2;
`docs/v2_integration_audit.md` section 3 and "Local topological policy"; the agent's `grids.md`,
`position-results.md` in full; `partial-search.md` (first 145 lines), `counterexamples.md` (first 60
lines and the kernel section), `protocol.md` (the sections cited below), `compounding.md` and
`x5-releases.md` (transport passages), and the result tables under
`docs/v2_reflective_search/results/arc-confirm/` and `results/replica/*/h10/arms.tsv`.

## 2. What runs by default (source)

Switch defaults, `v2/synth.lisp`:

| switch | default | line |
|---|---|---|
| `*use-order-transport*` | nil | synth.lisp:90 |
| `*use-degree-transport*` | nil | synth.lisp:92 |
| `*coordinate-mode*` | nil (11 other values) | synth.lisp:94 |
| `*use-conflict-cuts*` | t (`:masks` is a third value) | synth.lisp:273 |
| `*separator-budget*` | 64 | synth.lisp:276 |
| `*guarded-projections*` | t (integer >= 2 turns on nested partitions) | synth.lisp:278 |

No kernel file binds the coordinate or transport switches; only gates and tests do
(`gates/arc1.lisp:21`, `gates/x5.lisp:125-126`, `gates/x5-score.lisp:56,78-79,171`,
`tests/observations.lisp:107,144`, `tests/discovery.lisp:342,505,716,2493`).

So a default `solve-task` executes, from this cluster, only:

1. Conflict pairs: `check-columns` (separators.lisp:79-92) replaces HEAD's
   `valid-chart-groups-p`/`dependency` call in the chart route and in `try-one-pullback`
   (synth.lisp:2077); a stored pair is tested before grouping (`missed-pair`, separators.lisp:16-20);
   `address-conflict-p` (separators.lisp:94-109) refutes an in-bounds address collision at
   synth.lisp:2055.
2. `extend-chart` (separators.lisp:142-164): a fallback in `determining-chart-level2`
   (synth.lisp:3278-3279) when no chart was found, conflicts exist and `*separator-budget*` > 0.
3. The depth-1 `guarded-chart-route` (`:partition`, separators.lisp:538-569), added by
   `add-projection-routes` (synth.lisp:4189-4196) when the problem has at least 8 rows
   (`chart-depth`, synth.lisp:586-591), at least two non-sequence leaves, is not already projected
   and tree depth < 5.

Everything else is unreachable by default: `coordinates.lisp` (606 lines), `positions.lisp` (306),
`transport.lisp` (248), the mask path (separators.lisp:22-74 and the mask branch of
`map-chart-keys`), the nested-partition machinery (separators.lisp:228-369 and 440-459, about 162
lines) and the gate-set (separators.lisp:570-635, used only by positions.lisp:261-275 and
`tests/observations.lisp:606-612`). By line count about 354 of the cluster's 1,795 lines are on the
default path; about 1,441 (80%) are opt-in code reached only from gates, tests and the scripts under
`docs/v2_reflective_search/`. By cccc (coordinator's `out/cccc-work.json`): separators 297,
coordinates 286, positions 136, transport 105 = 824 points, about 19.5% of the 4,222 added.

Route table: HEAD had 17 route names; the working tree has 30 (`record.lisp:49-50`). Four of the 13
new ones are this cluster's (`:partition :order :degree :coordinate`), plus `:reconsider` for the
counterexample loop.

## 3. File by file: claim, soundness, constants (source)

All four files are *proposers*. Every term they emit goes through `offer`, which runs `satisfies-p` on
the given rows, so none of the pruning arguments can produce a wrong fit; errors can enter only through
evidence/pricing (`:place`, `name-bits`) and through search order (which fit is reached first).
A problem's target and space are never mutated (`grep "setf (problem-target"` finds nothing), so
stored conflict pairs stay valid for the problem that owns them.

### 3.1 separators.lisp

Claim (header, lines 1-8, and `partial-search.md` "A refutation before enumeration"): if
`Y[i] /= Y[j]`, any set of coordinates on which Y depends functionally must contain a coordinate that
differs on (i, j). That is the standard witness of a failed functional dependency, and it is sound
for one fixed row space and target. Enforcement: pairs live on the owning problem
(`problem-conflicts`); on a sub-support a pair is used only when both endpoints are in the mask
(separators.lisp:188-192); an address collision is a refutation only when both addresses are defined
(separators.lisp:94-109, because an out-of-bounds read may be patched by a pad expression).
The agent states the limit itself: "There is no claim to have implemented general conflict analysis on
a decision trail" (`partial-search.md:22`).

`extend-chart` is a bounded hitting-set search: branch only on columns that split the first
unresolved pair, exclude earlier siblings for that pair. Sound, incomplete at the budget.

`guarded-chart-route` proposes `(if G A(k1) B(k2))`: pull the target back to the true and false
supports of a Boolean class, find a sufficient key on each, then solve two subproblems. No theorem
beyond "a proposal that is re-checked". Its acceptance thresholds are evidence heuristics.

Hand-set constants and special cases (agent-added unless marked):
- `*separator-budget*` 64 (synth.lisp:276), reset per depth (separators.lisp:421).
- `extend-chart` needs a pool of at least 3 (`(cddr pool)`, separators.lisp:147).
- `supported-coordinate`: support >= 4 rows, target not constant, key values-only,
  `2 <= count <= floor(n/2)`, every key value seen in two distinct original inputs
  (separators.lisp:193-201, 172-179).
- `cut-support`: each side >= 4 rows and the guard defined on every row (separators.lisp:221-226);
  `fork` needs >= 8 rows (separators.lisp:410); `chart-depth` = `floor(n/4) - 1` capped
  (synth.lisp:586-591).
- Depth 1 requires *different* keys on the two sides (`(not (eq (car yes) (car no)))`,
  separators.lisp:418).
- `partition-plan`: keys of cost <= 2, guards of cost <= 3 (separators.lisp:433-438);
  `guard-bank` grows a private Boolean bank to cost 3 (separators.lisp:477-502); route bound 4 at
  depth 1 (separators.lisp:538-569); nested planning price `7 x keys` (separators.lisp:440-459).
- The chart support modes `:base :reading :reading-triple :bottleneck` with constants 24, 2x, 3x,
  4, 16 (synth.lisp:3084-3093) are NOT the agent's: they are HEAD's `valid-chart-groups-p`
  (HEAD synth.lisp:2820-2830) with the dependency test moved out.

### 3.2 coordinates.lisp

Claim: a rank-k output is a pullback of the input. Stage 1, each output extent is an integer
expression of input extents (`infer-extents`, 96-116). Stage 2, per output axis an index expression
of one output index and the extents selects the input cell (`synthesize-indices`, 274-294); for every
candidate the inverse image of the wanted value is a bit mask and a product of candidates is feasible
only if the masks intersect (`inverse-images` 122-135, `axis-space-for` 141-158, `pullback-join`
216-230); a prefix with an empty intersection refutes all its completions. Stage 3, the value is a
function of one or two readings (`point-function` 468-491, `value-chart` 493-514), optionally with
readings suggested by the extent terms (`coupled-stages`, 304-442). The mask and prefix arguments are
sound and exact within the unit grammar and the fixed rows; `tests/discovery.lisp:686-707` compares
`pullback-join` with naive enumeration on all 256 cases. Rank-generic (no 2-D constant), no colour
constants in the kernel (the 0..9 check is in `gates/arc1.py:24-30`). Precondition enforced:
inputs are positive rectangles (`rectangular-axes`, 15-33); `add-coordinate-routes` (599-606)
registers only at the root, for innermost type :bool/:int/:gf, when the grammar has `at`,
`tabulate`, `length`.

Constants and special cases:
- 11 values of `*coordinate-mode*` (`:product :prefix :pullback :factor :factor-single
  :factor-direct :factor-scan :factor-coupled :position :position-single :position-direct`,
  synth.lisp:94-100; dispatch at coordinates.lisp:278-282, 435, 499-513, 560-580). Ten of them are
  ablation arms of one experiment kept in the kernel.
- Closed private grammars: index bank over `(+ - * / mod)` with `*prices* nil`
  (coordinates.lisp:64-84); point function over `(+ - * / mod < =)` (coordinates.lisp:471).
  Neither admits a library name or a higher-order form, so a learned library cannot help or be helped
  by this route.
- Size schedules 1, 3, 5 (and 7 for a single input) (coordinates.lisp:96-116, 274-294, 484).
- `point-function` adds every observed reading and target value as an integer literal
  (coordinates.lisp:476-483): a data-derived constant pool that ordinary search does not get.
- `supported-origins`: at least two tuples recur across examples (458-466);
  `balanced-column-p`: a floor/ceil rule (385-392); `accessible-p`: an injective/proportional
  scheduling heuristic (232-257).
- Route bound 4, a quarter of the budget (587-597).

### 3.3 positions.lisp

Claim: for same-shape input and output, each output cell is one of two arms (the current cell or a
constant; or two constants), and the arm is chosen by one test or a conjunction of two oriented tests
over "section statistics": for a query value q and one axis, the count, first index, last index,
number before and number after of the positions on that axis-section whose value is (or is not) q
(`section-measures`, 67-79: a fixed list of five). There is no theorem; it is a hypothesis language
for "recolour a cell by where it sits relative to occurrences of a colour". Each arm must be forced in
at least two examples (`decision-arms`, 28-45); query labels must occur in every example
(`site-literals`, 129-149). Int elements only, same shape only (hook at coordinates.lisp:543-549).
The agent says so: "The task families are designed tests of the proposed representation ... without
demonstrating discovery of this class on an unrelated domain" (`protocol.md`, "Independent
prediction tasks for sets of positions").

### 3.4 transport.lisp

Order route (10-99): if the output is a permutation of the input (multiset conservation), pair
occurrences stably (`occurrence-map`, 10-23), tabulate "i precedes j" on element pairs and look for a
Boolean relation that explains it; emit an O(n^2) rank-by-relation program (`order-term`, 49-60).
Sound as a proposer; incomplete because the stable pairing is one choice among many when values
repeat. Constants: cap 300000 cells, depth +5 (62-84), root only, sum of squared lengths <= 4096
(86-99).

Degree route (107-248): the output is a count, an index list or a selection determined by the degree
of each element in a learned binary relation. Predicate sizes 7, 5, 3, 3 (170-205), bound 4,
budget/8 (207-215), target type :int or (:seq :int) only, sum of squared lengths <= 4096 (235-248).

Origin (claimed, the agent's words): "Its relational decomposition was developed after observing
catalog failures" (`protocol.md:18`); "These proposals were developed after inspecting earlier
failures" (`compounding.md:21`).

### 3.5 The counterexample loop (validation.lisp:195-403)

`solve-with-counterexamples` (352-403) is a finite-teacher loop, not CEGIS with a verifier: the
caller hands a list of labelled rows (`oracle`); each round calls `solve-task` from scratch on the
task plus the rows bought so far, within one shared budget (default 5M cells, 8 rounds); a program
is `:consistent` only if `solve-task` accepted it and it agrees with every oracle row
(`refinement-witness`, 204-217). Modes `:single` (abstain on a miss), `:sequential` (add the next
unused row), `:counterexample` (add the row that refuted the program or its rival), `:batch` (also
refute the other recorded fits, `additional-examples` 223-232).

Options and who uses them:
- `:reuse` -> `reconsider-route` (254-273, registered at synth.lisp:4173): the surviving program
  and recorded fits compete on the enlarged root. Callers: `gates/cegis.lisp:25` and doc scripts.
- `:retain :traces/:levels/:graph` -> a `refutation-book` consumed by `advance-refutations` and
  `reopen-failures` (`demand.lisp:421-521`, about 100 lines). Callers: tests
  (`tests/demand.lisp:446,461`) and doc scripts only.
- `:membership` (a teacher function; `request-label`, `membership-witness`, 291-323). Callers:
  `tests/observations.lisp:533` and doc scripts only.
- `:require-defined` binds `*require-defined*` (`task.lisp:272`), a review contract.

The one kernel caller, `agenda.lisp:297`, passes none of them:
`(solve-with-counterexamples task oracle :ledger ledger :budget budget)`.

### 3.6 `*position-table*`

`forest.lisp:18`: "Optional actions on positions, shared across packed witness searches."
`make-position-table` (`uniform.lisp:78`) memoizes, per library operator proved parametric in its
element type and per input length (capacity 257), the index selection the operator performs, so a
packed witness bank can replace the outer call by a table read (`forest.lisp:74-76`). It is the one
structure in this area designed to outlive a task. Nothing in the kernel or the gates constructs one:
the only callers of `make-position-table` are `tests/discovery.lisp:1960, 1979, 2003` and scripts
under `docs/v2_reflective_search/`; `agenda.lisp:1441` and `validation.lisp:143` bind it to nil.

## 4. Relation to the machinery at HEAD (source)

- Conflict pairs are integrated into the existing chart route: `determining-chart-level2`
  (synth.lisp:3266-3279) now calls `map-chart-keys` where HEAD (synth.lisp:2996-3008) looped
  `consider-chart-tuple` with `valid-chart-groups-p`. This is reuse: the same `group-rows`
  test (`store.lisp`), with a memo of its failures; `conflicting-rows` (store.lisp:100-108) is the
  only store addition.
- `guarded-chart-route` is a second conditional beside `find-split` (synth.lisp:1331). It differs in
  one respect that matters: it chooses the cut *before* the branches exist and creates the two
  subproblems on the supports, where `find-split` combines partial fits already in the bank. It
  builds its own Boolean bank (`guard-bank`, separators.lisp:477-502) rather than asking for a guard
  subproblem.
- coordinates.lisp is a parallel implementation of the pullback idea that HEAD already has in one
  dimension (`try-one-pullback`, `try-tabulate-maps`, synth.lisp:2048 and 2178 in the working copy). It
  reuses `explode`, `reindex`, `group-rows`, `make-bank` and `find-split`, but runs three private
  banks with closed grammars and its own size schedule instead of creating subproblems, so the
  kernel's routes, library, vocabulary and wake never see the index or value problems.
- positions.lisp duplicates, with five hard-coded statistics, what HEAD does with learned data:
  `eval-root-coords` / `ensure-problem-coords` (synth.lisp:635-660) evaluate admitted library
  functions once on the root and carry them along `problem-home` as chart coordinates.
- transport's `occurrence-map` is a fourth way of finding a map between spaces. `docs/plan_v2c.md`
  5.9 lists three (by term, by refinement, by backtracking) and says cross-space witnesses are stored
  as data; none of the new files calls `wl-refine` or `find-space-map` (store.lisp:233, 302).
- Common shape: each of the four files contains its own search for "a column that is true on a set
  of forced rows, false on another, free elsewhere" (`inverse-images`/`axis-space-for` in
  coordinates, `disjoint-arms`/`decision-gates` in positions, `guard-masks`/`map-gate-covers` in
  separators, `signed-relations` in transport). The kernel's problems have one target column and no
  "admissible set per row" target; that missing generality is what each file works around privately.

Against the planning documents: `docs/topological_synthesis.md` 6.1 lists chart transport, clique
banks, vocabulary DFTA, MDL pricing and guard/map pairs as kernel implications; it does not
prescribe section statistics, a sort-by-relation schema, a degree schema or a rectangular-grid
solver. `docs/v2_integration_audit.md` ("Local topological policy") asked for "causal witnesses [in]
the derivation record, then ... one narrow, exact conflict-generalization consumer" and to "measure
whether a learned separator rules out a family of completions or merely the failed tree". The
conflict pairs are that narrow consumer, within one problem. The record writes the pairs
(`record.lisp:226-230`) but nothing reads more than their count (`agenda.lisp:322`,
`retries.lisp:24`), so nothing is learned from them across tasks.

## 5. Measurements (all measured, on the frozen copies)

Harness: `/tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp` loads a
copy's `gates/common.lisp`, sets `*solvers*` to `(integer-solvers)`, optionally evaluates one
configuration form, runs `solve-task` and the gate's judge per task, and writes one line per task.
Public sets carry no library; the X4 battery runs with the X4 library in scope on tasks whose
`:uses` are all in it. Budgets: LF250, DreamCoder list and X4 50M cells; SyGuS and 1D-ARC 20M.
Raw outputs: `.../agents/grids/runs/` (sample), `.../agents/grids/runs-full/` (full sets);
`compare.py`/`compare2.py` produce the tables. No run returned an `:error` verdict.

Configurations: `head` = HEAD copy; `work` = working copy, defaults; `off` =
`(setf *separator-budget* 0 *guarded-projections* nil *use-conflict-cuts* nil)`; `noguard` =
`*guarded-projections*` nil; `sep0` = `*separator-budget*` 0; `nocuts` = `*use-conflict-cuts*`
nil; `coord` = `*coordinate-mode*` `:factor-coupled`; `pos` = `:position`; `transport` = both
transport switches t; `depth3` = `*guarded-projections*` 3; `masks` = `*use-conflict-cuts*`
`:masks`.

### 5.1 Sample of 300 (LF250 every 4th, DreamCoder list every 4th, SyGuS every 3rd, 1D-ARC every 15th, X4 every 8th)

| config | sound | impostor | undetermined | unsolved | cells |
|---|---|---|---|---|---|
| head | 181 | 8 | 10 | 101 | 3,580,947,376 |
| work | 181 | 7 | 11 | 101 | 3,564,870,902 |
| off | 181 | 7 | 11 | 101 | 3,572,259,509 |
| noguard | 181 | 7 | 11 | 101 | 3,564,619,034 |
| sep0 | 181 | 7 | 11 | 101 | 3,563,581,732 |
| nocuts | 181 | 7 | 11 | 101 | 3,572,703,060 |
| coord | 182 | 8 | 11 | 99 | 3,553,496,728 |
| pos | 183 | 9 | 11 | 97 | 3,483,684,169 |
| transport | 183 | 7 | 11 | 99 | 3,495,275,999 |
| depth3 | 181 | 7 | 11 | 101 | 3,567,128,509 |
| masks | 181 | 7 | 11 | 101 | 3,564,024,231 |

- head vs work: one verdict moves (1D-ARC `1d-scale-dp-5`, impostor to underdetermined-with-a-fit,
  same program); it also moves with the cluster off, so it is not this cluster's doing.
- work vs off: 0 verdicts, 2 programs differ; cells 0.2% lower with the cluster on.
- work vs noguard: 0 verdicts, 0 programs; the guard route costs 0.007% of cells and wins nothing.
- work vs sep0: 0 verdicts, 1 program; `extend-chart` costs 0.04%.
- depth3: 0 verdicts, 1 program, +0.06% cells. masks: 0 verdicts, 0 programs, -0.02% cells.
- coord: 15 tasks won by `:coordinate`; 3 verdicts move: SyGuS `phone-4-long` and `phone-9`
  unsolved to sound, DreamCoder `ec152` sound to impostor.
- pos: 17 `:coordinate` wins; 5 verdicts move: the three above, LF250 `c017` unsolved to sound,
  1D-ARC `1d-recolor-cmp-20` unsolved to impostor.
- transport: 5 `:degree` wins, 0 `:order` wins; 2 verdicts move: LF250 `c169` and DreamCoder
  `ec068` unsolved to sound.

What the off-grid wins are. The programs are
`(tabulate (length x0) (lambda (v0) (if (< 45 (at x0 v0)) (at x0 v0) 46)))` (phone-4-long),
the same with a shift (phone-9), and
`(tabulate (length x0) (lambda (v0) (if (= 1 v0) 8 (at x0 v0))))` (c017). None is a pullback in
any interesting sense: they are pointwise maps with a conditional and the literals 45, 46 and 8.
Ordinary search has the constants {0, 1} (`terms.lisp:56`) plus at most one "dominant" constant
under hand-set thresholds (`extract-recurring-int-constants`, `task.lisp:348-365`, present at
HEAD), whereas `point-function` adds every observed reading and target value as a literal
(`coordinates.lisp:476-483`). So these gains are evidence about the constants policy, obtainable
without the route. The transport wins are `(length (where ... (= (at x0 v0) (+ 1 1))))` (ec068, a
count of a unary predicate) and "the element with exactly one larger element" (c169, a real use of
degree).

### 5.2 Full sets, attribution of the default-path machinery (1,215 tasks)

LF250 all 250, DreamCoder list all 217, SyGuS all 109, 1D-ARC every 3rd (300), X4 held-out half (339).

| config | sound | impostor | undetermined | unsolved | cells |
|---|---|---|---|---|---|
| work | 688 | 30 | 56 | 441 | 15,017,924,876 |
| off | 689 | 29 | 56 | 441 | 15,046,372,780 |
| noguard | 688 | 30 | 56 | 441 | 15,017,167,464 |

- work vs off: 3 verdicts move, all on X4 (one gain, two losses: `task-0320` becomes sound;
  `task-0097` sound to underdetermined; `task-1117` sound to impostor, because a cheaper
  `:tabulate` fit is now reached before the `:leaf` program); 7 other programs differ; cells
  0.19% lower with the cluster on. By set: X4 -2.1%, DreamCoder -0.15%, LF250, SyGuS and 1D-ARC
  within 0.01%.
- work vs noguard: 0 verdicts, 0 programs, 84 tasks differ in cells, total +0.005%. With the
  guard route off every one of the 1,215 programs is identical, so no answer on these sets depends
  on it, at the root or inside a subproblem. (The root `:winner` field never reads `:partition`
  either, but that field would not show a partition used inside a subproblem; the program
  comparison is the evidence.)
- LF250 `c047`, which `partial-search.md:78` cites as the positive example for partitions
  ("Two partition wins reduced a 50M miss to 771,313 cells"), is unsolved at 50M with the defaults.
  It is solved at 781,425 cells with `*guarded-projections*` 3, which is not the default. The
  agent's own table says the same thing (`partial-search.md`, "Scheduling can masquerade as a new
  capability": LF250 126 / 7 with one decision, 127 / 7 at depth three), and my LF250 default run
  gives exactly 126 sound / 7 impostor. On the
  LF250 half that contains it (125 tasks) depth 3 gives 63 sound against 62 and 1.5% fewer cells,
  all of it that one task.

### 5.3 X4 held-out half, each switch alone and HEAD (339 tasks, library in scope)

| config | sound | impostor | undetermined | unsolved | cells |
|---|---|---|---|---|---|
| head | 299 | 6 | 24 | 10 | 1,263,317,626 |
| work | 299 | 6 | 24 | 10 | 1,260,175,183 |
| off | 300 | 5 | 24 | 10 | 1,287,177,605 |
| noguard | 299 | 6 | 24 | 10 | 1,260,144,867 |
| sep0 | 299 | 6 | 24 | 10 | 1,257,657,227 |
| nocuts | 300 | 5 | 24 | 10 | 1,287,249,694 |

The whole difference between `work` and `off` is `*use-conflict-cuts*` (`nocuts` reproduces
`off`: same three verdict moves, same cells to 0.006%). The 2.1% is measured against the working
copy with the memo off, and that configuration is 1.9% dearer than HEAD; against HEAD the working
copy is 0.25% cheaper with two verdicts moved, one each way. `sep0` is 0.2% cheaper than `work`.

The agent's own X5 ablations agree (claimed, `docs/v2_reflective_search/results/replica/
{q4057,q5581,t4057,t5581}/h10/arms.tsv`, 480 fixed tasks at 5M, checked / wrong):

| learner | full | no-conflicts | no-degree | no-order |
|---|---|---|---|---|
| q4057 | 63 / 7 | 62 / 7 | 63 / 7 | 63 / 7 |
| q5581 | 83 / 5 | 83 / 5 | 83 / 5 | 83 / 5 |
| t4057 | 61 / 6 | 60 / 6 | 61 / 6 | 61 / 6 |
| t5581 | 81 / 4 | 81 / 4 | 81 / 4 | 81 / 4 |

Search cells differ by at most 0.27% between any two columns of a row. Removing order transport
or degree transport at service time changes no count in any of the four learners. Their one
positive result is at acquisition: "The two conditions with transport recovered all 61. The
others recovered 57" (`x5-releases.md:26`), on the catalog whose failures the routes were
written from.

### 5.4 1D-ARC with the grid routes on (every 3rd task, 300 tasks, 20M)

| config | sound | impostor | undetermined | unsolved | cells |
|---|---|---|---|---|---|
| work | 55 | 9 | 12 | 224 | 4,692,746,419 |
| coord | 55 | 9 | 12 | 224 | 4,695,588,171 |
| pos | 55 | 9 | 12 | 224 | 4,695,627,447 |

No verdict moves; `:coordinate` wins one task that was solved anyway. The position mode, whose
protocol names "rank one" among its targets, adds nothing on the public one-dimensional ARC set.

## 6. ARC-AGI-1

### 6.1 Split hygiene (source and measured bookkeeping)

- `gates/arc1.py:110-114`: the 400 public training files are sorted by the SHA-256 of the file name;
  `develop` is the first 200, `reserve` the last 200. The split does not depend on content or on
  any solver output.
- The learner sees only each task's `train` pairs (`arc1.py:52`); the `test` pairs are encoded in
  a second stage after every solve worker has exited (`arc1.py:54-56`, `125-131`); one answer per
  task; the manifest records the hash of every kernel file and the run aborts if code changes during
  a stage (`arc1.py:88-91, 119, 129-130`). `gates/arc1.lisp:12-13` binds `*library* nil`, `*solvers* nil`,
  `*use-problem-memo* :task`: no library, no hand solutions, no expert DSL.
- Measured from the agent's result directories: 88 ARC run manifests under
  `docs/v2_reflective_search/results/`, 70 on the development half and 18 on the reserve half. About
  25 distinct arms or variants were run on development before the freeze (cold, product, prefix,
  pullback, factor, factor-single, factor-direct, factor-scan, factor-wide, factor-fixed, factor-axis,
  factor-layered, factor-common, factor-aligned, factor-union, factor-local, factor-coupled, most with
  and without the rectangular contract, plus review variants rect1/2/7/8).
- The reserve half was first opened in `results/arc-confirm/` with 8 frozen conditions (plus 6
  recolour/transpose controls) and one predeclared choice, `factor-coupled-rect`. The 40 code hashes
  in the reserve manifest equal those of `versions/arcHoldout/SHA256SUMS`, and the development and
  reserve manifests carry identical code. I found no reserve run dated before the freeze.
  One unresolved oddity: `SHA256SUMS` has an mtime of 08:18 while the result files are dated
  05:41-05:51 on 13 December (probably a later copy).
- The reserve was then revisited (`results/position-arc/raw/wholeDomain-*`, 13 Dec 19:51, four runs)
  for the position modes. The agent labels this correctly: "The previous ARC reserve has been
  reported, and is no longer a blind split" (`protocol.md`, "When an index set itself must be
  learned"), "The second is a revisit of a known population" (`protocol.md`, "Frozen second draws
  and ARC revisit"). The position design used development diagnostics only (same sections).
- The ARC evaluation set (the other 400 tasks) was never read (claimed, `protocol.md`; I found no
  path to it in any gate script).

Verdict on hygiene: clean. The split, the staging and the freeze are done properly, and the revisit is
labelled as a revisit.

### 6.2 The result (claimed, from `results/arc-confirm/confirmation.tsv` and `development.tsv`)

Frozen build `arcHoldout`, 20M cells per task, one answer, sound / wrong / ambiguous of 200:

| arm | develop | reserve |
|---|---|---|
| cold | 9 / 3 / 4 | 5 / 1 / 1 |
| cold-rect | 9 / 3 / 4 | 6 / 1 / 0 |
| pullback-rect | 14 / 5 / 4 | 7 / 2 / 1 |
| factor-rect | 16 / 5 / 5 | 10 / 2 / 2 |
| factor-coupled | 16 / 5 / 8 | 8 / 3 / 7 |
| factor-coupled-rect (predeclared) | 18 / 5 / 6 | 12 / 3 / 3 |

Reading of the reserve column: +1 from declaring inputs rectangular (fewer false rivals at review),
+1 (and +1 wrong) from the pullback, +3 from a value function of readings, +2 (and +1 wrong) from
coupled readings. Sound doubles (6 to 12) and wrong triples (1 to 3). 182 of 200 reserve tasks get no fit at
all. The 12 are reflections, crops, two-block cell comparisons and the fractal 007bbfb7; winners:
`:coordinate` 9, `:tabulate` 3. Under recolouring and transposition of the same reserve tasks
(`results/arc-confirm/stability.tsv`) 9 tasks are sound in all three encodings. Cost: the
coordinate route itself spends 94M cells on the reserve half and 20.7M to 91.7M across variants on
development; the agent's conclusion is "That is a reason to keep it opt-in" (`grids.md`).

Position modes, reserve revisit (claimed, `position-results.md`): `position-rect` 13 / 4 against
`factor-coupled-rect` 12 / 3: one more right, one more wrong, on a population already seen. On the
agent's own synthetic no-oracle panels the position route lost 26 of the 43 solves the reference
had on the 228 position tasks.

### 6.3 General mechanism or grid-specific?

Source: the route is rank-generic and contains no colour or size constant, and ARC grids enter as
ordinary nested integer sequences. But it is specific to one program schema: an output that is a
rectangular array whose extents are arithmetic in the input extents, each cell computed from one or
two input cells at indices that are arithmetic in one output index per axis. That schema is "geometric
ARC" (flip, crop, scale, tile, overlay two blocks). It is implemented as host code with closed
grammars, not as library data, so nothing about grids is learned and nothing learned can be used
inside it. See section 5 for the measured effect outside 2-D grids.

## 7. CEGIS

### 7.1 Where it lives (source)

- Kernel: `validation.lisp:195-403` (209 lines; at least 79 cccc points by the listed functions),
  plus `reconsider-route` registration at `synth.lisp:4173`, plus `demand.lisp:421-521` for
  `:retain`. One kernel caller: `agenda.lisp:297`, with defaults only.
- Gate: `gates/cegis.lisp` (90 lines): panels of 61 catalog functions or 192 stream compositions,
  the first n given rows, a 64-row oracle, modes `direct` (no oracle), `single`, `sequential`,
  `counterexample`, `batch`, judging in a fresh kernel on two 200-row samples after all hypotheses are
  frozen. Clean.

What it is: a finite-teacher refinement loop. The "verifier" is a lookup in a caller-supplied table of
labelled rows. Each round restarts `solve-task` on the enlarged task; nothing of the previous search
survives except through `:reuse` or `:retain`. It is not counterexample-guided synthesis in the
solver-aided sense (no symbolic verifier, no counterexample generalization).

### 7.2 Results (claimed, `counterexamples.md`)

5M cells for all rounds together, checked / wrong:

| panel | given | no oracle | check once | sequential | separating |
|---|---|---|---|---|---|
| 61 catalog | 3 | 31 / 18 | 31 / 0 | 43 / 0 | 44 / 0 |
| 192 compositions | 3 | 5 / 57 | 5 / 1 | 10 / 1 | 15 / 1 |
| 192 compositions | 10 | 10 / 21 | 10 / 1 | 16 / 1 | 16 / 1 |

The agent's own reading is right: "The largest effect on errors comes from abstention." Checking a
candidate once against 64 extra rows removes 56 of 57 wrong answers; choosing the separating row over
the next row adds 5 solves at 3 given rows and none at 10. Options: `:reuse` helps by at most 0.53%
on the non-grid catalog; `:retain :traces` gives 823 / 23 against 820 / 24 of 1,184; the merged
teacher implementation "bought no change in decisions" on 1,536 sessions (`counterexamples.md`,
"What runs in the kernel").

### 7.3 Size and necessity

Necessary for the kernel caller: the loop itself with `:counterexample` (and `:single` as the
control): `refinement` struct, `refinement-witness`, `extend-refinement`, `review-refinement` without
the membership branch, `solve-with-counterexamples` without `reuse`/`retain`/`membership`: about 70
lines. Not necessary for any kernel caller: `:sequential` and `:batch` (controls of one experiment),
`:reuse` with `reconsider-route` and `current-hypothesis-p` (about 30 lines and one route),
`:retain` with the refutation book (about 100 lines in demand.lisp plus the meter), `:membership`
(about 35 lines). These are experiment arms kept in the kernel.

### Addendum to sections 6 and 7: my reruns on the present tree (measured)

ARC reserve half, present working copy (27 of the 40 hashed files differ from the frozen
`arcHoldout` build), 20M cells, 4 workers, outputs under
`/tmp/claude-1000/s/059147338321/scratchpad/agents/grids/arc/`:

| arm | sound | impostor | ambiguous-fit | unsolved | search cells | against the agent's run |
|---|---|---|---|---|---|---|
| cold-rect | 6 | 1 | 0 | 193 | 3,749,269,488 | same verdict and program on all 200 |
| factor-coupled-rect | 12 | 3 | 3 | 182 | 3,527,422,719 | same verdict and program on all 200; cells differ on 2 tasks by under 100 |
| position-rect | 13 | 4 | 5 | 178 | 3,451,905,502 | same counts as `position-results.md` |

So the 12 / 3 against 6 / 1 claim holds for the tree as it stands. Task by task, coupled against
cold: 7 tasks become sound, 1 sound task becomes ambiguous (`f25ffba3`), 2 become impostors, 2
ambiguous. Position against coupled: 1 more sound (`2bee17df`), 1 more impostor (`d5d6de2d`), 2 more
ambiguous.

CEGIS gate, present working copy, 3 given rows, 5M cells for all rounds, outputs under
`/tmp/claude-1000/s/059147338321/scratchpad/agents/grids/cegis/`; checked means right on both
200-row samples, wrong means failing either:

| panel | mode | checked | wrong | no answer | cells | rows bought |
|---|---|---|---|---|---|---|
| 61 catalog | direct (no oracle) | 31 | 18 | 12 | 11,986,018 | 0 |
| 61 catalog | single (check once) | 31 | 0 | 30 | 12,027,251 | 0 |
| 61 catalog | counterexample | 44 | 0 | 17 | 49,757,074 | 34 |
| 61 catalog | batch | 44 | 0 | 17 | 49,752,494 | 34 |
| 192 stream | direct | 5 | 57 | 130 | 345,522,531 | 0 |
| 192 stream | single | 5 | 1 | 186 | 345,531,822 | 0 |
| 192 stream | counterexample | 15 | 1 | 176 | 533,337,660 | 117 |
| 192 stream | batch | 15 | 1 | 176 | 533,337,660 | 117 |

These reproduce the agent's table exactly. Two things to read off: the error reduction (18 to 0,
57 to 1) is entirely the single check, which is verification, not search; and `:batch` is
indistinguishable from `:counterexample` on both panels (identical cells and rows on the stream).

## 8. Is anything learned and reused across tasks?

No (source). Everything in the four files is induction inside one `solve-task` call:

- Conflict pairs live in `problem-conflicts` and die with the search. `record.lisp:226-230` writes
  them (rows, the keys that exposed them, a use count), but the only readers take their *count*
  (`agenda.lisp:322`; `retries.lisp:24` as one feature of `*rank-retries*`, default nil).
- The coordinate, position, order and degree routes store nothing; their banks are private and
  local to one route step.
- The counterexample loop keeps rows inside one `refinement`; "Neither acceptance nor a successful
  program memo transfers" (docstring, `validation.lisp:366-367`).
- `*position-table*` is the one cross-request structure and no kernel or gate code constructs it
  (section 3.6).

So for this cluster the answer to "does the library learn structure as data and does general
machinery use it" is no on both halves: the structure (rectangular pullback, section statistics,
order by a relation, selection by degree, a guard with two charts) is written in Lisp, and the
machinery that uses it is specific to each structure.

## 9. Keep, simplify, park, cut

Keep (small, general, sound):

1. The conflict-pair memo in the dependency test: `conflict` struct, `split-pair-p`,
   `missed-pair`, `check-columns`, `address-conflict-p`, `conflicting-rows` (about 45 lines).
   It is the one piece here that is an instance of the motif in `docs/topological_synthesis.md`: a
   refutation kept as data and reused before work is done. Its measured value today is small (section
   5), so the case for it is what it enables, not what it saves. To make it the general thing:
   put the pair on the *space and target* (store.lisp, next to `group-rows`/`dependency`), so every
   route that tests a dependency consults it, not only the chart route and `try-one-pullback`; and
   give the record's pairs a reader, so reflection can learn which coordinates separate which
   conflicts across tasks. That reader is the missing "persistent structure" Tim describes.
2. The rectangular input contract (`task.lisp:26, 190-198`, `probe.lisp:67-83`, about 30 lines):
   a declared input domain for review probes. It should be expressed as an instance of the existing
   `domain` slot with a generator, not a second special slot.
3. The core of `solve-with-counterexamples` (`:counterexample` and `:single`, about 70 lines). It has
   a kernel caller and the measured benefit (abstention) is real.
4. Gate side, untouched: `gates/arc1.py`, `gates/arc1.lisp`, `gates/cegis.lisp`. They are clean
   instruments and cost the kernel nothing.
5. The tests that compare a pruning rule with naive enumeration (`tests/phase2.lisp:233-330`,
   `tests/discovery.lisp:686-707, 2460-2485`).

Keep the idea, replace the implementation:

6. Rank-k pullback. HEAD already has the one-dimensional case (`try-one-pullback`,
   `try-tabulate-maps`). The general form is: `explode` the output once per axis; the extent of
   each axis and the index into each input axis are ordinary integer subproblems on those position
   spaces; the cell value is an ordinary subproblem whose leaves are the readings. Done that way the
   library, vocabulary, wake and the existing chart route apply, and the 606 lines with 11 modes
   reduce to an extension of an existing route. What the current code has that this needs is one
   general thing the kernel lacks: a subproblem whose target is a *set of admissible values per row*
   (the inverse-image masks). That same generalization would absorb `find-split`'s guard search, the
   guarded chart's supports, positions' forced/free arms and transport's signed relations, which are
   four private copies of it today (section 4).

Park outside the kernel (an `experiments/` directory loaded by the gates that use it):

7. `coordinates.lisp` as it stands, with one mode (`:factor-coupled`); the ARC gate keeps working.
8. `transport.lisp`. Sorting by a key and selecting by a count are library entries the kernel should
   learn or be given as data (a `sort-by` definition and a degree coordinate through
   `eval-root-coords`), not two route schemas.
9. `guarded-chart-route` depth 1, default off, until it wins a task on a set not built for it.
10. `:reuse`, `:retain`, `:membership`, `:batch`, `:sequential` and `*position-table*`.

Cut:

11. `positions.lisp` and the gate-set (separators.lisp:570-635): 372 lines, a hand-written
    feature set for one family of ARC tasks, no blind evidence, and a loss on the agent's own panels.
12. The nested-partition machinery (separators.lisp:228-369, 440-459, and the nested branches of
    `conditional-chart`): about 162 lines for a claimed +1 task, never default.
13. The mask path (separators.lisp:22-74 and the mask branch of `map-chart-keys`): claimed 0.24%
    of cells on 918 searches, no verdict change.
14. `extend-chart`, unless a public task is found that needs it.
15. Ten of the eleven values of `*coordinate-mode*`.

Rough effect: of the four files' 1,795 kernel lines, about 100 would stay in the kernel (the
conflict memo and the chart-key loop that replaced HEAD's), about 1,050 would move to an experiments
directory (coordinates 606, transport 248, the depth-1 guard about 190), and about 600 would go
(positions 306, gate-set 66, nested partitions 162, masks 53, `extend-chart` 23). The contract and
the core counterexample loop are outside those four files.

## 10. Not verified, and what remains

- The agent's long-run figures (X5 replicas, the 918-search mask comparison, the synthetic position
  and value panels, the recolour/transpose stability table) are read from its files, not re-run.
- The ARC development-half numbers (18 / 5 against 9 / 3) were not re-run; only the reserve half.
- I did not run HEAD on the full public sets, only on the 300 sample and the X4 half, so the
  "against HEAD" statements rest on about 600 distinct tasks.
- The mtime oddity of `versions/arcHoldout/SHA256SUMS` (08:18 against results at 05:41-05:51).
- I found no bug in the pruning logic by reading and did not fuzz it beyond the kernel's own tests,
  which compare the rules with naive enumeration (the coordinator reports the suite passing; I did
  not run it).
- Experiments that would settle open points: (1) give ordinary element search the same
  observed-value literal pool, priced by its code length, and see whether the off-grid gains of the
  coordinate route remain without the route; (2) add a reader for the record's conflict pairs and
  test whether separating coordinates recur across tasks of a family; (3) express the rank-k
  pullback as subproblems on exploded position spaces with a set-valued target and compare on the
  ARC development half against `coordinates.lisp`.

## 11. Summary as delivered to the coordinator (mechanism table, findings, answers)

### Mechanisms

| Mechanism, where | Reached | Principle, soundness, constants | Data or host code | Origin | Evidence | Verdict |
|---|---|---|---|---|---|---|
| Conflict-pair memo. `separators.lisp:10-20, 79-109` | Default: chart route and `try-one-pullback` (`synth.lisp:2055, 2077`) | Two rows with unlike targets must be split by any sufficient key set. Sound and enforced: pairs live on the owning problem, targets are never mutated, a sub-support needs both endpoints. No constants | Host inference. The record writes the pairs (`record.lisp:226-230`); nothing reads more than their count | One lost solve in a grid run (claimed) | Measured: 3 of 1,215 verdicts move (+1, -2); X4 cells -2.1% against the memo off but -0.25% against HEAD; under 0.2% elsewhere | Keep but simplify (about 45 lines) |
| Mask intersection (`:masks`). `separators.lisp:22-74` | Opt-in | Same condition, bitwise | Host | ARC development diagnostic | Measured: no verdict or program change in 300; -0.02% cells | Cut |
| `extend-chart`. `separators.lisp:142-164` | Default fallback (`synth.lisp:3278`) | Bounded hitting set; sound, incomplete. Budget 64, pool of at least 3 | Host | A constructed four-coordinate family | Measured: no verdict change; costs 0.04-0.2% | Cut |
| Guarded chart `:partition`, depth 1. `separators.lisp:167-226, 371-569` | Default at 8 or more rows and two scalar leaves (`synth.lisp:4189-4196`) | Proposes `(if G A(k1) B(k2))`, re-checked by `offer`. Thresholds: 4 rows a side, 8 to fork, key values at most n/2, key cost 2, guard cost 3, the two keys must differ | Host; a second `find-split` with a private Boolean bank | 12 constructed tasks | Measured: switching it off changes no verdict and no program in 1,215 tasks | Park (default off) |
| Nested partitions. `separators.lisp:228-369, 440-459` | `*guarded-projections*` of 2 or more | Ordering heuristics; price 7 x keys | Host | Constructed decision-tree panels | Measured: LF250 `c047` solved at 781K cells (unsolved at 50M by default); no other verdict in about 360 tasks. Claimed: 154 of 192 constructed tasks | Cut |
| Rectangular pullback `:coordinate`. `coordinates.lisp` | `*coordinate-mode*`, 11 values, bound only by gates and tests | Output extents, per-axis index maps, a value from one or two readings. Mask and prefix cuts are exact inside a closed grammar and checked against enumeration. Sizes 1, 3, 5; quarter budget | Host; private banks over `(+ - * / mod)` exclude the library | ARC development half, about 25 variants | Measured: ARC reserve 12 sound / 3 wrong against 6 / 1; public sample +2 solved, 1 sound turned impostor; 1D-ARC no change in 300 | Park outside kernel, one mode |
| Position sets. `positions.lisp`; `separators.lisp:570-635` | `:position*` modes | Five fixed section statistics, two arms, up to two tests. A hypothesis language, no theorem | Host feature set | ARC development diagnostics | Measured: reserve 13 / 4 (a revisit, not blind); 1D-ARC no change. Claimed: loses 26 of 43 on its own panels | Cut |
| Order transport. `transport.lisp:10-99` | Opt-in | Stable occurrence pairing, then a learned order relation. Caps: 300,000 cells, sum of squared lengths 4,096 | Host schema | X5 catalog failures (agent's words) | Measured: 0 wins in 300. Claimed ablation: no change in four learners | Park; belongs in the library |
| Degree transport. `transport.lisp:107-248` | Opt-in | Select or count by degree in a learned relation. Predicate sizes 7, 5, 3, 3 | Host schema | Same | Measured: +2 solved in 300. Claimed ablation: no change | Park |
| Rectangle contract. `task.lisp:26, 190-198`; `probe.lisp:67-83` | Declared by the caller | Review probes are drawn as rectangles | Declaration | False ambiguity on ARC | Claimed: +1 to +4 reserve solves | Keep; fold into `domain` |
| Counterexample loop. `validation.lisp:195-403` | Kernel caller `agenda.lisp:297`, defaults only | Finite-teacher loop; restarts `solve-task` each round | Host | Tim's request | Measured: 5 checked / 57 wrong, then 5 / 1, then 15 / 1 on 192 compositions | Keep the core (about 70 lines); park the options |
| `*position-table*`. `uniform.lisp:78-118` | Built only by tests and doc scripts | Naturality of parametric operators | The one cross-task memo | Transition-table experiment | None in the kernel | Park |

### Findings

1. **No bug or unsound pruning argument found (source).** All four files are proposers; `offer` re-checks every term. The tests compare the cuts with naive enumeration (`tests/phase2.lisp:233-330`, `tests/discovery.lisp:686-707`).
2. **Four fifths of the cluster is experiment code in the kernel (source).** About 1,440 of 1,795 lines are reachable only through switches bound in gates, tests and doc scripts. Ablation arms stayed as modes: 11 coordinate modes, three conflict-cut modes, four loop modes plus `:reuse`, three `:retain` levels and `:membership`.
3. **The default-path additions buy almost nothing (measured).** Over 1,215 tasks they move three verdicts (net one solve lost) and save 0.19% of cells; the guard route changes no program at all. The 2.1% X4 saving is against the working copy with the memo off, which is itself 1.9% dearer than HEAD.
4. **The agent's figures reproduce (measured).** ARC reserve task for task, the CEGIS table exactly, LF250 at 126 sound / 7 wrong, `c047` at depth 3. I found no overstated claim in this cluster's reports; they say themselves "keep it opt-in" (`grids.md`) and "no claim to have implemented general conflict analysis" (`partial-search.md:22`). The problem is architectural, not one of honesty.
5. **The coordinate route's off-grid wins are a constants effect (measured, source).** The winning programs are pointwise maps with an `if` and the literals 45, 46 and 8. `point-function` adds every observed value as a literal (`coordinates.lisp:476-483`); ordinary search has {0, 1} plus at most one constant (`task.lisp:348-365`).
6. **Tailoring (source, claimed).** Each file is a hand-written induction procedure for one program schema, not learned data run by general machinery. Transport was written from catalog failures by the agent's own account (`protocol.md:18`, `compounding.md:21`), positions from ARC development diagnostics; the panels that support them were generated for them.
7. **Accommodating tests (source).** `tests/observations.lisp:121, 156` accept `:solved` or `:underdetermined`. The routes are demonstrated on tasks built for them (`tests/phase2.lisp:258, 336, 370`; `tests/discovery.lisp:334, 515`).
8. **Four private copies of one search (source).** Each file looks for a column true on forced rows, false on others and free elsewhere (`inverse-images`, `disjoint-arms`, `map-gate-covers`, `signed-relations`). The kernel has no problem whose target is a set of admissible values per row.

### Answers

**(a) Claims.** The conflict condition is a sound functional-dependency witness and the code enforces its scope. The pullback cuts are exact within their grammar. Guarded charts, positions and both transport routes are hypothesis languages with evidence thresholds, not theorems. Constants are in the table; the chart support thresholds 24, 2x, 3x, 4, 16 (`synth.lisp:3084-3093`) are HEAD's, not the agent's.

**(b) Default path.** Only the conflict memo, `extend-chart` and the depth-1 guard run in `solve-task`. Against HEAD on about 600 tasks: three verdicts move (one solve gained, one lost, one impostor withheld) and cells are within 0.5%.

**(c) Reuse.** The conflict memo is integrated into the existing chart route and reuses `group-rows`. The guard is a second `find-split`. `coordinates.lisp` reimplements the one-dimensional pullback HEAD already has, with private banks instead of subproblems. `positions.lisp` hard-codes what `eval-root-coords` does with learned library coordinates. Nothing calls `wl-refine` or `find-space-map`. Coordinates are rank-generic with no colour constants, but the schema is geometric ARC.

**(d) ARC.** Hygiene is clean (source): split by SHA-256 of the file name, learner sees `train` pairs only, checker runs after all solvers exit, one answer, code hashed. About 25 variants were iterated on the development half; one arm was predeclared; the reserve was opened once, then revisited for positions and labelled as a revisit. I re-ran the reserve on the present tree: 12 / 3 against 6 / 1, identical verdicts and programs on all 200 tasks. 182 of 200 get no fit.

**(e) CEGIS.** Kernel: 209 lines plus about 100 in `demand.lisp` for `:retain`; gate: 90 lines. It is a lookup in a caller-supplied table of labelled rows, not a verifier. I reproduced the agent's table exactly. The error reduction (57 to 1) is the single check; separating rows add 10 solves at three given rows. `:batch` gave identical cells and rows to `:counterexample`. `:retain` and `:membership` have no caller outside tests and doc scripts.

**(f) Across tasks.** Nothing is learned or reused across tasks. `*position-table*` memoizes the index selection of a library operator proved parametric; no kernel or gate code builds one.

**(g) Keepers.** In the kernel: the conflict memo, moved to the store so every dependency test consults it, with a reader for the recorded pairs; the rectangle contract as a `domain` generator; the core loop. Outside the kernel: `coordinates.lisp` (one mode), `transport.lisp`, the depth-1 guard, the loop options. Cut: `positions.lisp`, the gate-set, nested partitions, masks, `extend-chart`. Of the four files, about 100 lines stay, 1,050 move and 600 go.

