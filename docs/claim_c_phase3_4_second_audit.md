# Second audit of claim (c): Phase 3 and the start of Phase 4 (X9)

*Written 10 December 2026 against commit `24729e0` on `hof`, whose kernel files are those of
`6bf59ba`. It answers the six questions that `claim_c_phase3_4_audit.md` answers and was made
independently of it: I read the kernel and the suites, re-ran both gate scripts, and then ran 41
arms, 319 runs, as overlays on a snapshot of that commit. Nothing in `v2/` was changed by this
audit. While it was being measured, another session was editing nine tracked files to apply the
first audit's D1 and D2. Everything here is about the commit except §9.1, which measures two
frozen copies of those edits. A claim is marked [measured] when it is a number from a run kept
in `claim_c_phase3_4_second_audit/out/`, [read] when it comes from the code, and [proposal] when
it is mine. "The first audit" means `claim_c_phase3_4_audit.md`; §9 says where the two agree and
where they differ. Work is counted in cells, so every figure is deterministic.*

## Verdicts

| Question | Answer | Where |
|:--|:--|:--|
| Is it mathematically sound? | The parts that decide verdicts are. `find-space-map` returns only verified maps, the strict rule for conditionals removes 18 impostors on four sets, and no recorded figure rests on a defect. Five contracts are broken: the 1-WL signature is not a complete invariant, the residual rule reports a program that fails a given row as solved, four routes offer a candidate under a size it does not have, the route policy counts cost twice, and projected problems escape the strict rule. The remedy proposed for the last costs 35 sound tasks on three public floors as written; one condition of it, with no new number, removes the two impostors and loses nothing that fits its family. | §2 |
| Is it as elegant and streamlined as it could be? | No. The kernel grew by 1,147 points against a budget of 230 to 265. Each of the four Phase 2 mechanisms carries the suite written with it and gains no verdict on the nine other sets; on the one set that predates them, the symmetry panel, endomaps carry 13 tasks and clique cuts 2. 143 points (colour refinement, map search, analogies) have no caller in the search. The 40 points of the learned route policy are matched by a constant. | §3, §4.2 |
| Is it consistent with the planning and audit trail? | In method, mostly. In gates, no: five gates of the plan are recorded as passed and are not met, the plan's own 1D-ARC arm was never run, three steps of `claim_c_audit.md` were skipped, and two READMEs describe an earlier kernel. | §6 |
| Is there task knowledge smuggling? | Not by name in the kernel. By construction, yes, in four places: the Phase 4 AMO result is two hand-written Sudoku rules on boards with those patterns planted; the route policy can only learn what a hand-written list already says; `where-index-route` carries the chart generator's conventions; and the chart suite's first stage has the landmarks as its answers. A fifth is forming in the working tree: row thresholds in `offer` that are being moved until 1D-ARC's impostor count comes out. | §7, §9.1 |
| Are insights from the literature missing? | Six that bear on decisions now open: order by probability over cost, utility accounting per stored item, what a 1-WL colour can and cannot license, symmetry as lifted nogoods, witness functions for the pull-back, and the choice of graphs that test refinement. | §8 |
| What should the directives be? | Twelve, in §10. In short: stop adding X9 code and move what has no caller out of the kernel; pose the coordinate of a pull-back as a wanted column, which the census of §5.4 says is determined on 139 unsolved 1D-ARC tasks; replace the learned route policy by its constant; score reflection by held-out family and without replay; give every mechanism a utility account; and test the multi-step store of `wake_plus.lisp` next, the one gain here that is not a constant, a replay or a hand rule, once its clock is explained. | §10 |

## 1. What was reproduced

- The Phase 4 gate script exits 0: 110 tests, 42,270 checks, no failure; 3,323 points; gate X9
  passes its three clauses; the Phase 4 suite gives the recorded cell counts exactly [measured].
- The Phase 3 sections give the recorded figures on X4's floor, library-61, the chart, skeleton
  and dead-end suites, SyGuS, DreamCoder and LF250 [measured]. Two figures of the Phase 3 README
  are not what `HEAD` gives. Reflected 1D-ARC within family is 141 sound and 30 impostors, where the
  README says 139 and 28; reflected X4 is 300 sound in 1,506 million cells, where it says 301 in
  1,571 million. The README describes `b1c6a5c`, before the clean-up commit.
- `docs/multistep_reach/wake_plus.lisp`, merged from `main`, was measured there on another
  kernel. On this one it gives 305 sound and 4 impostors of 339 X4 tasks in 1,128 million cells
  and 43 million label reads, against 297 and 4 in 1,681 million cells for the default and 299
  and 3 in 1,594 million for arm 6 [measured: `out/G_wake/`]. With reads counted, as its README
  counts them, the README's 304 at 0.690 of the default becomes 305 at 0.696. The clock says
  something else: the three runs took 197, 140 and 609 seconds of worker time, on a machine busy
  with other runs.

## 2. Mathematical soundness

### 2.1 What holds

- **Map search** [read]. `find-space-map` compares the initial keys and their counts before any
  refinement, compares keys and counts after every round, individualises exhaustively, and passes
  every candidate through `verify-space-map`. It answers `:not-isomorphic` only when no cutoff
  was hit. A returned map is a proof; a negative answer is a proof.
- **Selection as an order constraint** [read]. `kept-positions` is now `order-fiber` with the
  leftmost alignment. The hand-written aligner is gone and its job is done by propagation, which
  is what gate X9 asked for.
- **The strict rule for conditionals** [measured]. With `*strict-conditionals-only*` off the
  floor has 10 impostors on LF250 where it has 6, 12 on DreamCoder where it has 7, 32 on 1D-ARC
  where it has 26, and 4 on library-61 where it has 1. The rule costs 4 sound tasks on 1D-ARC and
  gains 2 on library-61. It is the one switch of Phases 1 and 2 that changes verdicts on sets it
  was not written with, and it changes them the right way.

### 2.2 Five broken contracts

**S1. The signature of `wl-refine` is not a complete invariant** [measured, new]. Three nodes,
edges $1 \to 0$, $2 \to 0$, $2 \to 1$. With attributes (0, 0, 1) and with attributes (0, 1, 1), `wl-refine` returns
the same signature, `(3 ((0) (1)) ((0 nil) (1 (0)) (2 (0 1))) (1 1 1))`. The two graphs are not
isomorphic and `find-space-map` says so, because it compares the counts of the initial keys and
the signature leaves them out. Anything that uses a signature as an identity inherits this. The
Phase 4 harness does: `verify-motif-instance-by-wl` is `(gethash sig motif-table)`. Even a
complete signature would not help, for the reason in §8.3: equal 1-WL colours mean that two graphs
have the same universal cover, which is weaker than being the same pattern.

**S2. A program that fails a given row can be reported as solved** [measured]. On a noiseless
task of 32 rows, `(if (= a b) (* a a) (+ a b))` drawn with seed 11, the default returns `(+ a b)`
with status `:solved`. It fits 31 of the 32 given rows. With `*residual-mdl*` off the kernel
returns a conditional that fits all 32. On 200 fresh rows the two score 185 and 184, so here the
rule does no harm to the score, and with one truly noisy row it does good: `(+ a b)` and 200 of
200, where the exact fit gets 187. The defect is the contract. "Solved" has meant "fits every
given row" since X1, every gate reads it that way, and the first audit shows a case where the
score does suffer (145 of 200).
How far it reaches [measured]: the rule needs 16 rows at the root, so no public task can meet it.
An overlay that logs every `:solved` outcome whose program fails a given row logs the case above
and logged nothing in 93 reflected runs over nine arms and 4 floor runs. Turning the rule off
changes no verdict on the nine sets. So the rule and its defect are both idle on everything
recorded outside Phase 1's own suite.

**S3. Four routes offer a candidate under a size it does not have** [read, measured]. The
first audit found one, the dual chart's `:size (as-cost 1)`. There are four: the dual chart, the
tabulate pull-back (`:prior 0.5`), the endomap (`:prior 0.25`), and the clique route
(`:size fit-s`). A held term is confirmed for as long again as it took to find, and a small
claimed size ends that early, so each of these is a statement that the candidate needs no
confirmation, written as a statement about its size. `honest_size.diff` removes the four.
Result: every verdict is the same on the five Phase 2 suites, and the cells
are 2.47 times as many on factor-concat, 2.42 times on factor-zipadd, 1.25 times on the
spectral suite, and 1.02 times on the symmetry panel. On the nine floor sets every verdict is the
same too, for 2.9% more cells on X4 and at most 0.2% more on the others.
So the shortcuts buy cells and no verdict, and they buy them on the suites built with the routes.
Smallest-first is the kernel's one guarantee about what it returns (`plan_v2c.md` §7.2), and
these four sites are outside it.

**S4. The route policy counts cost twice, and its docstring names a column it does not read**
[read]. `deferred-route-multiplier` multiplies `calib`, which is cells spent over cells
predicted, by `yield-m`, which is cells spent per win over the best route's cells per win. A
route that is dear and never wins is penalised for being dear twice. The quantity that orders
attempts optimally is one ratio, probability of success over cost (§8.1). The docstring says the
step's own cells are read; the code reads `spent`, which includes the children. For a route
whose cost is its children's, `spent` is the right column, so I would correct the docstring and
not the code, which is the opposite of the first audit's reading. None of this matters while §4.2
stands: the policy as a whole is matched by a constant.

**S5. Projected problems escape the strict rule** [read, measured]. In `offer` the strict rule
applies only when `(not (problem-projected p))`, and its row threshold reads the problem's own
rows, which on an exploded problem are positions. This is the first audit's M1 and the mechanism
is as it says, though the code it quotes is not the code at `HEAD`. Its remedy, D1.1, changes
both things at once: no exemption, and the root's rows for an unprojected problem. Four overlays
take it apart [measured: `out/F_m1fix.txt`, `out/e6_family.txt`]:

| Run | `HEAD` | D1.1 as written | Root rows only | Exemption dropped only | Exempt only from 16 root rows [proposal] |
|:--|:--|:--|:--|:--|:--|
| 1D-ARC, reflected within family | 141 / 30 / 110 | 122 / 24 / 101 | 131 / 26 / 101 | 132 / 28 / 110 | 132 / 28 / 110 |
| 1D-ARC, reflected, families held out | 139 / 30 / 110 | not run | not run | 132 / 28 / 110 | 132 / 28 / 110 |
| 1D-ARC, floor | 129 / 26 / 107 | 122 / 24 / 102 | 122 / 24 / 102 | 129 / 26 / 107 | 129 / 26 / 107 |
| LF250, floor | 118 / 6 | 101 / 5 | 102 / 5 | 118 / 6 | 118 / 6 |
| DreamCoder lists, floor | 168 / 7 | 157 / 7, +32% cells | 159 / 7, +28% | 168 / 7, +0.6% | 168 / 7, +0.6% |
| Chart suite, reflected | 85 | 80 | not run | 80 | 85 |
| The other six floors and eight reflected arms | | X4 and the skeleton suite unchanged; the rest not run | not run | unchanged | unchanged |

Sound / impostors, and on 1D-ARC the sound programs that fit their family (§4.5).

- **The two halves do different things.** Reading the root's rows on an unprojected problem is
  what costs: 16 sound tasks on LF250's floor and 9 on DreamCoder's for one impostor, and on
  1D-ARC five programs that fit their family. A conditional over exploded positions is how many
  list tasks are solved, and the positions are evidence for it. D1.1 as written meets its gate,
  28 impostors or fewer on 1D-ARC, and that gate cannot see this cost.
- **Dropping the exemption does what was wanted.** On reflected 1D-ARC it removes 2 impostors and
  9 sound tasks, and the 9 are the programs of §4.5 that pass one held-out row and fit an eighth
  of their family or less: the eight on `1d-move-2p-dp` and one on `1d-scale-dp`. Every program
  that fits its family is kept. No verdict moves on the nine floors or on the eight reflected
  arms of the other sets. The one loss is on the chart suite, where five correct programs of the
  hollow family are refused: there the quotient has few groups and the task has 32 rows.
- **The proposal keeps those five.** A projected problem stays exempt when the root has 16 rows
  or more, which is the bound `HEAD` already applies to an unprojected problem's own rows, so no
  number is added (`ov/m1_projected_root.lisp`, a change of one condition). I wrote it after
  seeing those five, so the chart suite is no test of it; the other nineteen runs are. On the
  twenty runs the only verdicts that change are reflected 1D-ARC's: 132 sound, 28 impostors, 110 fitting their
  family, within family and with families held out. That is also exactly what the constant of
  §4.2 gives on 1D-ARC with no record. What reflection within family added there beyond the
  constant was conditionals accepted on three rows without the evidence the strict rule asks.

A sixth, small [read]: `canonical-cell<` puts symbols and strings under one tag and compares them
by name, so a symbol and a string of the same name are neither less than the other. Two such
keys can sort differently in two spaces. No cell in any suite mixes the two.

## 3. What each mechanism buys

The plan allowed 230 to 265 points for Phases 1 to 4. The kernel went from 2,176 to 3,323. By
mechanism [measured: `out/cccc_by_mechanism.txt`; the groups sum to 1,146, the rest is rounding]:

| Mechanism | Points | Switched off, on the nine sets (X4, library-61, LF250, DreamCoder, SyGuS, 1D-ARC, and the three Phase 3 suites at the floor) | Switched off, elsewhere |
|:--|--:|:--|:--|
| Clique route and quotient solvers | 158 | No sound task lost. X4 gains one and loses an impostor, for 1.3% more cells. | factor-zipadd 75 to 7, factor-concat 79 to 0; symmetry panel 165 to 163 |
| Reflection: readings (3A, write side) | 156 | §4 | |
| Chart route and the reading of stored readings | 149 | Levels 3 and 4 off: nothing changes, to 0.1% of cells. | serial suite 75 to 43 |
| Reflection: skeletons (3C), both sides | 127 | §4 | |
| Colour refinement and map search | 98 | No caller in the search. | gate X9, the Phase 4 harness |
| Tabulate pull-backs and endomaps | 93 | No verdict changes. Library-61 costs 7.3% *fewer* cells with them off. | symmetry panel 165 to 152; spectral suite 64 to 62 |
| Residual rule, two-mode correction bits, fit sizes | 67 | Nothing changes. | Phase 1's noise suite (not re-run) |
| Dual charts | 63 | Nothing changes, to 0.0% of cells. | spectral suite 64 to 30 |
| Record columns | 52 | | read by reflection |
| Operator analogies | 45 | No caller in the search. | gate X9, clause 2 |
| Route policy (3B), both sides | 40 | §4.2: a constant does the same | |
| `where-index-route` | 34 | SyGuS loses 2 sound tasks (36 to 34). The other eight keep their verdicts within 1.2% of cells. | chart suite: stage 1 is 0 of 40 without it and the suite is at its floor of 5 |
| Fibres and supported determinization | 30 | | replaces the old aligner |
| Route wiring and the rest | 34 | | |

With all four Phase 2 switches off together the nine floors read: X4 298 sound and 3 impostors
(one better on each count) for 1.1% more cells; library-61 the same verdicts for 7.3% fewer cells;
the other seven the same verdicts within 0.8% [measured: `out/A_switches.txt`]. The last column
is from the Phase 2 suites and the symmetry panel run with one switch off at a time [measured:
`out/P2_parts.txt`]; with everything on they give 75 and 2 impostors, 79, 75, 64, and 165 and 3.

Three things follow.

1. **Phase 2 is four mechanisms and four suites, nearly one to one.** Clique cuts carry the two
   factor suites; dual charts carry the spectral suite; chart levels 3 and 4 carry the serial
   suite. Each of the three does nothing on any other suite. The symmetry panel is the one set
   here that existed before the mechanisms (it is from the symmetry audit of 4 December), and on
   it endomaps carry 13 of the 15 tasks Phase 2 gained and clique cuts the other 2. The suites
   pose real structure and the mechanisms do solve them. But a suite written with its mechanism,
   by the same hand, in the same phase, shows that the mechanism was built correctly and cannot
   show that it was worth building. Dual charts and chart levels 3 and 4 have no confirmation
   from outside. Clique cuts have 2 tasks on the panel, against a sound task lost and an impostor
   gained on X4. Endomaps are confirmed. This is the shape of "a tailored fix" that the testing
   rules were meant to exclude, reached honestly, one general-looking route at a time.
2. **143 points of Phase 4A are in the kernel ahead of any use.** The plan budgeted about 25
   for refinement and said to land it in `store.lisp` only when a closed loop paid three times
   over. It landed first.
3. **`reflect.lisp` holds two tree walkers and a probe canonicaliser** where
   `claim_c_audit.md` §4 asked for one unnested term space read with `group-rows`. I agree with
   the first audit's D3 on this and have nothing to add but the count: 229 points on the write
   side of 3A and 3C.

## 4. Reflection: what is learned, and what of it transfers

### 4.1 By component

Each arm loads the full snapshot and keeps one part of it. Cells are against the floor of the
same set [measured: `out/B_parts.txt`].

| Kept from the snapshot | 1D-ARC | LF250 | DreamCoder | SyGuS | library-61 | Charts | Skeletons | Dead ends | X4 |
|:--|:--|:--|:--|:--|:--|:--|:--|:--|:--|
| Floor | 129 / 26 | 118 / 6 | 168 / 7 | 36 / 1 | 52 / 1 | 5 | 46 | 79 | 297 / 4 |
| Everything | 141 / 30, -5.9 | 123 / 7, -3.5 | 169 / 7, -13.7 | 36 / 1, -2.2 | 53 / 1, -36.2 | 85, -42.7 | 79, -47.8 | 79, -50.8 | 300 / 4, -10.9 |
| Landmarks | 129 / 26, 0.0 | 118 / 6, +1.6 | 168 / 7, -0.4 | 36 / 1, +2.0 | 52 / 1, +0.5 | 84, -26.0 | 46, +0.3 | 79, -24.5 | |
| Readings at paths | 135 / 27, -4.1 | 119 / 6, 0.0 | 168 / 7, +0.5 | 36 / 1, -0.1 | 52 / 1, -1.0 | 5, 0.0 | 48, -3.3 | 79, -22.6 | |
| Both of those | 135 / 27, -4.1 | 118 / 6, +1.6 | 168 / 7, -0.1 | 36 / 1, +1.7 | 52 / 1, -0.4 | 84, -26.0 | 48, -1.4 | 79, -44.5 | |
| Skeletons | 129 / 26, 0.0 | 118 / 6, +0.1 | 168 / 7, 0.0 | 36 / 1, 0.0 | 53 / 1, -28.6 | 5, 0.0 | 76, -37.2 | 79, 0.0 | |
| Policy | 132 / 28, -3.7 | 122 / 7, -3.0 | 169 / 7, -14.1 | 36 / 1, -2.1 | 53 / 1, -15.6 | 5, -0.1 | 47, -18.2 | 79, -18.6 | 300 / 4, -11.2 |
| Everything, replay removed | 141 / 30, -4.8 | 123 / 7, -3.3 | 169 / 7, -13.2 | 36 / 1, -2.1 | 53 / 1, -36.0 | 85, -41.9 | 79, -47.8 | 79, -23.0 | |
| Everything, padding off | 141 / 30, -5.9 | 123 / 7, -3.5 | 169 / 7, -13.7 | 36 / 1, -2.2 | 53 / 1, -36.3 | 65, -27.7 | 79, -47.8 | 79, -50.8 | |
| A dummy landmark, nothing else | 129 / 26, 0.0 | 118 / 6, 0.0 | 168 / 7, +0.1 | 36 / 1, 0.0 | 52 / 1, +0.1 | 5, 0.0 | 46, 0.0 | 79, 0.0 | 297 / 4, 0.0 |

Sound / impostors, then the change in cells in percent. 1D-ARC, the list sets, library-61 and the
skeleton suite are within family; no suite has an impostor.

- **Each suite's gain belongs to one component.** Landmarks give the chart suite 84 of its 85.
  Skeletons give the skeleton suite 76 of its 79, and library-61 its one task and most of its
  cells. The dead-end suite is covered in §4.3.
- **On LF250, DreamCoder, SyGuS and X4 only the policy acts.** Landmarks and readings cost 1.6%
  to 2.0% on LF250 and SyGuS and bring one task on LF250. Skeletons do nothing there.
- **On 1D-ARC the readings bring 6 sound tasks and an impostor**, and the policy the rest; §4.5
  looks at what those tasks are.

### 4.2 The route policy is a constant

`reflect-policy` can do one thing: give `:fold`, `:aggregate` or `:select`, the three routes
named in `*deferred-routes*`, a multiplier between 2 and 6 at the root and between 2 and 24
below it. The control reads no record and multiplies the cost of those three routes by 4
everywhere (`ov/blanket.lisp`).

| Set | Floor | Reflected, as shipped | Constant 4, no record |
|:--|:--|:--|:--|
| X4 held-out (339) | 297 / 4, 1,690 M | 300 / 4, -10.9% | 300 / 4, -11.1% |
| LF250 | 118 / 6, 6,818 M | 123 / 7, -3.5% | 123 / 7, -3.1% |
| DreamCoder lists | 168 / 7, 1,661 M | 169 / 7, -13.7% | 169 / 7, -13.8% |
| SyGuS | 36 / 1, 1,436 M | 36 / 1, -2.2% | 36 / 1, -2.1% |
| 1D-ARC | 129 / 26, 15,666 M | 141 / 30, -5.9% | 132 / 28, -3.7% |
| library-61 | 52 / 1, 473 M | 53 / 1, -36.2% | 53 / 1, -17.3% |
| dead-end suite | 79 / 0, 412 M | 79 / 0, -50.8% | 79 / 0, -19.7% |

Sound / impostors, then cells [measured: `out/D_constant.txt`]. On X4 and three public sets the
constant reproduces the reflected arm to the task and to half a percent of cells. Every sound
task that Phase 3 reports as gained by reflection on LF250, DreamCoder and X4 is gained by
ordering three routes later, with nothing learned. With 6 at the root and 24 below it, the caps
of the learned policy, the constant is within 1.5% of these cells and has two sound tasks fewer
and an impostor more on LF250.
The learned policy kept alone, with nothing else from the snapshot, is the "Policy" row of §4.1:
the same verdicts as the constant on six of these seven sets and one sound task fewer on LF250,
within 1.7% of the constant's cells everywhere. On its own suite it is a little worse than the
constant (18.6% against 19.7%).

The dead-end suite is the policy's own, and there the full reflected arm does beat the constant.
§4.3 says why: it is not the policy.

Two consequences. First, the default order of routes is wrong by a measured amount, and fixing it
is a change to a default, worth 3% to 14% of cells and nine sound tasks with no learner at all.
Second, the list `*deferred-routes*` is where the knowledge is. It was written after
`claim_c_audit.md` measured, on these same public sets, that `fold` takes 28% to 32% of the cells
and is the answer's root route in 4 tasks of 284. A learner whose hypothesis space is three routes
chosen from the test sets has not learned which routes to defer.

### 4.3 Replay

A reading whose column equals the wanted column of the problem in hand is the answer of an
earlier task, kept whole. `ov/noreplay.lisp` drops those and leaves every other reading.

- On the dead-end suite the reflected arm goes from 50.8% fewer cells than the floor to 23.0%
  fewer, which is the policy's 18.6% and a little. Seen from the other side: readings and
  landmarks with no policy at all give 44.5% fewer. The suite's answers are scalars of a
  sequence, which is what a landmark is, so the training half's answers are stored as landmarks
  and found again. The suite's "ceiling" arm, at 332 million cells, is the constant. So the gate
  of suite C3, "at least 35% fewer wasted cells, from the learned policy", is passed by replayed
  answers [measured].
- Everywhere else replay accounts for 0% to 1.1% of cells and no verdict [measured]. That
  includes 1D-ARC, where `1d-move-1p-0` costs 11,138 cells reflected against 2,414,310 at the
  floor with the same program: the fifty tasks of a family share one program, and it is cheap at
  the floor already.

Replay is a legitimate thing for a system to do. It is memoisation, and it is not evidence for
charts or for a policy, so it should be a column of its own in every table.

### 4.4 Fresh draws, and what the suites depend on

[measured: `out/C_fresh.txt`]

- **Seeds.** With the three generators reseeded twice, the chart suite gives 84 and 85 of 100
  where it gave 85, the skeleton suite 79 and 80 within family and 64 and 65 leaving a combiner
  out, the dead-end suite the same 79 with the same halving of cells. The synthetic results are
  not accidents of a draw.
- **Sentinels.** `where-index-route` writes `(length xs)` when nothing matches a first index and
  -1 when nothing matches a last one. Those are `make_charts.py`'s conventions. With the two
  swapped in the data, stage 1 falls from 37 of 40 to 17, every one of the twenty partial tasks
  is lost, and stage 1 costs 118 million cells where it cost 21 million. Stage 2 still gives 84
  of 100, on three landmarks where there were five. So the coupling is real and it is not what
  carries the headline.
- **Background.** With 7 as the background colour where the suite has 0, the suite gives 0 of
  100 at the floor, 0 of 40 at stage 1, 0 of 100 reflected, and 30 of 100 with oracle landmarks.
  With 7 added to the kernel's constants it gives 95 of 100, more than with 0. The chart
  mechanism is not tied to zero. The kernel is: `*constants*` is `((:int 0 1))`, the pull-back
  pads with 0, and the probes are bars on a zero ground.
- **Held-out skeleton.** The skeleton suite's "leave family out" split holds out a combiner and
  keeps all four traversal skeletons in training. Holding out a skeleton gives 47 of 120, against
  a floor of 46 and against 65 of 100 on the suite's own split. Module 3C moves a skeleton it has
  seen to a new combiner. It moves nothing to a skeleton it has not seen, which is what rule 3 of
  the plan meant by a held-out family.
- **Oracle arms that are not ceilings.** The chart suite's oracle gets 78 and the mechanism 85;
  the dead-end oracle spends 332 million cells and the mechanism 203 million. An arm that the
  mechanism beats does not bound it, and the "at least 60% of ceiling" gates are then met by
  construction.

### 4.5 1D-ARC

A 1D-ARC task has three given rows and one held-out row, so "sound" is one row. The fifty tasks
of a family share a rule, which gives a harder test for nothing: does the program fit every row
of at least nine in ten of its sibling tasks (`e6_family.lisp`)?

| Arm | Sound | Impostors | Sound and fits its family | Cells |
|:--|--:|--:|--:|--:|
| Floor | 129 | 26 | 107 | 15,666 M |
| Constant 4, no record | 132 | 28 | 110 | 15,093 M |
| Readings and landmarks only, within family | 135 | 27 | 104 | 15,019 M |
| Reflected within family, as shipped | 141 | 30 | 110 | 14,740 M |
| Reflected, three families held out at a time | 139 | 30 | 110 | 14,907 M |
| Stage 1 landmarks of the chart suite only, no 1D-ARC record | 151 | 21 | 132 | 13,988 M |
| The same, then a second pass within family | 150 | 23 | 120 | 13,971 M |
| Floor with 2 and 3 among the constants (an oracle, §5.4) | 176 | 27 | 149 | 15,236 M |

[measured: `out/e6_family.txt`, `out/E_xfer/`]

- Reflection within family adds 12 sound tasks over the floor and 3 that solve their family, and
  the constant adds 3 that solve their family too (the policy kept alone gives the constant's
  132, 28 and 110 exactly). The readings on their own add 6 sound tasks and *lose* 3 that solve
  their family. The other 9 are programs such as the eight on
  `1d-move-2p-dp` that test `(= (try (at x0 (- v0 2)) 0) (- 1 (at x0 v0)))`: they depend on a
  colour constant, pass their one held-out row, and fit a median of 12% of their siblings. They
  are impostors that the scoring cannot see, and the 4 extra impostors it can see come with them.
  They are conditionals accepted on a projected problem of a three-row task, and the one
  condition of §2.2, S5 refuses all nine: the reflected arm is then 132, 28 and 110, the
  constant's figures.
- The transfer row is the arm the plan wrote down for suite C2 (`claim_c_reflection_plan.md`,
  line 227: stage 1 reflection "unlocks previously-0/50 floating-object families on 1D-ARC").
  The build did not run it and ran reflection within family instead. It beats reflection within
  family on every column: `1d-fill` goes from 0 to 7, `1d-hollow` from 0 to 8, `1d-denoising-mc`
  from 19 to 25, there are five *fewer* impostors than at the floor, and 25 more programs solve
  their family. It is still far from the plan's 200.
- The row after it says that what 1D-ARC's own record adds on top is negative: `1d-fill` goes
  back to 0. The merge of the two snapshots is mine and puts the chart landmarks first, so I would not
  lean on the exact figure, only on its sign.

So claim (c) has one clean positive on outside data, and it is this: five readings, taken by a
quotient from the answers of 40 tasks, entering 900 searches the learner never saw, under a test
on the new task's own rows. Its limits are the two of §4.4 (the first-index conventions and the
zero ground) and the one of §7.2 (the 40 tasks were chosen to have those readings as answers).

## 5. Phase 4A and gate X9

### 5.1 The gate passes by its letter

Clause 1: 8 of 8 selective specifications sound with the aligner removed. Clause 2: 23 integer
and 4 sequence-to-integer analogies found as terms, none false on 1,000 fresh pairs. Clause 3:
four 6-cycles matched with no backtracking and an adversarial pair stopped at the cap [measured].
What `plan_v2c.md` asked for besides was "the form of problem in which the hole of a requirement
has the type of a map", and that is not built: no route calls `find-space-map`, `wl-refine` or
`discover-operator-analogies` [read]. The analogies are found by enumeration over pairs of library
operators and tested on a grid, which needs neither refinement nor a map.

### 5.2 The AMO result is two hand-written rules

The harness learns "motifs" as 1-WL signatures of conflict slices, labels the classes
`:locked-candidates`, `:x-wing`, `:swordfish` or `:general` by tests on their sizes, and then runs
two hand-written appliers, one for locked candidates and one for X-wings, each elimination allowed
only if the slice's signature is in the learned table. The generator plants five X-wings and two
pointing or claiming patterns in every board and protects those candidates while it tightens the
rest. On the 100 held-out boards [measured: `out/e10_amo.txt`]:

| Arm | Sound | Branches | Cells, learning included | Against the floor |
|:--|--:|--:|--:|--:|
| Floor: unit and hidden single, smallest domain first | 100 | 20,850 | 15,103,805 | 1.00 |
| As shipped: learned table, 1-WL check | 100 | 1,728 | 2,597,747 | 5.81 |
| The two hand rules, no learning, no check | 100 | 1,720 | 1,797,001 | 8.41 |
| Locked candidates only, no check | 100 | | | 2.19 |
| X-wing only, no check | 100 | | | 4.06 |
| Empty table, check on | 100 | | | 0.89 |

The check is called 3,266 times and accepts 2,955. Removing the learning and the check makes the
loop faster and loses nothing. The whole gain is the two rules on boards built to contain them,
and the learned layer is a cost of 45%. Phase 4.2's gate, "at least three times net from a closed
loop", is recorded as passed at 5.81. It is not passed.

The first audit reaches the same view of the harness (its S1) and proposes a "generic subgraph
matcher" over all the learned signatures, measured at 3.09. I did not reproduce that figure. I
would not build on it either way, because it keeps the premise that a signature licenses an
elimination. §8.3 and §8.4 say what does license one.

### 5.3 The port suite does not exercise the map search

Every instance comes from `make_asymmetric_digraph_with_degree_ties`, which rejects a graph
unless 1-WL gives every node its own colour. That includes the family named `rel-sym-orbit`. So
individualisation and backtracking, 43 of the 98 points, never run on this suite [read; the first
audit counted 0 individualisations on all 864 pairs]. The alignment is done by the harness before
`solve-task` is called, and the floor arm is handed the signal unaligned, which no program in the
grammar can read, so its 0 of 24 is by construction and the 32-fold speed-up is against an arm
that cannot move.

### 5.4 The census that step 5 asked for

`claim_c_audit.md` §6, step 5: before any refinement or backtracking is built, count on unsolved
1D-ARC tasks whether a map from output positions to input positions exists on every given row
under a few classes of constraint, and whether it is unique. It was skipped. `e11_census.py` does
it for the 759 tasks without a sound program after reflection [measured: `out/e11_census.txt`]:

| What the given rows determine | Tasks | Families |
|:--|--:|:--|
| The output is the input with cells cleared: the map is the identity and the unknown is one bit a position | 100 | denoising-1c, hollow |
| A unique increasing map, which also holds on the held-out row | 139 | move-3p (47), move-dp (50), move-2p-dp (42) |
| A unique map under a class with a parameter a row or a run (a reflection, or a shift a run) | 150 | flip, mirror, pcopy-1c |
| No injective map; every output cell is the nearest coloured input cell to one side | 141 | fill, padded-fill, scale-dp |
| A colour-preserving map exists and none of the classes fixes it | 79 | denoising-mc (29), pcopy-mc (50) |
| No colour-preserving map: the colours change | 150 | recolor-cmp, recolor-cnt, recolor-oe |

Read against X9:

- **No task needs a search over maps.** Wherever a class fits, it fits in exactly one way on
  every given row. There is no fibre larger than one for individualisation to split. What 1-WL
  with backtracking is for, a map that is ambiguous until a choice is made, does not occur in
  this set.
- **139 tasks are determined by parts the kernel has.** `order-fiber` computes the increasing
  map already, for selection. The tabulate pull-back runs the other way: it enumerates a
  coordinate term and tests whether `xs` read through it determines the output
  (`try-one-pullback`). So `1d-move-3p` is found on 3 tasks of 50 as
  `(try (at x0 (- v0 (+ 1 (+ 1 1)))) 0)` at 16 million cells, because the 3 has to be enumerated.
  Posed backward, the increasing map gives the coordinate as a wanted column, `i - 3` on every
  position of every row, and `constant-offset` writes the 3 as a literal. An oracle arm gives
  the size of it: with 2 and 3 added to the kernel's constants and nothing else changed,
  `1d-move-3p` is 50 of 50 by one program that fits the whole family, and 1D-ARC's floor is 176
  sound and 27 impostors, 149 of the sound fitting their family, for 2.7% fewer cells. X4 keeps
  its verdicts for 4.6% more cells [measured: `out/E_const0123.txt`]. That is more than any
  reflected arm of §4.5 gains, from one literal. The oracle is knowledge of the benchmark and is
  not a proposal; D3 is the way to read the literal from the rows.
- **250 tasks need a reading of the run a position lies in** (its length, its rank, whether the
  position is at its edge), for a mask or for a colour. That is a reading, the business of
  charts, with no map in it.
- **141 are a carry**, which is a `scan` whose step is determined at every position. 54% of
  1D-ARC's cells go to the step of a `scan` with no wanted column (`claim_c_audit.md`), and
  these are the tasks they are spent on.

### 5.5 Refinement itself

On the suite's own table the pair 5×C6 against 4×C6+2×C3 exhausts a cap of 512 backtracks. Unions
of cycles are the textbook case that 1-WL cannot separate, so this is expected, and it is why the
choice of test graphs matters (§8.6). The first audit proposes orbit pruning after McKay to cut
that to 13 backtracks. It would. I would not add it now: §5.4 finds no consumer for the
refinement that exists.

### 5.6 The one Phase 4 result that holds at full size

Phase 4.1 of the plan is the sleep and wake of words. `wake_plus.lisp` on this kernel: 8 more
sound tasks and 30% less work than the default on X4's 339 held-out tasks, with hand words and
with label reads counted as work (§1). Against arm 6 it is 6 more sound tasks, 27% less work and
one more impostor. Three cautions. The plan's gate for it is 20% over arm 6 on the deep and
latent sets with no extra impostor, which I did not run. It needs a library in scope, and its
report says it gives nothing on the public sets, where none is. And it took three times the
default's seconds for seven tenths of its cells, so something it does is not in the ledger, or
the machine's load fell on it; that has to be settled before cells are believed. I ran the
hand-word arm only, not the learned words.

## 6. Consistency with the document trail

**Gates recorded as passed that are not met** [measured]:

| Gate | Source | Recorded | Measured |
|:--|:--|:--|:--|
| 1D-ARC over 200 of 900 sound, with families at 0 of 50 unlocked | plan, line 227 | "unlocks held-out floating-object tasks" | 141 within family; 151 by the plan's own arm, with `fill` at 7 and `hollow` at 8 |
| Impostors on a public set not above the clean baseline | plan §4.1 rule 4 | pass | 1D-ARC 30 against 26, and against 28 in the README's own form of the rule; LF250 7 against 6 |
| At least 35% fewer wasted cells from the learned policy | Phase 3 README, suite C3 | pass, 50.8% | 18.6% from the policy alone; 19.7% from a constant; 23.0% with everything but replay |
| A closed loop paying three times before refinement lands in `store.lisp` | plan, Phase 4.2 | pass, 5.81 | the hand rules alone give 8.41; the learned layer costs |
| About 25 points for refinement; 230 to 265 for the four phases | plan §5 | "max function 55" | 98 for refinement and maps; 1,147 in all |

**The five testing rules of the plan, §4.1.** "No experiment on claim (c) counts as passing
unless all five hold."

1. *No task-shaped terms in a harness; every reading, skeleton, solver and guard emitted by the
   kernel from the record.* The Phase 4 harness holds two hand-written rule appliers and labels
   its classes by hand (§5.2). The check for this rule is a grep for names such as `sudoku` and
   `first-nonzero`, and for Phase 4 it reads `v2/` and not the harness.
2. *Floor, ladder, mechanism and oracle ceiling on every synthetic set.* Run on the three Phase 3
   suites. Two ceilings lie below their mechanism (§4.4). Phase 4 has no ceiling, and a floor
   that cannot move (§5.3). The rule does not ask for a constant or placebo arm, and §4.2 is the
   reason it should.
3. *Within family and whole family held out, on every set with families.* Run on 1D-ARC, LF250
   and DreamCoder. The skeleton suite's split holds out the factor that is not the skeleton
   (§4.4).
4. *32 given rows on new sets; on public sets, impostors not above the clean baseline.* 1D-ARC
   has 30 against 26, within family and leaving families out. LF250 has 7 against 6.
5. *One ledger, and X4 flat.* Kept.

**Steps of `claim_c_audit.md` §6 not taken.** Step 2 (one table for the choices inside a bank:
route order and operator scope, with the full grammar as fallback) was reduced to three routes
and no scope. Step 4 (a wanted column for a fold's step from prefix rows) was not tried. Step 5
(the census) was skipped; §5.4 is it.

**Documents that describe another kernel.** `v2/README.md` still says of X7 "No search reads them
yet" and of X9 "Not started", and gives 2,176 points. The Phase 3 README gives the 1D-ARC and X4
figures of `b1c6a5c` and says the policy uses masks over `sig`, which the clean-up removed.

## 7. Task knowledge

### 7.1 In the kernel

No benchmark, family or puzzle is named, no reading or skeleton is seeded, and the dual charts
are found from the library [read]. Four things are in by construction:

1. **`*deferred-routes*`** (§4.2). The three routes the policy may defer were chosen from
   measurements on the public sets. The learner then confirms the choice.
2. **The two sentinels of `where-index-route`** (§4.4). Measured to matter at stage 1 and not at
   stage 2.
3. **Zero as the ground.** `*constants*`, the 0 padding of the pull-back, `make-padded-probe-seq`
   (bars on zeros, where `plan_v2c.md` §7.5 rule 4 asks for probes made by small programs), and
   `(< 0 (at $0 v0))` as the one predicate in all five landmarks of the chart suite. One colour changed in
   the data takes the chart suite to 0 (§4.4).
4. **The padding switch.** The pull-back pads with 0 only when a landmark is stored. A dummy
   landmark and nothing else leaves 1D-ARC at the floor, 129 and 26, and removing the padding
   leaves every public set unchanged and takes the chart suite from 85 to 65 [measured]. So it is
   a route option that happens to be keyed on the presence of readings, worth 20 tasks on one
   suite. It should be a costed option of the route, on or off for a reason of its own.

### 7.2 In the harnesses

1. **AMO** (§5.2): hand rules, hand labels, planted boards. This is the clear case.
2. **Ports** (§5.3): a generator that removes the problem, and a floor that cannot move.
3. **Chart stage 1.** The 40 tasks' answers are the five landmarks: first and last nonzero index
   in their total and partial forms, and the value at the first. Two of the hand-written rows are
   `[0,0,1,0,1,0]` and `[0,0,0,0]`. This is a curriculum, and a curriculum is a fair way for
   knowledge to enter. It should be called one: the knowledge that these five readings matter for
   tasks like 1D-ARC is the author's, and the kernel's part is the transfer.
4. **The skeleton split** (§4.4) and **the two oracle arms** (§4.4).

### 7.3 In the scoring

One held-out row on 1D-ARC (§4.5), and replay counted as learning (§4.3).

### 7.4 What is clean

The transfer of §4.5. The readings were taken from records by a quotient, the 900 tasks were not
seen, and the admission test is `dependency` on the new task's rows.

## 8. Literature

Each of these bears on a decision in §10. The first three are cited nowhere in `docs/`.

**8.1 Ordering attempts: Simon and Kadane (1975).** When attempts are independent, expected cost
to the first success is least when they are tried in decreasing order of probability of success
over cost. This is the one-line theory of a route policy. It says what to estimate (a smoothed
win probability a route and a path, and a calibrated cost), and it says the two enter as one
ratio. Levin tree search and policy-guided heuristic search (Orseau and others, 2018 and 2021)
give the version with a bound, in which a route's budget is proportional to its probability and
nothing is ever locked out. The kernel's scheduler already steps the cheapest predicted route,
so the change is to divide by a probability, which a constant prior of one quarter for the three
target-less routes reproduces exactly (§4.2).

**8.2 The utility problem: Minton (1988, 1990), and Markovitch and Scott (1993).** The plan cites
Minton and the build does not apply him. PRODIGY kept, for every learned rule, the time it saved
when it applied, how often it applied, and what it cost to match, and dropped rules whose account
went negative. Markovitch and Scott name the places a filter can sit: before learning, before
storage, at retrieval, at use. The kernel has a deterministic currency and a ledger, so the
account is exact and free: cells spent testing a stored reading, skeleton or route, against
cells of search that its wins replaced. The table of §3 is that account done by hand, once, a
switch at a time. Done by the kernel, it would have flagged dual charts, chart levels 3 and 4
and the clique cuts, and the landmark readings on the list sets, which cost 1.6% and 2.0% on
LF250 and SyGuS for nothing.

**8.3 What a 1-WL colour means: Tinhofer (1986); Ramana, Scheinerman and Ullman (1994);
Angluin (1980).** Two graphs get the same stable colouring exactly when they are fractionally
isomorphic, which is when they have a common equitable partition, which is when they have the
same universal cover. That is a statement about what a local, anonymous procedure can tell apart,
and it is the right tool when the procedure applied to the two is itself local and anonymous:
lifted linear programming and lifted belief propagation use it that way (Kersting and others,
2014; Grohe and others, 2014). An elimination rule in a constraint problem is not of that kind.
Its soundness is a property of the clauses, and two slices with the same cover can differ in
it. So a colour may *propose* where a learned rule applies and may never *license* it.

**8.4 Symmetry as lifted nogoods: Crawford and others (1996); Aloul, Markov and Sakallah
(Shatter, 2003); Devriendt, Bogaerts and Bruynooghe (2017).** The sound way to reuse a conflict
in a problem with symmetry is this: a learned nogood is implied by the constraints, so its image
under any automorphism of the constraint structure is implied too. Symmetric explanation learning
does exactly that, lazily, and the automorphisms come from a tool of the nauty family run once on
the constraint graph. This is the principled form of the AMO experiment. It needs
`find-space-map` to return generators of the automorphism group of one structure, which is a
smaller thing than what was built, and it needs no signature table and no named pattern. The
gate is the same three times, on boards with nothing planted.

**8.5 Witness functions: Polozov and Gulwani (FlashMeta, 2015); Feser, Chaudhuri and Dillig
($\lambda^2$, 2015).** Cited in the plan. A witness function takes the specification of an operator's
output to specifications of its arguments. The kernel does this for `where` (the kept positions)
and for the leaves of most routes. It does not do it for the coordinate of `at`, where the
witness is "the positions of `xs` that hold this output value", narrowed by an order constraint
to one. §5.4 counts what that is worth. Jha and others (2010) add the other half for three-row
tasks: when two candidates survive, ask for the input that tells them apart. On 1D-ARC that
input exists in the sibling tasks.

**8.6 Which graphs test refinement: Babai, Erdős and Selkow (1980); Cai, Fürer and Immerman
(1992).** Colour refinement gives every vertex its own colour on almost every random graph. A
generator that draws at random and keeps the graphs with all colours distinct (§5.3) is sampling
the typical case and then removing the rest. The cases that need the other 43 points are
regular graphs, unions of cycles, strongly regular graphs and the CFI pairs, and a suite for map
search should be made of those or of maps met in tasks.

**8.7 Smaller points.** Probe (Barke and others, 2020) reweights the grammar from programs that
fit some rows and never returns one, which is the alternative to S2. The Occam bound says what
one held-out row can certify about a program chosen from a class of its size, which is very
little, and puts a number on §4.5. Derivational analogy (Carbonell, 1986; Veloso, 1994) is the
name for replaying a stored derivation under a justification test, which is what §4.3's replay is
and what it should be judged as. TANE's g3 error (Huhtala and others, 1999) is the principled
form of the chart route's "at most two thirds as many groups as rows". Luby's sequence replaces
each of the roughly 25 absolute cell caps (`12000000`, `6000000`, `250000` and so on) by a
budget that does not need retuning when the task budget changes. I could not verify the plan's
citation "Merlin / Oriented Metrics (Meyer and Tepe, POPL 2026)".

## 9. Against the first audit

I reproduced or re-derived these and agree: M1's mechanism and the 30 impostors; M2 as a contract
defect; M3; the reading of the AMO harness and of the port generator; the complexity totals; the
stale READMEs; dead code in `record.lisp` and `reflect.lisp`; D3 on unifying the tree walkers.

Where I differ:

| First audit | Here |
|:--|:--|
| M1, M2 and M3 are "Pre-Merge Soundness Blockers". | M2 and M3 are real and neither touches a recorded verdict: no outcome on any set has a non-fitting program, and honest sizes change no verdict on fourteen sets (§2.2). They are contracts to restore, at no urgency, and S3 has four sites where M3 names one. |
| D1.1: drop the exemption of projected problems from the strict rule, and read the root's rows. | Measured as written: 24 impostors on 1D-ARC, which meets its gate, and 35 sound tasks lost on three public floors. The cost is all in the second half. The first half, kept for roots of 16 rows or more, meets the gate and loses nothing that fits its family (§2.2, S5). |
| M5: the policy should read `own`. | It should read `spent`; the docstring is wrong. And the policy is a constant (§4.2), which is the finding that matters about it. |
| S1's remedy: a generic matcher over all signatures, 3.09 times. | The signature is not a complete invariant (S1 here) and would license nothing if it were (§8.3). Count the gate as not passed; the sound form is §8.4. |
| S2: the sentinels are a leak to be generalised. | Agreed as a coupling. Measured: it costs 20 of 40 at stage 1 and 1 of 100 at stage 2. |
| S4: the padding of the pull-back is switched on by a landmark, and `1d-move-2p-dp` going from 0 to 8 is "verified genuine via `allow-oob` ablation". | The switch is as described. With padding off 1D-ARC is unchanged at 141 and 30, and the eight are still there: they come from stored readings and fit 12% of their sibling tasks (§4.5). Padding is worth 20 tasks on the chart suite and nothing on any public set. The brittleness is zero as the ground, which a constant fixes. |
| D4: add orbit pruning, a pattern mode and map-typed holes. | The census finds no task that needs a search over maps (§5.4). Remove what has no caller first. |
| D5: steps 2 and 4. | Agreed, and step 5 is now done. |
| Not examined. | The constant control, replay, family generality on 1D-ARC, the plan's own transfer arm, fresh draws, the per-mechanism ablations, and `wake_plus.lisp` on this kernel. |

### 9.1 The edits in progress

The working tree is not the commit. During this audit another session was applying the first
audit's D1 and D2 to it: nine tracked files, about 740 lines added, none committed, and still
changing when this was written. I froze `HEAD` plus the uncommitted diff twice, at 11:22 and at
11:35 on 10 December, and ran the copies with the instruments above [measured: `out/W_wip.txt`;
both diffs are kept beside it]. These are readings of two moments of unfinished work. They are
given because the instruments see what the gates written for those edits do not.

| Run | `HEAD` | Copy of 11:22 | Copy of 11:35 |
|:--|:--|:--|:--|
| LF250, floor | 118 / 6 | 101 / 5, +8.5% cells | 118 / 6, +0.1% |
| DreamCoder lists, floor | 168 / 7 | 161 / 7, +21.2% | 168 / 7, -0.4% |
| library-61, floor | 52 / 1 | 50 / 1, +10.8% | 52 / 1, -3.6% |
| X4, SyGuS, 1D-ARC, floor | 297 / 4, 36 / 1, 129 / 26 | the same, within 0.3% | the same, within 0.2% |
| 1D-ARC, reflected within family | 141 / 30, 110 fit their family | 143 / 31, 110 | 143 / 31, 110 |
| LF250, reflected | 123 / 7 | 104 / 5 | 123 / 7 |
| DreamCoder lists, reflected | 169 / 7 | 162 / 7 | 169 / 7 |
| library-61, reflected | 53 / 1 | 51 / 1 | 53 / 1 |
| Skeleton suite, within family; combiner held out | 79; 65 | 82; 68 | not run |
| Chart suite; its stage 1 with swapped sentinels | 85; 17 of 40 | 85; 37 of 40 | not run |
| Chart suite with background 7; its oracle arm | 0; 30 | 0; 20 | not run |
| Constant 4 against the reflected arm | §4.2 | X4 300 / 4 against 301 / 4; LF250, DreamCoder and SyGuS the same to the task | not run |

1. **The remedy for M1 has not removed an impostor, and its thresholds are being fitted.** The
   first copy made `offer` strict on a projected problem when the term is above `*max-size*` or
   has more than 10 nodes on fewer than 6 root rows, and raised the row bound of the unprojected
   clause from 8 to 16. It lost 17 sound tasks on LF250's floor, 7 on DreamCoder's and 2 on
   library-61's, much as D1.1 does (§2.2, S5). The second copy reads "fewer than 5 root rows"
   and puts the 8 back, and the list sets return. In both copies reflected 1D-ARC has 31
   impostors, one more than `HEAD` and three over the gate the remedy was written to meet, and
   the two sound tasks gained are on `1d-move-2p-dp` and fit 12% of their siblings. Four minutes
   after the second copy the tree had "fewer than 5 root rows" in a second place, in the chart
   route, with "more than 7 nodes". The public sets have 3 given rows a task (1D-ARC), 3 to 8
   (SyGuS), 8 (LF250) and 10 (DreamCoder). A bound of 5, 6, 8 or 16 on root rows is therefore a
   choice of which benchmarks a rule applies to, and a bound that moves until one benchmark's
   count comes out is a tailored fix by the plan's own definition. After two rounds the count
   has not come out. The one condition of §2.2, S5 does bring it out, to 28, with the kernel's
   own 16 and nothing else, and D8 asks for that in place of these edits.
2. **The fallback of `where-index-route` read from the rows works.** With swapped sentinels
   stage 1 is 37 of 40 at 21 million cells, as with the suite's own conventions. This is the third
   change of D7, done.
3. **The padding change does not reach the zero ground.** The fill is now chosen among -1, 0 and
   1 and the route is open when there are 24 positions or more, landmark or no landmark. With
   background 7 the suite is still at 0 and its oracle arm falls from 30 to 20. The first two
   changes of D7 stand.
4. **The residual rule keeps the contract on the control case.** The noiseless task of S2 now
   returns `(if (= a b) 1 (+ a b))`, which fits all 32 given rows, and the fit check logs nothing
   on the reflected arms of either copy.
5. **The revised policy is still a constant.** The edit removes the squared cost of S4 and keeps
   `*deferred-routes*`. On the first copy the constant gives the reflected arm's verdicts on
   LF250, DreamCoder and SyGuS and one task fewer on X4.
6. **Not measured**: the revised AMO harness and port generator, the revised probes (eight
   hand-written sequence shapes where there was one), and anything after 11:35.

To read the finished edits the same way, before they are committed:

```bash
REV=worktree WORK=/some/new/dir \
  docs/claim_c_phase3_4_second_audit/run.sh \
  floors parts fresh constant family
```

The gate I would hold them to: no sound task lost on any of the nine floors; the four columns of
D5 on the reflected arms; 1D-ARC's family column no lower than 110.

## 10. Directives for finishing Phase 4

In the order I would take them. Each names its gate. Before any of them: the edits now in the
working tree should pass the gate at the end of §9.1 before they are committed.

**D1. Record the gates as they are.** Mark Phase 4.2 (AMO) and X9-M3B (ports) not passed, the
Phase 3 1D-ARC gate not met at 141 (151 by transfer), and the C3 gate met only with replay.
Correct the two READMEs. No code.

**D2. Take out of the kernel what no search calls.** `wl-refine`, `find-space-map` and their
helpers (98 points) and `discover-operator-analogies` (45) go to an overlay beside the Phase 4
suite, as `wake_plus.lisp` sits beside its bench. Gate X9's clauses 2 and 3 load the overlay.
They come back when a route calls them and an outside set moves. Gate: 3,180 points; every gate
unchanged.

**D3. Pose the coordinate of a pull-back as a wanted column** [proposal, an overlay first]. For a
sequence output and a sequence leaf, compute with `order-fiber` the increasing map from output
positions that differ from the padding value to input positions of equal value. When it is
unique on every row, pose `?c` at each position with that map as its wanted column, under
`(try (at xs ?c) pad)`, and let the leaf, `constant-offset` and chart routes answer it. When it is
not unique, do nothing. This is X9's "hole with the type of a map" in the one form the census
supports, and it uses no refinement. Floor: `HEAD`. Gate: `1d-move-3p` from 3 to at least 45 of
50 with programs that fit their family; some of the 92 on `1d-move-dp` and `1d-move-2p-dp`; no
verdict lost and under 2% more cells on X4, library-61 and the list sets; rule 5.

**D4. Replace Module 3B by its constant, then by one ratio.** First make the cost of the three
target-less routes four times their prediction by default and delete `reflect-policy` and its
read side (40 points). Gate: the table of §4.2, which it passes. Then, as the experiment that
step 2 of `claim_c_audit.md` asked for, estimate a smoothed win probability for *every* route at
a path from other families and order by probability over calibrated cost (§8.1). Gate: beat the
constant on held-out families of LF250 and DreamCoder by 1.3 times in cells on tasks sound both
ways, or stop.

**D5. Score reflection so that it cannot flatter itself.** Four columns in every table: the
floor; a constant or placebo control; the arm without replay; the arm. On 1D-ARC add the family
column of §4.5, and make it the gated one. Split the skeleton suite by skeleton as well as by
combiner. Drop the two oracle arms that the mechanism beats or replace them by true bounds. The
instruments are in `claim_c_phase3_4_second_audit/`.

**D6. Train readings on a curriculum and test on sets never recorded.** The transfer of §4.5 is
the result to build on, and within-family reflection on three-row tasks is not: it adds no
program that solves its family and it adds impostors. Gate for the next step: 1D-ARC by transfer
above 151 sound with at least 132 fitting their family and no more than 21 impostors.

**D7. Remove zero as the ground.** Three changes, each general: take a task's integer constants
from the values in its rows, with a cost by Elias code as `constant-offset` already charges; make
the padding value of the pull-back a hole answered from the rows where the coordinate is out of
range; make the default of `where-index-route` a hole answered from the rows where nothing
matches. The third is done in the working tree and measures well (§9.1); the second is done
there for the three values -1, 0 and 1, which is not enough. Gate: the chart suite with
background 7 and with swapped sentinels within 5 tasks of the suite as recorded, at stage 1 and
stage 2; no verdict lost on the public sets.

**D8. Restore the three acceptance contracts** (S2, S3, S5). `adopt-residual-fit` returns
`:solved-with-residual` (or `:partial`), never `:solved`, when its program fails a given row, and
the gates count it apart. For projected problems, do not take the first audit's D1.1 as written, which costs 35
sound tasks on three public floors for 3 impostors, and do not fit row and size thresholds to
1D-ARC's count (§9.1). Take the one condition of §2.2, S5: a projected problem is exempt from the
strict rule only when the root has 16 rows or more. Measured on twenty runs: reflected 1D-ARC
goes to 132 sound and 28 impostors with the family column at 110, and no other verdict changes.
Remove the four size shortcuts, or replace each by an explicit confirmation ratio with a
measurement beside it. Gate: the fit-check overlay logs nothing; the nine floors and the Phase 2
suites keep their verdicts; 1D-ARC's family column stays at 110.

**D9. A utility account for every stored item and every optional route** (§8.2). Two counters on
the ledger: cells spent on it, and cells of the search it replaced when it won. Report them from
the record. A reading or skeleton whose account is negative over a fold is not installed. A route
whose account is negative on every outside set goes behind a switch that is off by default, and
its suite loads it. On today's numbers that is the dual charts, chart levels 3 and 4, and the
clique cuts (X4 is one sound task and one impostor better without them, the symmetry panel two
tasks worse): 221 points and part of the chart route's 149 out of the default path. The endomaps
stay, on the strength of the symmetry panel. Gate: the nine floors of §3 no worse; each Phase 2
suite unchanged with its switch on.

**D10. If symmetry in constraint problems is still wanted, test the sound form** (§8.4).
Generators of the automorphism group of the constraint graph, found once; nogoods learned by
search, lifted through them. Boards with nothing planted, drawn as the test boards of an outside
collection are drawn. No named pattern in the harness. Gate: three times net. This is the only
use I can see for `find-space-map` in the near term, and it should justify the code before the
code returns.

**D11. Test the multi-step store for the kernel.** `wake_plus.lisp` is the largest measured gain
on this branch that is not a constant and not replay (§5.6), and it is Phase 4.1. Before it
lands: explain the clock (three times the seconds for 0.70 of the work; run it alone on an idle
machine, and charge whatever is found uncharged); run its learned-word arm on this kernel and
the plan's deep and latent sets; run it together with D4's constant, since both spend less on
banks with no wanted column and the two gains may be one; and state its complexity budget in
advance.

**D12. A budget a mechanism, set before it is written.** The plan's one total was overrun
fourfold without any single step looking large. For each mechanism, write down the points
allowed, the outside set it must move, and the control arm, in the plan, before the code. A
mechanism that meets its suite and no outside set stays an overlay.

Not directed: anything toward X8, object segmentation, or more refinement. I agree with the first
audit's D7 on holding those.

## Appendix: instruments

`REV=24729e0 claim_c_phase3_4_second_audit/run.sh WHAT...` rebuilds every table here from a
snapshot of that commit, and with `REV=worktree` from the working tree as it stands. The README
beside it lists what each instrument measures and where its output is. The
overlays in `ov/` redefine one function or set one switch each and are loaded into the master
and every worker of a hooked copy of the Phase 3 suite (`p3x.diff`). The honest-size kernel is a
four-site patch (`honest_size.diff`). The top-level `Makefile` is not touched.
