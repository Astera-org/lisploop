# Audit of the X7 build, and of what the store does not yet do

*Written 11 December 2026 against commit `bbdb48c` on `hof` ("initial X7 build"), compared with
`d480ac7` before it. I read the diff of every kernel file, the gate, its task generator, its
tests and its note; re-ran the gate from a `git archive` of the commit; and then ran 21 further
arms on that snapshot through a patched copy of the gate's harness. Nothing in `v2/` was
changed. A claim is marked [measured] when it is a number from a run kept in `x7_audit/out/`,
[read] when it comes from the code, and [proposal] when it is mine. Work is counted in cells, so
every figure is deterministic and can be reproduced exactly. "The second audit" is
`claim_c_phase3_4_second_audit.md`, whose directives D1 to D12 this build set out to apply. A
result is written sound/impostors, then total cells against the floor, then in brackets the
speed-up on tasks sound both ways.*

## Verdicts

| Question | Answer | Where |
|:--|:--|:--|
| Does the gate's table hold? | Yes, to the cell: all 60 rows reproduce, and the 118 tests pass. | §1 |
| Does it show that reflection reduces work on new problems? | Less than the README says. On `lifted`, the build's own suite, the 16.9% is three things: a chart coordinate that any landmark unlocks, including one that no record produced (11%); counts (4% to 6%, steady, half of it matched in cells by a constant); and replay of sixteen functions whose twins are in the training families (2%, and +0.1% once twins are held out together). On the outside sets every verdict gained comes from the Phase 3 landmarks alone (two tasks on LF250, seventeen on 1D-ARC), and each X7 mechanism added to them leaves the result equal or worse. | §2 |
| Task smuggling? | Not by name in the kernel. By construction, in six places: a suite written route by route with the mechanisms; sixteen functions that are twins across "held-out" families; a family whose rows are prefix chains for a route added in the same commit, which pays there and nowhere else; a guard constant set between two populations measured first, whose value decides 44 sound tasks on 1D-ARC; a teacher's curriculum described as unseeded; and a general mechanism gated on the record, so that a floor gain is counted as transfer. | §3 |
| Errors of omission? | The placebo and the constant columns, which are the two that change the reading. The family column is printed and not gated. Per-task records are deleted. The floor moved by 60 tasks on 1D-ARC and that is reported nowhere. The record's label column has no reader. `build-vocabulary` now fails on an empty library. | §4 |
| Missed generality? | One kind of stored thing (a typed term with places) is kept four ways with four readers. Landmarks are used through two hand lists of operators. The route ratio is computed for every route and read for three. Operator scope is keyed on the path and not on the data. | §5 |
| Mathematically sound? | The evidence guard is a correct union bound with a fitted constant and a lenient second code. The labels "Simon and Kadane", "Levin" and "Minton" name ideas the code does not compute. Minton's credit is four times the cells a search spent, and where the account acts it evicts what pays: fourteen sound tasks on 1D-ARC with the gate's built-in curriculum. The memo's key omits what decides two of the three outcomes it stores. | §6 |
| Attribution and documentation? | Twelve places say something the code does not do, among them the header of `reflect.lisp` and a line of the README that say no search reads a reader. | §7 |
| Sag from the plan? | The gate's letter is met and its sense is not. D4's gate fails (1.03 and 1.01 against 1.3) and the ratio stayed. D5's family column is not gated. D9's exact account is a formula. Attribution by ablation and explanation-based generalization are not started. No budget was set, and the kernel grew by 946 points, 510 of them the wake store. | §8, §10 |
| Redundant structure? | Six side tables, read by 387 points of `synth.lisp` and written by 345 of `reflect.lisp`, hold what the library (6 points) has fields for. Replay is implemented twice. There are two schemes for a term with places. | §9.1, §10 |
| Is there a gap between the store and its execution? | Yes, and it is in the readers. The same five stored terms give 17 more sound 1D-ARC tasks through the reader built for them, 102 more as ordinary library functions, and 105 more when they are computed forward on the task's rows and handed to the unchanged search as columns (283 sound against the floor's 178). | §9.3 |
| Can the kernel use the library to guide its search? | Not yet. An entry reaches a search only as one more symbol on every problem, and that is a tax: on the list sets the same treatment loses 3 to 27 sound tasks. The vocabulary does not recover it (0.34 against 0.35). A perfect choice of what is in scope, task by task, keeps every gain and no loss. That choice, keyed on the problem's labels, is the missing component; a policy over routes is bounded at about one node of reach. No new store is needed: a writer to the library, a forward reader of it, and one table over the record. | §9.4 to §9.7 |
## 1. What was reproduced, and how the rest was measured

- **The gate's table reproduces to the cell** [measured: `out/r1.txt` against
  `v2/gates/results/x7.txt`]. All 60 rows (twelve arms on five suites) are equal in every
  printed figure, and the gate prints "passed". The kernel's tests pass on the snapshot: 118
  tests, 42,367 checks. Cells are deterministic, so this is exact agreement, not agreement
  within noise. `cold-p4` is the default search of the public gate on all four outside
  sets, to the cell.
- **Complexity is as reported**: 4,380.5 points, largest function 55, against 3,435 at `d480ac7`
  and 2,137 on 4 December [measured: `measure_complexity.sh`]. §10 splits the 946 by mechanism.
- **How the controls were run.** `x7_harness.diff` is a patch to `gates/x7.lisp` alone. It keeps
  each arm's per-task rows and each fold's snapshot of what was learned, and it adds arms:
  - `readings`, `skeletons`, `struct-only`, `struct-nominton`: the parts of `struct-noreplay`
    taken singly;
  - `lm-only`, `paths-only`: the two halves of the reading table;
  - `placebo-first`, `placebo-len`: the reading table emptied and one landmark installed that no
    record produced, `(at $0 0)` or `(length $0)`;
  - `const-8`, `const-12`, `const-24`: no record, and the constant for targetless routes set to
    that number in place of 4;
  - `lm-lib`, `lm-both`, `placebo-lib`: each learned landmark entered in the library by
    `define-entry`, with the reading table emptied or kept; and one library function that no
    record produced;
  - `lm-lib-vocab`, `lm-lib-wake`: the same with a vocabulary built over the library, read by the
    deferral of X4 or by the wake store;
  - `lm-col`, `placebo-col`: each landmark evaluated on the task's rows and given to the search
    as one more column (§9.3).

  It also adds three folds for `lifted` that hold out a family together with the families that
  share its functions, folds for LF250 by its family labels, and switches for a second task
  file, the built-in stage 1, the guard's margin and the prefix-fold route. `oracle.lisp` reads
  the record of the default search (§9.2). `lifted_overlap.py` imports the generator and compares
  its functions on a common panel. The appendix lists every run.

## 2. What the gate's table shows

The gate passes when no arm has a defect, replay and the memo reduce cells on their control,
`full` has no fewer sound tasks than `cold-p4`, and on at least one held-out suite `full` has
fewer total cells or a speed-up above 1.05 on tasks sound both ways. All four hold. The README
concludes more than that, suite by suite. This section takes each suite apart.

### 2.1 The yardstick [measured: §9.2]

Total cells of a suite is mostly the budget of the tasks that end with nothing: 59% of `lifted`,
82% of DreamCoder, 87% of LF250. An arm that solves one more task moves the total by that task's
whole budget (4.6% of `lifted` for one task), and an arm that orders work better on solved tasks
can move it by a few percent at the very most. So below I give three figures for an arm: sound
tasks and impostors, total cells against the floor, and the speed-up on tasks sound in both arms,
which is the table's last column and the only one that measures ordering.

### 2.2 `lifted`: the 16.9% is a chart coordinate, counts, and twins [measured]

Columns: the shipped task file with the shipped folds; the same functions with rows redrawn
from two other seeds; and the shipped file with three folds that hold out families together with
those that share their functions. A cell is sound/impostors and total cells against `cold-p4`.

| Arm | Shipped | Seed 1 | Seed 2 | Cluster folds |
|:--|--:|--:|--:|--:|
| `cold-p4` (millions of cells) | 101/2, 327.6 | 103/2, 306.9 | 105/2, 306.4 | 101/2, 327.6 |
| `replay` | 101/2, −1.9% | 103/2, −1.8% | 105/2, −2.2% | 101/2, **+0.1%** |
| `op-order` | 101/3, −1.0% | 103/3, −1.7% | 105/2, −2.2% | 102/2, −0.6% |
| `route-policy` | 101/2, −2.4% | 103/2, −3.0% | 105/2, −1.9% | 101/2, −2.7% |
| `counts-all` | 101/3, −4.4% | 103/3, −5.8% | 106/2, −4.4% | 102/2, −5.0% |
| `readings` (learned) | 103/2, −10.6% | 104/3, −6.8% | 107/2, −12.6% | 103/2, −10.9% |
| `placebo-first` (not learned) | 103/2, **−11.2%** | 105/2, **−13.1%** | 107/2, **−12.5%** | 103/2, **−11.3%** |
| `placebo-len` (not learned) | 101/2, +0.3% | 103/3, +1.2% | 105/2, 0.0% | 101/2, +0.3% |
| `struct-noreplay` | 103/3, −15.7% | 104/3, −13.0% | 108/2, −17.1% | 104/2, −16.2% |
| counts with `placebo-first` | 103/3, −16.2% | 105/3, −19.2% | 108/2, −16.8% | 104/2, −16.5% |
| `full` | 103/3, −16.9% | 104/3, −14.2% | 108/2, −19.1% | 104/2, −16.2% |

Further arms on the shipped file: `lm-only` 103/2, −11.1%; `paths-only` 101/2, +0.6%;
`skeletons` 101/2, 0.0%; `lm-lib` 101/2, +2.1%; `const-8` 100/3, −2.6%; `const-12` 100/3, −3.1%;
`const-24` 100/3, −4.0%.

**The readings' gain is one family, and no learning is in it.** Of the 56.2 million cells that
`full` saves, 37.3 million are in `where-idx`, and both tasks that become sound are there. Six of
that family's ten tasks select positions by a test on the element alone, such as
`(where (length x0) (lambda (v0) (< 0 (at x0 v0))))`. The default search must find
`(< 0 (at x0 v0))` by enumeration in a bank of 51 library functions, at 4 to 15 million cells a
task. With a reading table present, `position-element-partners` offers `(at x0 v0)` as a column
beside the readings, the chart route projects the position problem onto it, and the predicate is
found on the groups at 0.1 to 2 million. The readings that fold learned are of no use to these
tasks: its one landmark is `(sum (dbl_all (filter_pos $0)))`. A table holding the single landmark
`(at $0 0)`, which no record produced, gives the same ten programs and a slightly larger saving,
on three draws of rows and under cluster folds. A table holding `(length $0)` gives nothing,
because every size-3 combination of a length with the index is constant or out of range, so no
pair forms. The landmark is a ticket to a mechanism that needs none. With the placebo in place
of the learned readings, the structure arm is matched or beaten in all four columns.

**Replay's gain is the sixteen twins** (§3). Under the shipped folds it saves 6.61 million cells
on them and loses 0.10 million on the other 104. Under cluster folds it is +0.1%.

**The counts are a real and steady gain: 4.4 to 5.8% of cells, 1.12 to 1.18 times on tasks sound
both ways, in all four columns.** They hold under cluster folds, as they should: what they learn
is which of the 51 library functions answers use, and every family uses that library. Two
cautions. In cells, the route half is matched by a constant with no record (`const-8` −2.6%
against −2.4%, both 1.08 times), though each constant turns one sound task into an impostor
(`keep_gt_head`) and the learned table does not. And the operator half adds an impostor on two of
the three draws.

**Skeletons do nothing** here or on any suite.

So the README's line for this suite, "cross-family chart/skeleton transfer ... solves +2 more
sound tasks in −15.7% total cells", describes a floor mechanism behind a switch, plus the counts.

### 2.3 The outside list sets [measured]

| Arm | DreamCoder lists (217) | LF250 (250) |
|:--|--:|--:|
| `cold-p4` (millions) | 170/7, 1,346.4 | 126/6, 6,397.8 |
| `const-8`, `const-12`, `const-24` | 169/8; −0.3%, −0.5%, −0.7% (1.02 to 1.05) | 126/6; +0.2%, +0.2%, +0.1% (1.00 to 1.02) |
| `route-policy` | 170/7, −0.2% (1.03) | 127/7, +0.3% (1.01) |
| `counts-all` | 170/7, −0.2% (1.03) | 127/7, +0.3% (1.01) |
| `readings` | 170/7, +1.1% (0.94) | **128/6, −1.9% (1.07)** |
| `lm-only`; `paths-only` | 170/7, +1.3% (0.93); 170/7, −0.4% (1.02) | 128/6, −2.0% (1.08); 127/6, −0.2% (0.99) |
| `placebo-first` | 170/7, +2.8% (0.86) | 126/6, +0.2% (0.99) |
| `lm-lib` | 167/4, +35.4% (0.35) | 114/7, +12.0% (0.43) |
| `skeletons` | 170/7, 0.0% | 126/6, +0.1% |
| `struct-nominton` | 170/7, +0.8% (0.97) | 128/7, −1.5% (1.08) |
| `struct-noreplay` | 170/7, +0.8% (0.97) | 127/7, −0.8% (1.09), 10 evicted |
| `full-nominton` | 170/7, +0.6% (0.99) | 128/7, −1.7% (1.10) |
| `full` | 170/7, +0.6% (0.99) | 127/7, −1.0% (1.10), 10 evicted |
| `name-price` | 156/1, +35.8% | 115/0, +11.6% |

- On DreamCoder the full system changes no verdict and costs 0.6%.
- On LF250 the best arm is the readings alone: two more sound tasks, no more impostors, 1.9%
  fewer cells. Each thing added to them takes something away: the counts add an impostor,
  Minton's eviction removes a sound task and 44 million cells of saving. Here the gain is
  learned: a placebo gives nothing, and the landmarks alone give all of it. They are the last
  index, `(- (length $0) 1)`, its neighbour `(+ (length $0) -2)`, and the last element. Two tasks
  carry it: c117 goes from unsolved to sound and c133 from 50 million cells to 2.6 million.
- The gate splits LF250 by the task's index modulo 5, though the set has family labels (80, 20
  and 150 tasks). With whole families held out the same arms give [measured: `out/r11.txt`]:
  `readings` 127/6, −0.9% (1.02); `placebo-first` 126/6, +0.2%; `route-policy` 128/7, +0.1%
  (1.01); `full-nominton` 128/7, −1.0% (1.05); `full` 128/7, −1.1% (1.05). The readings' gain
  halves and is those same two tasks, both in the largest family; the rest of the set is 35
  million cells worse with the readings than without.
- D4's gate for the route ratio was 1.3 times on tasks sound both ways on held-out families of
  these two sets, "or stop". It measures 1.03 and 1.01.
- Pricing names by use is the costliest thing in the table, and it is the one arm that removes
  impostors: 7 to 1 and 6 to 0. That trade may be worth a look on its own.

### 2.4 1D-ARC [measured]

Columns: sound; impostors; total cells against the floor; speed-up on tasks sound both ways;
and the count of sound programs that fit every row of at least 90% of the tasks of their family,
which D5 named as the column to gate.

| Arm | Sound | Impostors | Cells | Both ways | Fit their family |
|:--|--:|--:|--:|--:|--:|
| Public record at `7d60528`, for reference | 118 | 28 | | | |
| `cold-p1` | 174 | 27 | +2.3% | 0.56 | 153 |
| `cold-p4`, the floor (13,973 million) | 178 | 28 | 0.0% | 1.00 | 156 |
| `const-12` | 178 | 28 | −0.1% | 1.03 | 156 |
| `memo` | 178 | 28 | 0.0% | 1.00 | 155 |
| `replay`, `op-order`, `skeletons`, `paths-only` | 178 | 28 | 0.0% | 1.00 | 156 |
| `route-policy`, `counts-all` | 178 | 29 | 0.0% | 1.00 | 156 |
| `name-price` | 176 | 25 | +0.7% | 1.00 | 156 |
| `placebo-first` | 178 | 28 | +0.4% | 0.89 | 156 |
| **`readings`, `lm-only`, `struct-only`** | **195** | **20** | −4.2% | 0.83 | **177** |
| `struct-nominton`, `full-nominton` | 195 | 21 | −4.2% | 0.83 | 177 |
| `struct-noreplay` (23 evicted) | 194 | 23 | −4.3% | 0.89 | 177 |
| `full` (23 evicted) | 194 | 23 | −4.3% | 0.89 | 176 |
| Stage 1 from the gate's built-in generator: `readings` | 196 | 22 | −3.9% | 0.78 | 176 |
| the same: `full` (19 evicted) | 182 | 27 | −0.5% | 0.80 | 161 |

- **The floor moved more than any arm of the gate moves it.** The public record of this set is 118 sound. The
  floor here is 178, with `1d-move-1p` and `1d-move-2p` at 50 of 50 and `1d-move-3p` at 47 of 50.
  That is the pull-back witness and the other changes to the default search (§4, item 5).
- **Everything reflection adds is the five landmarks of stage 1.** `lm-only` equals `readings` to
  the task. The path readings, the skeletons, replay and the counts change no sound task. A
  placebo gives nothing here, so unlike `lifted` the content matters: these are the first and
  last positions above zero and the value at the first.
- **Each X7 mechanism added to the landmarks leaves the result equal or worse.** The counts add an
  impostor. Minton's account evicts 23 items and costs a sound task and two more impostors. With
  the built-in stage 1 it evicts the landmarks that `1d-move-2p-dp` needs, and that family falls
  from 11 sound to 2: fourteen sound tasks and 479 million cells lost to the account.
- **By D6's letter** (above 151 sound, at least 132 fitting their family, at most 21 impostors)
  the readings alone pass, and `full` fails on impostors.
- The readings gain where a boundary is the missing coordinate: `1d-fill` 0 to 7, `1d-hollow` 0 to
  3, `1d-move-2p-dp` 2 to 10. On tasks sound both ways they cost: 0.83.
- The same five landmarks reach six times as many new tasks when the search may use them as
  ordinary terms. That is §9.3.

### 2.5 The replay cohort and the memo [measured]

The cohort is twelve tasks and the same twelve functions again on fresh rows, four of them with
rows permuted for the memo. Replay cuts its cells by 20.1%, and by 2.52 times on the ten tasks
solved both ways; two tasks are unsolved in every arm and are two thirds of the suite's cells.
That is a positive control and it passes: replay recalls a function it has seen. The plan's
figure for the same thing was 25 of 25 repeats. Outside a repeat, replay is −0.0% on LF250,
0.0% on DreamCoder, and on `lifted` the twins.

The memo is 2.9% on its four seeded tasks and between −0.1% and 0.0% on the other four suites.
It is off by default.

### 2.6 Minton's account [measured]

`full` differs from `full-nominton` only where something is evicted: LF250 (one sound task and
43.8 million cells worse) and 1D-ARC (one sound task and two impostors worse with the shipped stage 1, fourteen sound tasks worse with the built-in one, §2.4). On the other three suites the two arms
are equal to the cell. §6.3 says why the account cannot be right.
## 3. Task smuggling

Nothing in the kernel names a task. The smuggling is in what the suite and the constants were
shaped around.

1. **The `lifted` suite was written route by route with the mechanisms it scores** [read]. The
   generator's header says the tasks "span :tabulate, :skeleton, :aggregate, :aligned/:select,
   :where, :scan, prefix-:fold, and distractor-heavy :leaf": twelve families, one for each thing
   the commit adds or tunes. Its comment at the last two families reads "testing operator scope &
   name pricing across two distinct families: fam-sublib-a and fam-sublib-b, so leave-family-out
   holds one out while training counts on the other!". The split is by family label, and the
   labels were drawn so that the content crosses them.

2. **Sixteen of its 120 functions are, as functions, equal to one in another family** [measured:
   `lifted_overlap.py`]. Five `agg-sum` tasks equal five `prefix-fold` tasks (`sum_sq` and
   `pfold_sq`, and so on); `scan_sq` equals `sa_rsum_sq`; two `sublib-a` tasks equal two
   `sublib-b` tasks. In every one of the six folds the twin of a held-out task is in training.
   The replay arm's whole gain is there: 6.61 million cells saved on the sixteen, 0.10 million
   lost on the other 104 (§2.2). Beyond exact twins, three families share one set of nine
   combiners (adjacent pairs, stride-2 pairs, zipped pairs), and `select-keep` and `where-idx`
   share predicates.

3. **The `prefix-fold` family's rows are shaped as traces** [read]. Its given rows come from
   `make_prefix_1seq_inputs`: "12 rows containing prefix chains (), (a), (a,b), (a,b,c)". The
   route that reads such rows, `prefix-fold-endomap`, looks for rows whose input is another row's
   input less its last element. It was added in the same commit, at 74.5 points. The plan's
   standing measure of independence lists "the trace-shaped rows" among the four things the
   kernel should stop needing (§7.5). The held-out rows are ordinary draws, so the answers are
   honest; the route's reach on rows nobody shaped is not shown by this family, and no outside
   set has such rows.

4. **The guard's threshold stands between two populations that were measured first** [read].
   `*min-macro-conditional-evidence*` is 16 bits. The note gives where it came from: spurious
   conditionals on `1d-move-2p-dp` "have 4.4–9.8 bits locally", and stage-2 interval fills have
   "40–49 bits". Sixteen is a number between them. One population is the benchmark the arm is
   then scored on, the other is the Phase 3 suite. The form of the guard is general (§6.1); the
   constant is fitted, and the sweep says it matters [measured: `out/r12-mce8.txt`,
   `out/r12-mce32.txt`, `out/r15-mce8.txt`, `out/r15-mce32.txt`]. On the floor it hardly does: at
   8 and at 32 bits every verdict on `lifted` and DreamCoder is as at 16, LF250 loses one sound
   task at 32, and 1D-ARC is 178 sound and 28 impostors at all three. On the readings arm of
   1D-ARC it decides more than anything X7 added:

   | Margin | Sound | Impostors | Fit their family | `1d-fill` | `1d-hollow` | `1d-move-2p-dp` | `1d-denoising-mc` |
   |--:|--:|--:|--:|--:|--:|--:|--:|
   | 8 bits | 230 | 18 | 213 | 18 | 20 | 12 | 25, with 6 impostors |
   | 16 bits, as shipped | 195 | 20 | 177 | 7 | 3 | 10 | 20, with 11 |
   | 32 bits | 186 | 25 | 165 | 3 | 0 | 6 | 22, with 16 |

   The value chosen is not the best of the three on the set it was fitted to, and impostors fall
   as the margin falls. I did not run the Phase 3 suite at 8 bits.

5. **Stage 1 is a teacher's curriculum for 1D-ARC** [read]. The forty tasks of
   `charts-stage1.sexp` ask for the first position above zero, the last, the value at the first,
   and the count, on padded canvases. The gate's fallback generator, used when that file is
   absent, describes itself as "first/last nonzero index and span width". "Unseeded" in the
   README is true of programs: no term is given. It is not true of questions. Someone who knew
   what 1D-ARC needs chose them. That is a legitimate experiment in teaching, and the second
   audit called its result the one clean positive for reflection; it should be described as
   that. It also means the six folds of `1darc-xfer` play no part in what is learned: every fold
   reads the same stage-1 snapshot, and "whole-family holdout" there describes the scoring only.

6. **A general mechanism is gated on the record** [measured: §2.2]. The element at the current
   position becomes a chart coordinate only when a reading table is present. So a floor
   improvement is counted as transfer. This is smuggling in the other direction, from the kernel
   into the reflection column.

7. **What is clean** [read]. The harness passes no term to the kernel. Held-out rows are used only
   to score. Learning cells are added to the totals. The public sets are unchanged from the
   public gate, and `cold-p4` equals that gate's default search to the cell on all four.

## 4. Errors of omission

1. **No placebo and no constant column** [measured]. The second audit's rule for a reflection
   result was four columns: the floor, a placebo or constant, the arm without replay, the arm.
   The gate has the first, third and fourth. The two it lacks are the two that change the
   reading: a landmark no record produced matches the learned readings on `lifted`, and a
   constant matches the route policy in cells (§2.2, §2.3).
2. **The gate does not test the family column** [read]. Directive D5 made the count of 1D-ARC
   programs that fit their sibling tasks "the gated one". `x7.lisp` prints it and tests total
   cells.
3. **The record of what each task did is deleted** [read]. The work directory, with every arm's
   per-task rows and every snapshot of what was learned, is removed at the end of a run. The
   decomposition of §2 needed a patched harness to keep them.
4. **The public record was not re-recorded** [read]. `gates/results/public.txt` still compares
   with the record made at `7d60528`. The floor moved by 60 sound tasks on 1D-ARC in this commit,
   which is the largest result in it, and it is reported nowhere as a result of its own.
5. **The floor changes have no ablation** [read]. Pull-back witness, prefix fold, the pad as a
   hole, row constants and the guard all entered the default search together. D3 said "an overlay
   first". The prefix fold has a switch, and I ablated it [measured: `out/r12-nopf.txt`]:
   without it `lifted` is 99 sound for 360.7 million cells against 101 for 327.6 million, and
   DreamCoder, LF250 and 1D-ARC keep every verdict within 0.02% of their cells. So the route pays
   on the family whose rows were shaped for it (§3, item 3) and nowhere else. The pull-back
   witness, the pad hole and the row constants have no switch.
6. **Three tests of the plan's §7.4 are absent.** Attribution by ablation (item 3) is replaced by
   a formula. Explanation-based generalization (item 4) is not started. The memo "across jobs" is
   done by the harness, which seeds the root problems of training tasks by hand
   (`x7-seed-memo-from-train`); the kernel has no way to carry a memo from one job to the next.
7. **The gate reads a rebuilt record** [read]. `x7-merge-records` reconstructs each record from a
   summary. Constructs become one of two tags, and the requirement, `rows`, `context` and `bits`
   become placeholders; the steps are kept whole. The comment called the summary lossless (now
   corrected). The learners give the same result on it because they read none of those columns,
   which is finding 4 of §9.1.
8. **`sig` has no reader** [read]. See §9.1.
9. **A regression that no test covers** [measured: §9.5]. `build-vocabulary` signals an error on
   an empty library at this commit and did not at `d480ac7`. The cause is `build-vbundle` of
   `wake.lisp`, which is now called whether or not `*use-wake*` is set.
10. **Sensitivity of the new constants is not reported.** The commit adds at least these: 16 bits
   of evidence; `prior-cells` 50,000; multiplier caps 24 and 12; pseudo-counts 0.25, 1.0 and 4.0;
   calibration clamped to [1, 8]; confirmation floors 4,000 and 25 rows; Minton's 32 trials,
   500,000 cells, credit `max(50000, 4w, 2500·n·(s−4))`; a pad cell on a third of elements; row
   constants at 4 rows, three quarters of rows, 8 occurrences, a quarter of cells, size 4; landmark
   sizes 4 to 26 and rank `support · max(0.5, size − 1.5)`; memo at most 256 rows.

## 5. Errors of missed generality

1. **Replay, readings, landmarks and skeletons are one thing stored four ways** [read: §9.1].
2. **Landmarks are used through two hand-written operator lists** [read]. `(< = at)` on position
   problems and `(+ -)` on scalar ones, each to size 3, each with its own cell cap. A landmark
   that is useful under `min`, or as the length of a `tabulate`, or as an argument of a library
   function, is not reached this way.
3. **`reflect-skeletons` knows one construct** [read]. It parses `tabulate` at a root, with
   `atomic-coord-access-p` naming `at` and `try`. On the five suites the skeleton arm changes no
   verdict and 0.0%, 0.0%, 0.1% of cells [measured].
4. **The route policy is computed for every route and read for three** [read]. `reflect-policy`
   writes a multiplier for each `(path . route)` it has seen; the 1D-ARC snapshot holds
   `((nil . :leaf) . 12)` and `((nil . :project) . 8)`. `policy-route-multiplier` returns 1 for
   every route that has a wanted column. So the learned table can only change the three routes
   the hand list `(:fold :aggregate :select)` already names, which is what the second audit found
   and D4 was to remove. The list is still in `reflect-policy` and in `targetless-route-key-p`.
5. **Operator scope is keyed on the path alone** [read]. Whether `filter_pos` belongs in the bank
   depends on the rows. The key that carries that is `sig`.
6. **The scope deferral applies only with a library in scope** [read: `scope-deferring-p`], so
   on the three outside sets with no library the `op-order` arm is the floor to the cell on
   DreamCoder and LF250.
7. **Replay is tried at roots only** [read: `problem-has-replay-p`]. The plan's replay runs
   "every stored solution of the right type" wherever a problem of that type is posed.
8. **`term-in-active-scope-p` carries a hand list `(if gather tuple)`** of constructs a replayed
   term may use outside the grammar [read].
9. **Row constants cannot fire on a task of three rows** [read], so D7's "constants from the
   rows" does nothing on 1D-ARC, the set it was written about.

## 6. Mathematical soundness

### 6.1 The guard for conditionals [read]

`macro-conditional-supported-p` accepts a conditional ahead of size order when either of two
codes shows 16 bits of compression after one bit is paid for the choice of code. That is a
correct union bound over two tests, and it is a better form than a count of rows. Three remarks.

- In the second code the enclosing constructs are priced by `(least-bits (* 4 depth))`, a lower
  bound for a term of four nodes at each level. A lower bound on the price is an upper bound on
  the evidence, so where the true spine is longer the guard accepts more than its code allows.
  The spine is known (`problem-construct`), and its own bits could be used.
- The first code is the place in the order of search. The second audit showed that place can be
  small for a term that was put together from parts; the guard inherits that.
- The condition in `offer` that calls it has three levels of `and`/`or` with `*max-size*` and
  `*min-residual-rows*` reused as thresholds of other things. It took me several readings to see
  which conditionals stay strict.

### 6.2 "Simon and Kadane" [read]

Simon and Kadane's result is that alternatives should be tried in order of probability of success
over cost. The scheduler steps the route with the least predicted cost times a multiplier, so a
multiplier proportional to (calibration of the cost) over (probability) would be that rule. The
code computes

```
p   = (wins + w0) / (wins on the path by any route + 4 + spent / 50000)      w0 = 1, or 0.25 for (:fold :aggregate :select)
cal = clamp((spent + 50000) / (predicted + 50000), 1, 8)
multiplier = clamp(round(best p/cal on the path  /  this route's p/cal), 1, 24 or 12)
```

- `p` is not an estimate of a probability under any model I can state. Its denominator adds a
  count of wins by other routes to cells divided by a constant. A problem on which the route was
  tried and nothing won is not a trial.
- One ratio is used for every step of a route, however deep the route already is. The rule for
  steps is the chance that the next step wins, given that the earlier ones did not, over its cost.
- A route never seen gets `p` from the pseudo-count alone, so a targetless route that has not won
  gets at least four times the best route's wins plus one, and reaches the cap after two wins by
  anything else. In the 1D-ARC snapshot all three are at the cap of 12 at the root. In effect the
  learner outputs a constant larger than 4, which is why a constant matches it.

### 6.3 "Minton" [read, measured]

Minton's utility of a learned rule is its measured saving times its frequency, less its measured
match cost. `commit-minton-utility` records as cost only the cells of evaluating the item, not
the work of the problems posed because of it. As saving it credits, to every item that appears in
a solved task's answer,

```
max(50000, 4 · the cells this search spent, 2500 · rows · (nodes of the program − 4))
```

So a task that took ten million cells credits its items forty million saved. The docstring calls
this "counterfactual cell savings"; no counterfactual is run. Where the account acts it costs
[measured]: on LF250 `full` is 127 sound and 6,335.8 million cells against 128 and 6,292.0
without it; on 1D-ARC 194 sound and 23 impostors against 195 and 21, and with the built-in stage 1 182 and 27 against 196 and 23 (§2.4). The account is also kept across the tasks of a test fold, so what
is evicted depends on the order of the test tasks.

### 6.4 "Levin", "Orseau et al. 2018" [read]

`route-confirm-limit` shortens the confirmation of a held term by `4 / multiplier`, with floors
of 4,000 cells and 25 cells a row. Levin tree search orders nodes by cost over the policy's
probability and has a bound on expansions. Nothing of that bound is used or shown here. The
citation names a family of ideas, not what the function computes.

### 6.5 The problem memo [read, measured]

The key holds type, row count, sorted target and leaf columns, and scope. It does not hold the
problem's baseline, its bound variables, its depth, or whether it is projected, and outcomes
`:undetermined` and `:exhausted` are stored as well as solutions. Whether a problem is
undetermined depends on its baseline and on the budget it had. A solved hit is checked again by
`satisfies-p`; the other two are taken on trust. On 1D-ARC the memo arm changes one program and
the family count from 156 to 155 at the same sound count, so it is not transparent.
It is off by default, and outside its control cohort it changes 0.0% on four suites.

### 6.6 What is sound [read]

Learning is charged. Replayed and memoized answers are verified on the rows. No arm reads held-out
rows. The record's `spent` and `own` columns add up to the ledger on every task I checked. The
fix to the size shortcuts (D8, S3) is in: four routes no longer offer a term under a size it does
not have.

## 7. Attribution and documentation

| Where | What it says | What is the case |
|:--|:--|:--|
| `reflect.lisp`, header | "No search reads any of them yet." | Four routes and the scheduler read what the file computes. |
| `v2/README.md` line 233 | "No search reads a reader yet." | The same; line 19 of the same file says X7 passed. |
| `v2/Makefile`, `gates/x7.lisp` | "orthogonal 4-stage ablation" | Twelve arms, not orthogonal: `struct-noreplay` and `full` have Minton on, `full-nominton` has it off, so no pair isolates the structure without Minton (my arm `struct-nominton` does). |
| `gates/x7.lisp` | "Lossless per-task derivation record" | Lossy (§4, item 7). |
| `gates/x7.lisp`, README | "strict whole-family holdout" on `lifted` and `1darc-xfer` | By label on `lifted` (§3); no part in learning on `1darc-xfer`. |
| README | `struct-noreplay` on `lifted` is "cross-family chart/skeleton transfer" | A landmark no record produced does the same (§2.2). |
| README | `lf250` "saves −62.0M total cells ... while Minton utility accounting evicts 10 net-negative items" | Without the eviction the saving is 105.8M and one more task is sound. |
| README | "Simon–Kadane ... route policy"; `synth.lisp` "Levin confirmation limit"; "Minton" | §6.2 to §6.4. |
| `reflect-policy` docstring | "route multipliers across ALL routes" | Read for three (§5, item 4). |
| `reflect-scope-vectors` | comment: at least four problems | Code: three. |
| the note | `wake.lisp` "already in `v2/`" | New to git in this commit: 984 lines, 510 points. |
| README, kernel row | "22 `.lisp` files; 4,381 points" | Correct [measured]. It was 2,137 on 4 December. |
| `learned-skeleton-route` docstring | "(Suite C1, Phase 3 Module 3C)" | A kernel route documented by the suite it was written for. |

The note is otherwise a fair account of what was built, and it records your three rulings in your
words.

## 8. Sag from the plan

| The plan (`plan_v2c.md`) | Built | Measured here |
|:--|:--|:--|
| §11.2 X7 gate: "a measured reduction in work on problems not used to collect the counts" | Passes on total cells of one suite with no fewer sound tasks | The counts reduce cells on tasks sound both ways by 1.17 times on `lifted`, 1.03 on DreamCoder, 1.01 on LF250 |
| §7.4 (1): replay "reads the library of stored solutions" | A separate table and route, at roots | Pays on repeats: the control cohort, and sixteen twins in `lifted` |
| §7.4 (1): the memo "holds across branches and across jobs" | Across branches; across jobs only as seeded by the harness; off by default | 0.0% outside its control |
| §7.4 (2): counts "adjust the order that the verb tables give" | Counts order operators with no verb tables in the arm; the gate builds no vocabulary | Name prices by use cost 11% to 36% and 5 to 14 sound tasks |
| §7.4 (3): "Re-run a held-out set with one learned thing removed, and keep only what pays" | A credit formula | Costs where it acts |
| §7.4 (4): explanation-based generalization | Not started | |
| §7.4: "a table from problem labels to the move that succeeded" | Tables keyed on the path; `sig` unread | |
| §7.2: refinements ranked "by the labels of the problem and by a table for each construct" | A constant 4 for three routes, or the learned integer | Matched in cells by the constant 8 |
| §7.2: "A search reads; the kernel's own questions write" | Kept: no learner runs inside a search. Minton's account is the exception, updated between the tasks of a test fold | |
| §7.5: an entry "is accepted by utility ... under ablation" | No entry is written | |
| §7.5: stop needing "the trace-shaped rows" | A route for prefix-chain rows, and a family of such rows | |
| §10, risk 6, and D12: a budget for each mechanism set in advance | None was set | +946 points; §10 |
| D2: remove X9 code with no caller | Your ruling: keep in tree for ablations | 143 points, and now `wake.lisp` at 510 |
| D3: the coordinate as a wanted column, "an overlay first" | In the kernel directly | Gate met: `1d-move-3p` is 47 of 50 on the floor. No overlay or ablation was kept |
| D4: the constant 4, then one ratio with a gate of 1.3 times on LF250 and DreamCoder "or stop" | The ratio, kept and on by default | 1.01 and 1.03 |
| D5: four columns, family column gated on 1D-ARC | Three columns; family column printed | §4 |
| D6: above 151 sound, at least 132 fitting their family, at most 21 impostors | `full`: 194, 176, 23 | Fails on impostors by its letter. The readings alone pass: 195, 177, 20 |
| D7: no zero as ground | Pad as a hole; constants from rows | Row constants cannot fire on three rows |
| D8: acceptance contracts | Done (S2, S3, S5) | |
| D9: an exact account for each stored item | A formula | §6.3 |
| D11: test the wake store before it lands | Landed, off by default, 510 points | X4 at this commit: 306 sound, 3 impostors, 1,260.6M cells with it; 303, 2, 1,360.7M with the deferral (arm 6). It breaks `build-vocabulary` on an empty library, and with learned entries on DreamCoder it costs more than no vocabulary (§9.5) |
## 9. The store and its execution: what reflection can and cannot build today

You asked whether reflection can build components of the search itself, whether the kernel can use
the library to guide the search it is doing, whether the vocabulary is already a case of this, and
whether a gap between what is stored and what is executed is why reflection has paid less than
intended. This section answers from the code and from three sets of measurements. The short
answers:

- **The gap is real, and it is in the readers, not in the store.** Reflection as built writes
  nothing to the library. It writes six side tables, each read by code written for that table
  [read: §9.1]. On 1D-ARC the five terms that reflection holds reach 17 more sound tasks through
  the reader built for them, and 102 to 105 more when the search is simply given them as
  ordinary symbols [measured: §9.3].
- **The kernel cannot yet use the library to guide a search.** A library entry enters a search
  one way: as an operator to enumerate, on every problem. That is a tax on every problem that does
  not need it. One inert entry costs a fifth of the speed on tasks solved both ways, by the
  median, and five useful ones cost a factor of 2 to 16. On the list sets, where the learned
  entries are not what the tasks need, the tax loses 3 to 27 sound tasks [measured: §9.3].
- **The vocabulary is a learned component of the search, and it does not close this gap.** It is
  found by the kernel's search and executed inside later searches, which is the kind of thing you
  mean. Put to this use it changes nothing: with the vocabulary's deferral on, the learned
  entries cost 0.34 on DreamCoder against 0.35 without, and with the wake store 0.19
  [measured: §9.5].
- **What is missing is a choice of what is in scope, made from the problem's own data.** A perfect
  chooser between "entries in scope" and "not" keeps every gain and no loss: 295 sound on 1D-ARC
  against the floor's 178, and no task lost on DreamCoder or LF250 [measured: §9.4]. The record
  has the column for the key (`sig`) and nothing reads it.
- **A learned policy over routes is the wrong place to look.** Routes cost nothing themselves. 95%
  to 100% of all cells are spent enumerating, most of them on tasks that return no program, and a
  perfect chooser of routes and sub-problems could save a factor of 1.3 to 2.6 on solved tasks,
  which is about one node of reach [measured: §9.2].

### 9.1 What is stored, who writes it, and who executes it [read]

| Store | What an item is | Written by | Executed where | Keyed on |
|:--|:--|:--|:--|:--|
| `*library*` and the operator table | a named function: a term with parameters, with origin, work and evidence | a file, or a gate's ladder; no learner of X7 | bank enumeration, as an operator; one aggregate route for each function | type |
| `*solvers*`, `qsolver` | an inverse: a term over the result and the known arguments, with its guard | `reorient`: enumeration by class on the operator's own table | the inverse row of a requirement (`read-class`); the clique route | operator, argument |
| `*vocabulary*` | a word: a small term with a table from its value to a label; a verb table for each operator and word | `build-vocabulary`: words chosen among all small terms by bits told, tables by one group-by on probe rows | before a candidate is evaluated (`labels-reach-p`); the wake store; the `sig` column of the record | operator, word |
| laws, dual charts | two terms in one class | the collision engine | the law route (off by default) | class |
| `chart-readings` | a term with places `$0..`, under a path or under `:landmarks` | `reflect-readings`: sub-terms of accepted answers | `chart-route`: evaluated on the problem, then projected onto; two special expansions over `(< = at)` and `(+ -)` | path, or global |
| `learned-skeletons` | a `tabulate` skeleton with element holes | `reflect-skeletons` | `learned-skeleton-route` | element type |
| `replay-programs` | a whole answer with places | `reflect-replay` | `replay-route`, on root problems | return type |
| `route-policy` | integer multipliers for `(path . route)`; operator vectors for `(:ops . path)`; `:seen-scope`; `:name-counts` | `reflect-policy`: a formula over counts | the scheduler's cost of a step; the order of operators in a bank; the price of a name | path |
| `problem-memo` | a problem's canonical columns, with its outcome | `step-problem` | `step-problem`, on an exact key | hash |
| `item-utility` | cells spent on an item and a credit | `commit-minton-utility` | eviction of readings and skeletons | item |
| `extra-constants` | integers that recur in a task's rows | `extract-recurring-int-constants` | leaves of the task's banks | task |

Four things follow from the table.

1. *Reflection writes nothing a generic reader reads.* `define-entry` is called by the library
   loader and by two gates, and by no learner. The three stores that have a general reader (the
   library, the solvers, the vocabulary) are written by other parts of the kernel. X7's tables
   are each read by code written for that table: 387 points of `synth.lisp` read what the 345
   points of `reflect.lisp` write (§10).

2. *Three of the side tables hold the same kind of thing, and it is the kind the library holds.*
   A reading, a replay program and a landmark are each a typed term with typed places. On the
   1D-ARC arm the same five terms are stored twice, once under `:landmarks` and once under
   `:replay` [measured: the snapshot `out/r1/1darc-xfer-full-f0.snap.sexp`]:

   ```
   (at (where (length $0) (lambda (v0) (< 0 (at $0 v0)))) 0)              ; first position above zero
   (try (at (where ...) 0) (length $0))                                   ; the same, or the length
   (fold -1 (lambda (v0 v1) v1) (where (length $0) (lambda (v0) (< 0 (at $0 v0)))))   ; last such position
   (fold 0 ...)                                                           ; the same, or 0
   (at $0 (at (where ...) 0))                                             ; the value there
   ```

   These are the answers of the forty stage-1 tasks. Each is a function from a sequence to an
   integer with a meaning worth a name, an origin, a cost and evidence: an entry of `library.lisp`
   in every field. Replay itself has two implementations, `replay-route` over `replay-programs`
   and the `:replay` branch of `determining-chart-level1` over readings that equal the target.
   There are also two schemes for a term with places, `$k` for readings and `%Mk` for the memo.

3. *What the kernel does with a stored term is fixed in Lisp, table by table.* A landmark is
   pulled back to a position space and combined with the index by exactly `(< = at)`, to size 3,
   under a cap of `min(50000, 40n)` cells; on a scalar problem it is combined by exactly `(+ -)`.
   A skeleton is tried only as a `tabulate` with `at` or `try` as its element access. A replay
   program is tried only at a root. None of these uses was learned, and none is open to the
   next kind of stored term without another function.

4. *The policy's keys do not include the problem's data.* Every policy entry is keyed on the
   chain of constructs above the problem. The record has a column made for the other key, `sig`,
   which holds the types of the problem and three bits for each of six words of the vocabulary
   (the target's label is constant; it is never zero; it equals the leaf's label row for row).
   `problem-signature` computes it and charges for it on every problem. No learner reads it. The
   plan's sentence for a learned policy is "a table from problem labels to the move that
   succeeded" (§7.4), and its rule for ranking refinements is "by the labels of the problem and by
   a table for each construct" (§7.2). The column is written and the table was not built. The
   gate's own harness shows how little of the derivation space the learners use: it rebuilds each
   record from a summary in which `rows`, `context`, `bits` and the requirement are replaced by
   placeholders, and every learner gives the same result.

### 9.2 Where the cells go [measured]

`oracle.lisp` runs the default search with the record on and adds up the cells of each step
(the step's own cells, less its children) by route. It also adds up the steps that lie on the
answer: steps of a problem whose answer is part of the program returned, taken by the route that
gave that problem its answer. Everything else is work that a chooser of routes and sub-problems
with perfect foresight would not have done.

| | `lifted` | DreamCoder lists | LF250 | 1D-ARC |
|:--|--:|--:|--:|--:|
| Tasks; tasks that return a program | 120; 103 | 217; 177 | 250; 132 | 900; 206 |
| Cells, in millions | 327.6 | 1,346.4 | 6,397.8 | 13,973.1 |
| of them on tasks that return no program | 58.7% | 81.9% | 86.5% | 97.8% |
| Cells in steps of the leaf route (enumeration and comparison) | 94.7% | 99.6% | 99.8% | 100.0% |
| On tasks that return a program: cells on the answer | 23.4% | 19.4% | 38.7% | 38.2% |
| the same as a factor: all cells over cells on the answer | 4.3 | 5.1 | 2.6 | 2.6 |
| the factor with the confirmation rule kept (a held term is confirmed for as long as it took to find) | 2.1 | 2.6 | 1.3 | 1.3 |
| Median of the factor over tasks | 10.7 | 6.6 | 6.0 | 5.1 |
| Problems posed for each task; of them on the answer | 17.3; 1.3 | 6.9; 3.2 | 11.0; 3.9 | 5.5; 3.1 |
| Growth of the root's enumeration from one step to the next | 2.4 | 1.9 | 2.7 | 2.2 |

Three readings.

- *Total cells is the wrong yardstick for a policy.* Between 59% and 98% of the cells of a suite
  are spent on tasks that end with nothing, at full budget. No ordering changes those cells unless
  it solves the task, and then one task moves the total by the whole budget: on `lifted` one task
  is 4.6% of the suite. The gate's "measured reduction in work" is on that total. The column that
  measures a policy is the one the table already prints beside it, cells on tasks sound in both
  arms.
- *The headroom for a chooser of routes is small.* On solved tasks the bound is a factor of 2.6
  to 5.1 in sum, and half of that is the confirmation rule, which no policy touches. The learned
  route policy reaches 1.08, 1.03 and 1.01 (§2.2, §2.3). The bound is generous: several routes
  read a bank that the leaf route's steps filled.
- *The work is enumeration, and enumeration grows by a factor of 2 to 2.7 for each node of the
  answer.* Routes other than `:leaf` and `:project` have no cells of their own worth counting.
  What a route does is choose which bank is enumerated. So a saving by a factor `k` buys
  `log k / log 2.4` nodes of reach: the perfect chooser of routes buys about one node. A stored
  term of ten nodes that the search can use as one symbol buys nine. That is why the things that
  solved tasks in this audit and the last were all changes of what the search can name or of the
  space it works in: the changes to the floor (60 more 1D-ARC tasks with no reflection; the
  pull-back of D3 wins the root on 145 of the 206 programs returned), the landmarks of stage 1 (§9.3), and the element at the current position as a
  chart coordinate (§2.2). The things that only ordered work solved none or one: operator order,
  the route policy, name prices, Minton's eviction.

### 9.3 Five stored terms, six ways to hand them to a search [measured]

The five landmarks of stage 1 were given to the search on 1D-ARC in each of the ways below. The
terms are the same in every row. Only the reader changes. Columns as in §2.4; "both ways" is the
speed-up on tasks sound in the arm and on the floor, in sum (the gate's column) and as the median
over those tasks.

| How the five terms reach the search | Sound | Impostors | Fit their family | Cells | Both ways: sum | median |
|:--|--:|--:|--:|--:|--:|--:|
| Not at all: the floor | 178 | 28 | 156 | | 1.00 | 1.00 |
| As chart readings, the reader built for them (`lm-only`) | 195 | 20 | 177 | −4.2% | 0.83 | 0.15 |
| the same, with the guard for conditionals at 8 bits in place of 16 | 230 | 18 | 213 | −9.6% | 0.83 | 0.15 |
| As library functions, by `define-entry` (`lm-lib`) | 280 | 24 | 267 | +2.9% | 0.26 | 0.06 |
| As library functions and as chart readings (`lm-both`) | 261 | 20 | 247 | +2.0% | 0.33 | 0.08 |
| As library functions, with the vocabulary's deferral (`lm-lib-vocab`) | 280 | 24 | 267 | +2.9% | 0.26 | 0.06 |
| **Computed forward on the task's rows and given as columns (`lm-col`)** | **283** | 26 | **249** | −10.5% | 2.72 | 0.51 |
| Placebo, one reading `(at $0 0)` | 178 | 28 | 156 | +0.4% | 0.89 | 1.00 |
| Placebo, one library function `(at $0 0)` | 178 | 27 | 156 | +0.4% | 0.87 | 0.79 |
| Placebo, one column `(at $0 0)` | 173 | 26 | 155 | +1.1% | 0.67 | 0.79 |

`lm-col` is the forward reader as an overlay, with the kernel unchanged. For each landmark and
each binding of its places to the task's parameters by type, the harness evaluates the term on
the given rows. A column that has a value on every row and is not constant is added to the task
as one more parameter. The kernel's made-up rows compute it the same way, so it is never a free
input. The program found is rewritten on the task's own parameter, with each column's name
replaced by its term, and then scored on the held-out rows like any other program. Of the 900
tasks, 176 return a program that uses a column. One caution on the overlay: the kernel does more
with a parameter than it would with a leaf of a bank (it poses routes on it, and it prices it at
one node), so the costs below are an upper bound for a leaf and the gains may be too.

The same was done on the list sets, where the landmarks are whatever each fold's training tasks
gave (four or five terms on DreamCoder, seven to nine on LF250, none or one on `lifted`; on LF250
they are the last index, its neighbour and the last element).

| | DreamCoder lists | LF250 | `lifted` |
|:--|--:|--:|--:|
| Floor | 170/7 | 126/6 | 101/2 |
| Chart readings (`lm-only`) | 170/7, +1.3% (0.93) | 128/6, −2.0% (1.08) | 103/2, −11.1% |
| Library functions (`lm-lib`) | 167/4, +35.4% (0.35) | 114/7, +12.0% (0.43) | 101/2, +2.1% |
| Library functions with the vocabulary's deferral | 167/4, +35.9% (0.34) | 114/7, +12.1% (0.43) | 100/2, +2.0% (1.00) |
| Library functions with the wake store | 166/4, +59.3% (0.19) | | |
| Columns (`lm-col`) | 158/1, +56.5% (0.24) | 99/1, +18.7% (0.46) | 100/2, +3.5% (0.92) |
| Placebo column | 166/10, +16.4% (0.81) | 106/7, +10.5% (0.45) | 103/1, −7.6% (1.07) |

### 9.4 What the two tables say

1. **On 1D-ARC the reader was the limit, and the content was not.** The chart reader gets 17 tasks
   out of five terms that are worth more than 100. In all 129 sound programs of `lm-lib` that call
   an entry, the entry is applied to the task's parameter and to nothing else. So what the search
   needed was the value of each entry on the task's own input, as something it could name anywhere
   in a program: as a bound in a comparison, an offset, a value to write. The chart reader offers
   the value only as a coordinate to project onto, and combined with the index by `(< = at)`.

2. **The two readers do not compose.** With the entries in the library and in the reading table,
   `1d-move-2p-dp` falls from 30 sound to 5. Each reader was tuned alone.

3. **The guard for conditionals limits the chart reader more than its content does**: 230 sound at
   8 bits, 195 at 16, 186 at 32, and impostors fall as the margin falls (§3, item 4).

4. **Anything the search can name is a tax on every problem.** By the median over tasks sound
   both ways on 1D-ARC, one inert reading costs nothing, one inert library function 21%, and one
   inert column 21%. Five useful ones cost a factor of 2 as columns and 16 as functions on the
   tasks that needed none of them. The sum hides this where a few tasks gain a great deal:
   `lm-col`'s 2.72 in sum is a median of 0.51, with 147 of 166 tasks slower.

5. **Where the stored terms are not what the tasks need, the tax loses tasks.** On DreamCoder and
   LF250 the folds' landmarks, read as functions or as columns, cost 3 to 27 sound
   tasks. Read as chart coordinates they lose no task and cost about 1% of cells, because that
   reader uses a term only when it helps to determine the target. That is the one thing the special reader does that the
   general ones do not, and it is a form of the missing piece: a test on the problem's data that
   decides whether a stored term is offered.

6. **Choosing what is in scope, task by task, is worth far more than choosing a route.** Taking
   for each task the better of the floor and `lm-col` gives the bound for any such rule
   [computed from the kept rows: `dovetail.py`]:

   | | 1D-ARC | DreamCoder | LF250 |
   |:--|--:|--:|--:|
   | Floor (sound/impostors, cells) | 178/28 | 170/7 | 126/6 |
   | Entries in scope on every task (`lm-col`) | 283/26, −10.5% | 158/1, +56.5% | 99/1, +18.7% |
   | **The better arm for each task (bound)** | **295/23, −11.5%** | **170/3, +3.8%** | **130/6, −3.0%** |
   | Both run side by side under the one budget, equal shares (estimate) | 271/25, −6.9% | 168/7, +25.8% | 114/6, +5.4% |
   | the same, the widened search taking one step in five | 224/16, −1.9% | 170/7, +15.6% | 118/7, +3.4% |

   Running both side by side, which is what the scheduler would do with a widened problem as one
   more route, keeps most of the gain on 1D-ARC and still loses tasks at the edge of the budget on
   the list sets. A fixed share does not replace a choice.

### 9.5 Is the vocabulary an instance? [read, measured]

Yes, with the solvers, and it is the best one in the kernel. Compare it with X7's learners on the
plan's own terms.

| | Vocabulary (X4) and solvers (X2) | X7's learners |
|:--|:--|:--|
| How an item is found | by search: words are chosen among all small terms by the bits they tell; a solver is enumerated by class against an exact target | by a fixed formula over counts, or by copying sub-terms of answers |
| What the item is | a term, run by the same evaluator as a program, and a table | a number, an ordered list, or a term with places |
| Where it acts | inside enumeration, before a candidate is evaluated | at the scheduler, at the order of operators, or in a reader of its own |
| What it is keyed on | the data: labels of the argument and the target, row by row | the path of constructs; no data |
| Grade of knowledge | tested, with a fallback that does not use it | none stated; Minton's account is a formula (§6.3) |
| Whose questions wrote it | the kernel's own, on probe rows, between tasks | the harness, after a pass over training tasks |

At this commit X4 itself gives [measured: `out/x4.txt`]: the default comparison 300 sound, 3
impostors, 1,463.5 million cells; with the vocabulary's deferral 303, 2, 1,360.7 million; with the
wake store 306, 3, 1,260.6 million. So on a battery of compositions of 51 library functions the
vocabulary saves 7% and the wake store 14%.

It is not general in four ways, and the fourth is measured.

- It describes single values and single operators. It says nothing of a construct (`tabulate`,
  `where`, a projection) or of a whole problem.
- Its tables are read in one place, the test before a candidate is evaluated.
- Its words are chosen for one question: how well an operator's result label follows from its
  argument labels. A table for moves needs words chosen for another: how well the outcome of a
  move follows from the labels of the problem.
- It does not select among entries by the problem. With the learned entries in the library and
  the vocabulary built over them, DreamCoder costs 35.9% more cells against 35.4% without the
  vocabulary, and on 1D-ARC and LF250 every verdict is the same with it and without it (280/24
  and 114/7). The wake store makes DreamCoder's cost 59.3%.

And one defect [measured: `dbg_vocab` in the appendix]: at this commit `build-vocabulary` signals
an error when the library is empty ("Invalid index 0 for (simple-vector 0)", in `build-vbundle`,
which `wake.lisp` added and `build-vocabulary` now always calls). At `d480ac7` it returned a
vocabulary. So no vocabulary can be built on DreamCoder, LF250, SyGuS or 1D-ARC as the public
gate runs them, with `*use-wake*` on or off. No test covers it.

### 9.6 What to build: two readers and a table, on the store we have [proposal]

I do not think a new kind of store is needed. The library's entry has the fields, and the record
has the rows. What is missing is a writer, a second reader, and the table that decides when the
reader is used.

**(a) A writer: reflection adds entries.** `reflect-readings` already finds the terms. What it
finds goes to `define-entry` with origin, work and evidence, in place of three side tables. An
entry then gets, with no further code, what the agenda of §7.5 gives every entry: verb tables,
an inverse by `reorient` where it has one, a price by use, laws by collision.

**(b) A forward reader: an entry is evaluated on the problem and its value is a leaf.** When a
problem is posed, each entry whose parameter types bind to the problem's variables is evaluated on
its rows, and the column of values joins the bank as a leaf that carries its term and its price.
This is `eval-readings-on` with the library as its table, and `lm-col` is its overlay. Three
things differ from the overlay and should be settled by experiment: the price of such a leaf
(the overlay charges one node, a library call two, and the size-order rule is sensitive to it);
whether the leaf is lifted into sub-problems as parameters are; and binding, which should follow
the proximity rule you set out for lifts. The tests the kernel already applies to a column then
apply to these with no table-by-table code: equal to the target (the answer, which is replay);
with others, determining the target (project, which is the chart route); few-valued (a label);
a known argument of an operator with an inverse (`read-class`). The element at the current
position is one more such column on a position space (§2.2).

**(c) A table for scope, keyed on the problem's labels.** For each problem the record already
holds `sig`, and it can hold which entries the answer used. A table from the labels of a problem
to the entries that were used in its answer is `tally` over two columns of the record. It is the
plan's "table from problem labels to the move that succeeded", with "offer this entry" as the
move, and it is a verb table for entries in the same sense as the vocabulary's verb tables for
operators. Which words to key it on is the question `build-vocabulary` answers already: choose
the words that tell the most bits of the outcome. The columns of (b) are candidates for those
words: whether an entry has a value on a problem's rows, and whether that value varies, are
labels of the problem that cost one evaluation. This is where the kernel would use the library to
guide its search, and §9.4 bounds what it is worth.

**(d) Acceptance of an entry is the plan's: by ablation.** An entry stays if a held-out set costs
more without it. The harness exists in the gate (a fold with one item removed). It replaces
`commit-minton-utility`, whose credit is not a measurement and which evicts the entries that pay
(§2.4, §6.3).

**(e) Routes from entries, later.** A route is a construct with a hole and a law that turns a
requirement on the whole into a requirement on the hole. An entry with a parameter of function
type is the construct, and `reorient` applied to its hole is the law: "Library functions get
theirs by reorientation, not by hand" (§7.5). The kernel has no parameter of function type, and
that is the one extension of the term language this asks for. I put it last because nothing
measured here shows it would pay: the learned skeleton route changes no verdict on five suites,
and at a root the routes that win are few (on 1D-ARC the pull-back 145 times, `scan` 51,
`tabulate` 10).

**Recursion and cost.** The plan's rule holds all of this: "A search reads; the kernel's own
questions write." None of (a) to (e) starts a search inside a search.

- The forward reader evaluates terms. Its cost on a problem is at most the sum over entries of
  rows times the entry's work. The cost that matters is the one measured in §9.3, the growth of
  every bank by each leaf, and (c) is what bounds it: an entry that the table does not admit is
  not evaluated.
- The writer and the tables are built between tasks, on the agenda, each as a bounded problem
  with a budget account.
- A search for a better key is a task whose rows are problems. Its record has one row for each
  problem it poses, some thousands of times fewer than the cells it read. So each level of
  reflection is smaller than the one below by that factor, and a second level is only worth its
  cells if the first paid. Stop at the level that does not.

**What this does not show.** The five terms on 1D-ARC are the answers to a teacher's questions
(§3, item 5). The measurement says the reader works when the store holds the right things. It
does not say reflection finds the right things unaided: on the list sets, what it found is of
little use however it is read. And the programs found through columns are more often particular
to their task: on `1d-scale-dp` 32 are sound and 3 fit their family (26 of 34 through the
library), and on `1d-fill` none of 5 does.

### 9.7 Experiments, in order, each with a gate set in advance [proposal]

Each is an overlay on a frozen snapshot first, scored with the columns of §2 (floor, a placebo or
constant, the arm without replay, the arm, and on 1D-ARC the family column), with impostors
beside every gain.

| | Experiment | Gate | Budget in points |
|:--|:--|:--|:--|
| S1 | The element column on position spaces with no reading table: `(at xs i)` offered as a chart coordinate wherever a problem's space is the positions of `xs`. | On `lifted`, within one sound task and 2% of cells of `placebo-first`; no more impostors and no fewer sound tasks than the floor on DreamCoder, LF250, SyGuS, 1D-ARC and X4. | at most +10, and `position-element-partners` loses its gate on readings |
| S2 | The forward reader in the kernel: an entry's column as a leaf with its term and a price. Landmarks and replay programs entered by `define-entry`. Sweep the price over 1, 2 and the entry's own bits. | On 1D-ARC at least `lm-col`'s sound and family counts with no more impostors; the replay control at its 2.5 times; then `replay-route`, `reflect-replay`, the reading tables and both landmark expansions are removed if the chart route over these columns reproduces `lm-only` on LF250. | net negative: at least 100 points removed |
| S3 | The table for scope: `sig` extended with the two labels of each entry's column, a tally to the entries used, entries offered only where the table admits them. | On DreamCoder and LF250 no fewer sound tasks and no more impostors than the floor, within 5% of its cells; on 1D-ARC at least nine tenths of `lm-col`'s gain. The placebo: the same table with its keys shuffled. | at most the 57 of the counts it replaces |
| S4 | Acceptance of an entry by ablation on held-out families, in place of `commit-minton-utility`. | The entries kept do at least as well as all entries on a third set. | at most the 60 it replaces |
| S5 | The guard's margin, swept over 4, 8, 16 and 32 bits on the Phase 3 suite and the four public sets, with and without entries. | Report only; then choose one value on sets not used for the report, or derive it. | 0 |
| S6 | A parameter of function type, so that a skeleton is an entry and `reorient` gives its hole a splitting law. | The skeleton suite's held-out families at the recorded result with `learned-skeleton-route` removed; some gain on an outside set, where skeletons now give 0.0%. | net negative |

**What would falsify the section.** If S2 in the kernel does not reproduce the overlay, the
overlay's parameters were doing something a leaf does not, and that should be named. If S3's
table does no better than its shuffled placebo, the labels do not carry the choice, and the next
thing to try is the chart reader's own test (does the column help to determine the target) as the
admission rule for a leaf.
## 10. Complexity, by mechanism, beside what each was measured to give

The commit adds 945.5 points: 3,435 to 4,380.5 by `measure_complexity.sh v2/`
[measured: `cc_x7.py`].

| Mechanism | Points added | Default | What it gave on sets it was not written with [measured] |
|:--|--:|:--|:--|
| X7 (1) Guard for conditionals | 8 | on | On the floor no verdict moves between 8 and 32 bits but one LF250 task. On the readings arm of 1D-ARC the value decides 44 sound tasks, and 16 is not the best of the three tried |
| X7 (2) Replay: route and learner | 52.5 | on | 0.0% on three outside sets; 2.5 times on a repeated function |
| X7 (3) Problem memo | 81.5 | off | 0.0% on four suites; one program changed on 1D-ARC |
| X7 (4) Counts: route ratio, scope vectors, name counts | 56.5 | on | 1.03 and 1.01 times on the list sets, one impostor more on LF250 and on 1D-ARC; 1.12 to 1.18 on `lifted`, where a constant matches the route half in cells |
| X7 (5) Minton's account | 59.5 | on | One sound task fewer on LF250; one fewer and two impostors more on 1D-ARC; fourteen fewer with the built-in stage 1 |
| Readers of readings and skeletons, rewritten | −7 | | The landmarks are the one learned thing that gains verdicts outside (§2.3, §2.4); skeletons 0.0% |
| Shared wiring (`step-problem`, `add-sequence-routes`, `solve-task`) | 40.5 | | |
| Prefix fold | 74.5 | on | 2 sound tasks and 9% of cells on `lifted`, in the family whose rows are prefix chains; no verdict and under 0.02% of cells on DreamCoder, LF250 and 1D-ARC |
| Pull-back witness (D3) | 43.5 | on, no switch | Not ablated. The floor on 1D-ARC went from 118 sound to 178 in this commit, and the pull-back wins the root on 145 of the 206 programs returned |
| Pad as a hole, row constants (D7) | 20 | on, no switch | Not separable here |
| `wake.lisp` and its hooks in `store.lisp` | 519.5 | off | X4 at this commit: 306/3 and 1,260.6M cells with it, 303/2 and 1,360.7M with the deferral. It breaks `build-vocabulary` on an empty library |
| Dual charts, fit sizes (D8) | −3.5 | | |

X7's own five mechanisms are 258 points and their wiring about 40. Of those, 141 (the memo and
Minton's account) gave nothing or a loss on every set, 52.5 (replay) pay only on a repeated
function, and 56.5 (the counts) pay where a library of 51 functions is in scope. The one change in
this commit that moves verdicts on an outside set by a mechanism of general form is to the floor,
and it is not reflection.

At HEAD the six side tables of §9.1 are read by 387 points of `synth.lisp` (reading tables 117,
memo 82, skeleton route 64, Minton 46, replay 42, policy 37) and written by the 345 points of
`reflect.lisp`. `library.lisp` is 6 points. The overlay that reaches 283 sound on 1D-ARC is about
80 lines of harness and reads the landmarks through no reader in the kernel.

## 11. Directives I would give [proposal]

These wait on you. None has been applied.

1. **Say what X7 showed.** In `v2/README.md`: replay recalls a repeated function at 2.5 times;
   counts over a 51-function library give 1.12 to 1.18 times on tasks sound both ways and 1.01 to
   1.03 with no library; the Phase 3 landmarks carry every verdict gained on an outside set; the
   memo, the skeletons and Minton's account gave nothing or a loss. Take out "cross-family
   chart/skeleton transfer" for `lifted`, "strict whole-family holdout" for `lifted` and
   `1darc-xfer`, "unseeded", and the attributions of §7 that the code does not carry.
2. **Mend the regression in `build-vocabulary`** (§9.5): it should build on an empty library as
   it did at `d480ac7`, and a test should say so. Whether `build-vbundle` runs at all with
   `*use-wake*` off is yours to decide with the wake store's place.
3. **Move the element coordinate to the floor** (S1 of §9.7), as an overlay first, scored on
   every set. It is the gain on `lifted` and it needs no record.
4. **Build the forward reader and the table for scope** (S2 and S3), and stop adding side tables.
   Reflection's terms go to the library; an entry's value on a problem is a leaf; a table over
   the record's labels decides which entries are offered. The overlay's 283 on 1D-ARC is the
   figure to reproduce, and the list sets with no task lost are the gate.
5. **Take out what did not pay, or park it outside `v2/`**: `commit-minton-utility` and its
   wiring (60 points), in favour of the ablation harness the plan names; the problem memo (82),
   until a suite with repeated sub-problems shows a gain with the key mended (§6.5); the learned
   route ratio (about 30 of the 57), by D4's own gate, leaving the constant and the operator
   order; the learned-skeleton route (64), which changes nothing on five suites. You ruled on 10
   December to keep experimental subsystems in the tree for ablations. These are the ablations.
6. **Make the gate test what it should.** Add the placebo and the constant as arms. Test the
   speed-up on tasks sound both ways and, on 1D-ARC, the family column and the impostor count, in
   place of total cells. Report the median beside the sum. Keep the per-task rows and the
   snapshots. Split LF250 by its family labels. Re-record the public floor at this commit.
7. **Rebuild `lifted`**: no function equal to one in another family; folds by cluster; either
   drop the prefix-chain rows or say that the family is a test of rows shaped for one route.
8. **Sweep the guard's margin** (S5) before the next result that depends on it, and report the
   floor and the arm at each value.
9. **Give the pull-back witness, the pad hole and the row constants a switch each**, and ablate
   them on the four public sets, so that the largest result of this commit has a measurement of
   its own.
10. **Set a budget in points for each of these before it is written** (D12 of the second audit).
    Mine are in the table of §9.7.
11. **Mend the documentation** listed in §7.
### Applied since, at your request (11 December, working tree, not committed)

The defects that needed no decision are mended. The text above describes `bbdb48c` and is left
as written.

| What | Where | Check [measured] |
|:--|:--|:--|
| `build-vocabulary` on an empty library (directive 2, in its smallest form). A kind of which no value was labelled had one state and no tuple; it now has one tuple of unknown labels, which constrains nothing. `build-vbundle` is still called whether or not `*use-wake*` is set: that part is yours. | `wake.lisp`, `kw-build-kind-tuples` (+1.5 points: 4,380.5 to 4,382) | The call returns a vocabulary. X4's `early`, `tentative` and `wake` arms are equal to the cell before and after (1,463,503,197; 1,360,655,813; 1,260,611,842). DreamCoder's floor is equal to the cell, and it now runs with a vocabulary and the deferral (170/7, +1.1%). |
| A test for it: `test-a-vocabulary-is-built-with-no-library` | `tests/phase4.lisp` | Fails on `bbdb48c` with the error of §9.5, passes now. 119 tests, 42,372 checks, 0 failures. |
| Header: "No search reads any of them yet" | `reflect.lisp` | Says which readers a search reads. |
| "No search reads a reader yet"; test and complexity figures | `v2/README.md` | |
| Scope vectors: comment said four solved problems, code says three | `reflect.lisp` | Comment follows the code. |
| `reflect-policy`: "across ALL routes" | `reflect.lisp` | Adds that the multiplier is read for target-less routes only. |
| `commit-minton-utility`: "counterfactual cell savings" | `synth.lisp` | States the formula, and that no search is run without the item. |
| "Lossless per-task derivation record" | `gates/x7.lisp` | Says what the summary keeps and what is replaced. |

Left alone because each is a choice: the wording of X7's result in the README, "orthogonal"
(the switches are independent; the arms are not a full crossing), the names "Simon and Kadane",
"Levin" and "Minton", the suite named in `learned-skeleton-route`'s docstring, the memo's key
(mend or park, §6.5), and everything else in the list above.

One correction to this report came out of that work. §4 item 7 and §9.1 item 4 first said that
the gate's rebuilt record replaces `classes` as well. It does not: the steps are kept whole, and
the placeholders are the requirement, `rows`, `context` and `bits`. Both passages are corrected.

## Appendix. Instruments and how to run them

Everything is in `docs/x7_audit/`. Nothing there is called by the kernel or by a gate.

| File | What it is |
|:--|:--|
| `x7_harness.diff` | Patch from `v2/gates/x7.lisp` to the harness used here: the extra arms, cluster folds for `lifted`, family folds for LF250, kept rows and snapshots, and the switches below. The kernel is not patched. One kernel function, `task-probe-rows`, is wrapped inside the harness for the `lm-col` arm (§9.3). |
| `oracle.lisp`, `oracle_tab.py` | The default search with the record on: for each task, cells by route and cells on the answer (§9.2). |
| `famcheck.lisp` | The family column of 1D-ARC for a kept rows file, with the landmarks entered in the library first when the programs call them. The gate's own count cannot read such programs and prints too few for the `lm-lib` arms. |
| `rows.py` | Two arms compared task by task: by family, verdict flips, largest savings and costs. |
| `mutual.py` | The speed-up on tasks sound both ways, in sum and as a median. |
| `dovetail.py` | The better arm for each task, and the estimate for two arms run side by side (§9.4). |
| `lifted_overlap.py` | Imports the generator of `lifted` and lists functions equal across families (§3). |
| `cc_x7.py` | Complexity of the commit by mechanism (§10). |
| `dbg_vocab.lisp` | `build-vocabulary` on an empty library (§9.5). |
| `run.sh` | Freezes a snapshot of a revision in a scratch directory, applies the patch, and runs any of the runs below. |
| `out/` | The table of every run, the per-task rows, the oracle's output, and four snapshots of what was learned. |

Switches of the patched harness, read from the environment: `X7A_ROWS=DIR` and `X7A_KEEP=1` keep
rows and work files; `X7A_WORK=DIR`; `X7A_LIFTED=FILE` a second task file; `X7A_CLUSTERS=1`
cluster folds; `X7A_LF_FAMILY=1` LF250 by family; `X7A_S1_FALLBACK=1` the built-in stage-1
generator; `X7A_MCE=N` the guard's margin; `X7A_NOPF=1` the prefix-fold route off;
`X7A_FREE_COLUMNS=1` the first form of `lm-col`, in which made-up rows treat a column as a free
input.

| Run | What | Kept as |
|:--|:--|:--|
| r1 | The gate, all five suites, its twelve arms and `readings`, `skeletons`, `struct-only`, `struct-nominton` | `out/r1.txt`, `out/r1/` |
| r2, r6, r7 | `lifted`: halves of the reading table, placebos, `lm-lib`, constants | `out/r2.txt`, `out/r6.txt`, `out/r7.txt` |
| r3 | `lifted` under cluster folds | `out/r3.txt` |
| r4, r5 | `lifted` with rows redrawn from two other seeds | `out/r4.txt`, `out/r5.txt` |
| r8 | DreamCoder and LF250: constants, halves, placebo, `lm-lib` | `out/r8.txt` |
| r9, r10 | 1D-ARC: halves, placebo, `lm-lib`, constant; and the built-in stage 1 | `out/r9.txt`, `out/r10.txt` |
| r11 | LF250 with whole families held out | `out/r11.txt` |
| r12 | The floor with the prefix fold off, and with the guard at 8 and at 32 bits | `out/r12-*.txt` |
| r13 | 1D-ARC: one placebo library function; library and readings together | `out/r13.txt` |
| r14 | `lm-col` and its placebo, first form | `out/r14.txt` |
| r15 | 1D-ARC: the readings arm with the guard at 8 and at 32 bits | `out/r15-*.txt` |
| r16 | `lm-col` and its placebo, final form, and `lm-lib-vocab`, on four suites | `out/r16.txt`, `out/r16-eclist.txt` |
| r17 | DreamCoder: `lm-lib` with the vocabulary's deferral and with the wake store | `out/r17.txt` |
| oracle | Cells by route on four sets | `out/oracle/` |
| x4 | X4's `early`, `tentative` and `wake` arms at this commit | `out/x4.txt` |

Two traps met on the way, for whoever runs these next. A `git archive` of `v2` alone lacks
`docs/claim_c_phase3/data/charts-stage1.sexp`, and the gate then falls back to its built-in
stage 1 without saying so in the table. And in SBCL a wrapper written as
`(let ((old #'f)) (defun f (...) (funcall old ...)))` calls itself for ever, because the compiler
carries the reference to the global function through the `let`; take the old function with
`fdefinition` into a special variable.
