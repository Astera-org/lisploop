# Audit: separators, coordinates, positions, transport; ARC-AGI-1 and CEGIS

Labels: **measured** (I ran it), **source** (I read the code), **claimed** (the agent's documents or result files). Code paths are relative to `/home/tlh24/lisploop/v2/`, agent reports to `/home/tlh24/lisploop/docs/v2_reflective_search/`. Full notes: `/tmp/claude-1000/s/059147338321/scratchpad/agents/grids/report.md`.

## 1. Scope

- **Read in full:** `v2/separators.lisp`, `coordinates.lisp`, `positions.lisp`, `transport.lisp` (1,795 lines), `validation.lisp:195-403`, the call sites in `synth.lisp`, the contract code in `task.lisp` and `probe.lisp`, `uniform.lisp:78-118`, `gates/arc1.py`, `gates/arc1.lisp`, `gates/cegis.lisp`, and the tests that use them.
- **Skimmed:** the agent's `grids.md`, `position-results.md`, `partial-search.md`, `counterexamples.md`, parts of `protocol.md`, and its ARC and X5 result tables. Planning docs: `topological_synthesis.md` §2-3, 5, 6; `plan_v2c.md` §5.9, 6.2.
- **Ran on the frozen copies:**
  - a 300-task public sample under 11 configurations (HEAD, default, four switch-offs, five opt-ins);
  - 1,215 tasks (all of LF250, DreamCoder list and SyGuS, a third of 1D-ARC, the X4 held-out half) under default, cluster off and guard off;
  - the X4 half per switch and at HEAD;
  - the ARC reserve half for three arms;
  - the CEGIS gate on both panels in four modes.

## 2. Mechanisms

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

## 3. Findings

1. **No bug or unsound pruning argument found (source).** All four files are proposers; `offer` re-checks every term. The tests compare the cuts with naive enumeration (`tests/phase2.lisp:233-330`, `tests/discovery.lisp:686-707`).
2. **Four fifths of the cluster is experiment code in the kernel (source).** About 1,440 of 1,795 lines are reachable only through switches bound in gates, tests and doc scripts. Ablation arms stayed as modes: 11 coordinate modes, three conflict-cut modes, four loop modes plus `:reuse`, three `:retain` levels and `:membership`.
3. **The default-path additions buy almost nothing (measured).** Over 1,215 tasks they move three verdicts (net one solve lost) and save 0.19% of cells; the guard route changes no program at all. The 2.1% X4 saving is against the working copy with the memo off, which is itself 1.9% dearer than HEAD.
4. **The agent's figures reproduce (measured).** ARC reserve task for task, the CEGIS table exactly, LF250 at 126 sound / 7 wrong, `c047` at depth 3. I found no overstated claim in this cluster's reports; they say themselves "keep it opt-in" (`grids.md`) and "no claim to have implemented general conflict analysis" (`partial-search.md:22`). The problem is architectural, not one of honesty.
5. **The coordinate route's off-grid wins are a constants effect (measured, source).** The winning programs are pointwise maps with an `if` and the literals 45, 46 and 8. `point-function` adds every observed value as a literal (`coordinates.lisp:476-483`); ordinary search has {0, 1} plus at most one constant (`task.lisp:348-365`).
6. **Tailoring (source, claimed).** Each file is a hand-written induction procedure for one program schema, not learned data run by general machinery. Transport was written from catalog failures by the agent's own account (`protocol.md:18`, `compounding.md:21`), positions from ARC development diagnostics; the panels that support them were generated for them.
7. **Accommodating tests (source).** `tests/observations.lisp:121, 156` accept `:solved` or `:underdetermined`. The routes are demonstrated on tasks built for them (`tests/phase2.lisp:258, 336, 370`; `tests/discovery.lisp:334, 515`).
8. **Four private copies of one search (source).** Each file looks for a column true on forced rows, false on others and free elsewhere (`inverse-images`, `disjoint-arms`, `map-gate-covers`, `signed-relations`). The kernel has no problem whose target is a set of admissible values per row.

## 4. Answers

**(a) Claims.** The conflict condition is a sound functional-dependency witness and the code enforces its scope. The pullback cuts are exact within their grammar. Guarded charts, positions and both transport routes are hypothesis languages with evidence thresholds, not theorems. Constants are in the table; the chart support thresholds 24, 2x, 3x, 4, 16 (`synth.lisp:3084-3093`) are HEAD's, not the agent's.

**(b) Default path.** Only the conflict memo, `extend-chart` and the depth-1 guard run in `solve-task`. Against HEAD on about 600 tasks: three verdicts move (one solve gained, one lost, one impostor withheld) and cells are within 0.5%.

**(c) Reuse.** The conflict memo is integrated into the existing chart route and reuses `group-rows`. The guard is a second `find-split`. `coordinates.lisp` reimplements the one-dimensional pullback HEAD already has, with private banks instead of subproblems. `positions.lisp` hard-codes what `eval-root-coords` does with learned library coordinates. Nothing calls `wl-refine` or `find-space-map`. Coordinates are rank-generic with no colour constants, but the schema is geometric ARC.

**(d) ARC.** Hygiene is clean (source): split by SHA-256 of the file name, learner sees `train` pairs only, checker runs after all solvers exit, one answer, code hashed. About 25 variants were iterated on the development half; one arm was predeclared; the reserve was opened once, then revisited for positions and labelled as a revisit. I re-ran the reserve on the present tree: 12 / 3 against 6 / 1, identical verdicts and programs on all 200 tasks. 182 of 200 get no fit.

**(e) CEGIS.** Kernel: 209 lines plus about 100 in `demand.lisp` for `:retain`; gate: 90 lines. It is a lookup in a caller-supplied table of labelled rows, not a verifier. I reproduced the agent's table exactly. The error reduction (57 to 1) is the single check; separating rows add 10 solves at three given rows. `:batch` gave identical cells and rows to `:counterexample`. `:retain` and `:membership` have no caller outside tests and doc scripts.

**(f) Across tasks.** Nothing is learned or reused across tasks. `*position-table*` memoizes the index selection of a library operator proved parametric; no kernel or gate code builds one.

**(g) Keepers.** In the kernel: the conflict memo, moved to the store so every dependency test consults it, with a reader for the recorded pairs; the rectangle contract as a `domain` generator; the core loop. Outside the kernel: `coordinates.lisp` (one mode), `transport.lisp`, the depth-1 guard, the loop options. Cut: `positions.lisp`, the gate-set, nested partitions, masks, `extend-chart`. Of the four files, about 100 lines stay, 1,050 move and 600 go.

## 5. Remaining and not verified

- **Not re-run:** the agent's X5 replicas, the 918-search mask comparison, the synthetic position panels, the recolour/transpose table, and the ARC development half. HEAD was run on about 600 tasks, not on the full public sets.
- **Unresolved:** `versions/arcHoldout/SHA256SUMS` is dated 08:18, after results dated 05:41-05:51.
- **Experiments that would settle open points:**
  1. Give ordinary element search the observed-value literal pool, priced by code length, and see whether the coordinate route's off-grid gains survive without the route.
  2. Add a reader for the recorded conflict pairs and test whether separating coordinates recur across a task family.
  3. Express the rank-k pullback as subproblems on exploded position spaces with a set-valued target, and compare with `coordinates.lisp` on the ARC development half.
