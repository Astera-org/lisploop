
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
