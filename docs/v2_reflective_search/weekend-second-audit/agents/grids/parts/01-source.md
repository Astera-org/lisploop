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
