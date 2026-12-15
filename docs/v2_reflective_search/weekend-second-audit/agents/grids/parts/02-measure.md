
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
- work vs noguard: 0 verdicts, 0 programs, 84 tasks differ in cells, total +0.005%. The
  `:partition` route wins 0 of 1,215 tasks in every configuration.
- LF250 `c047`, which `partial-search.md:78` cites as the positive example for partitions
  ("Two partition wins reduced a 50M miss to 771,313 cells"), is unsolved at 50M with the defaults.
  It is solved at 781,425 cells with `*guarded-projections*` 3, which is not the default. On the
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
