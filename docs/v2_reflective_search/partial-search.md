# Local search and the consequences of a failure

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [Local search and persistent structure](#local-search-and-persistent-structure)
- [When one conflict implies many others](#when-one-conflict-implies-many-others)
- [Can one failed execution refute a family of programs?](#can-one-failed-execution-refute-a-family-of-programs)
- [Can a single failure rule out pairs of programs?](#can-a-single-failure-rule-out-pairs-of-programs)

## Local search and persistent structure

[Topological synthesis](../topological_synthesis.md) records an instructive failure of an earlier conflict mechanism. It saved many checks after terms had already been built. The whole search became only slightly cheaper. The useful question for a proposed invariant is **which work can we omit before doing it, and under what change of context is the omission still justified?** Several different answers now exist in the kernel.

| What persists | Which changes are allowed | Work avoided | When it stops applying |
|---|---|---|---|
| A pair of rows with different wanted answers | Substitute any tuple of columns constant on that pair | Grouping and all completions reading only those coordinates | A new target, or a restriction excluding an endpoint |
| An unsupported key value and target | Restrict to any subset containing that row | All leaves with that key under the independent-support rule | A new source example can supply a second witness |
| A completed leaf or tree on a row mask | Change the path to that mask | Reconstructing the same quotient and plan | Changed keys, examples or guards. Failure only covers the fully tried depth and smaller depths |
| The packed derivations of a class | Add another distinguishing example | Re-enumerating every earlier production | The value class may split. Keep all its derivations until refinement |
| A checked call and its transitive definitions | Change task and inputs while retaining those definitions | Rediscovering the implementation | Replacing a dependency invalidates uses. Whether to schedule the call is a separate empirical question |

These are ways of exploiting the same general idea behind equivalence modulo conflict and implication points. The proofs here apply to specific search spaces. There is no claim to have implemented general conflict analysis on a decision trail.

### A refutation before enumeration

For target `Y`, if `Y[i] ≠ Y[j]`, at least one coordinate read by any deterministic completion must distinguish `i` from `j`. [The chart route](../../v2/separators.lisp) stores a counterexample to a failed dependency check on the problem that owns the target. Its siblings may share a class bank without sharing that conclusion. A later tuple missing the same distinction fails without grouping. To extend a tuple, branch on the columns that separate the unresolved pair. Exclude earlier choices for **that pair** in later siblings to avoid permuting the same set. Any singleton fiber in the full grouping stays a singleton under refinement. The support rule can stop that branch early. [The record](../../v2/record.lisp) preserves the pair, the terms that exposed it and the number of later uses.

The [diagnostic](separators.lisp) rotates the inputs and adds noise columns. Six tasks in each family have a 2M budget each and 127 fresh checks. The [individual rows](results/late-separators.csv) include every timeout. On the four-coordinate function, ordinary chart search took 7.73M cells, remembering pairs took 7.72M, and using them to choose extensions took 4.48M. All got six right. On the two-coordinate function pair reuse alone saved only 25,121 cells. Enabling the conditional route on the four-coordinate tasks raised cost back to 4.74M. A large use count can accompany a loss.

Two further families demand a different function of a different input on each side of a guard. In one family the guard is supplied, in the other it has to be discovered by comparison. All four controls without conditional charts timed out on all twelve tasks. One split recovered all twelve in 6.62M search cells. The same branch solver, evaluator, evidence requirement and final checks apply to every family.

### When a guard changes what must be computed

For each support, a candidate key must determine the target on its live rows and have two **distinct original inputs** supporting every key value. Repeated positions from one list cannot provide that evidence. Solve a smaller problem with one representative per value and just that key available as a coordinate. A guard and a key may be undefined on rows which never reach them. The guard itself must cover every row of its parent support. Only a fully verified parent term can win. The code charges for the guards, keys, tree shape and the places of the chosen child programs. An extension of a leaf to the entire parent also has to pay for that choice.

Three pruning arguments apply to this restricted language.

1. If a row has no other source agreeing on its key and target, no restriction will supply one. If two rows agree on the key and disagree on the target, they cannot go to the same leaf using it. Represent both orientations of every Boolean test in a bit vector for each row. At the last decision, a single row or a pair rules out many orientations at once. Union the survivors over keys and require both sides to survive. The pair list is deliberately incomplete. All positive results still require an exact check.
2. For each key value count the rows of its largest independently supported target class. Sum over the values. The maximum sum over keys, `C`, bounds what **any one leaf** can cover. A support of size `n` needs at least `ceil(log2(ceil(n/C)))` more levels. Zero capacity makes it impossible. This **lower bound on depth** says nothing about logarithmic running time.
3. Two paths reaching exactly the same rows pose the same residual problem. Retain the answer and the available depth. A success works given sufficient room. A completed failure works given no more room. Running out of cuts or cells cannot certify a negative result. The table is local to this planning invocation.

The rest is scheduling. An independent cursor continues the shared cheap classes into the Boolean part of the next level. It leaves the original bank available to other routes. Mark a row for each key where prediction by another row in its key class beats prediction by any other row, in expectation. Order the guards by the sum of squared correlations with these marks. This uses observed outputs. It can prioritize a false regularity. The [exhaustive tests](../../v2/tests/phase2.lisp) compare masks and rejection rules with direct pairwise reasoning on every Boolean target on three inputs. Separate cases exercise duplicate sources, partial guards, costs, memo scope and synthesis with two decision levels.

### Transfer of conditional factorizations

The original 48 artificial tasks have equal numbers of rows under each of up to eight branches. Each leaf reads a different integer key. The first attempt with deeper cuts actually solved fewer than a single cut (9 vs 16). After [several iterations](results/trees/totals.tsv), a weighted bound with 1,024 trials per depth solved all 48. That is a development result. Keeping it frozen on [144 new cases](tree-transfer.lisp) with new formulas, different numbers of rows and different decision structures gave only 93.

The [paired follow-ups](results/trees/pairs.tsv) isolate the marginal effects. These numbers all use the same 5M limit, a private Boolean enumeration and 1,024 trials per depth. Apart from the named change the search and selection settings stay fixed.

| Change | Before → after checked, of 144 | Gained | Lost | Before → after search |
|---|---:|---:|---:|---:|
| Reuse leaf tests and rankings on the same rows | 82 → 87 | 5 | 0 | 441.6M → 436.6M |
| Index unsupported rows | 74 → 87 | 13 | 0 | 489.9M → 436.6M |
| Add unit-mass depth bound | 87 → 93 | 6 | 0 | 436.6M → 425.0M |
| Transpose conflicts at the final decision | 93 → 101 | 11 | 3 | 425.0M → 437.0M |
| Also reweight the rows up to 24 times | 101 → 102 | 2 | 1 | 437.0M → 446.5M |

I kept unit mass. The earlier ordering scored a subset of the guards by leave-one-out prediction separately in both children. Full scoring could spend millions of cells before trying the first guard. Comparing [the cheaper prediction marks with bank order](results/marks/pairs.tsv) on these now familiar tasks gave 120 vs 82, gaining 39 and losing one. They saved 28.65M on the 81 common successes. With this ordering, increasing the trial limit from 256 to 4,096 **lost eleven net solves**. The shallowest incomplete plans could use up the cell allowance. This is one reason to report work, mistakes and transitions together.

For a further check I froze `tree13` and [changed the generator](tree-panel.lisp) before running it. These are 192 new tasks with three or five leaves, different formulas from both earlier samples, shuffled inputs and variable-length paths. Every internal node has a separate test. Each setting receives the same 5M per task. The numbers below are correct over the demonstrations and all 257 independent examples, including larger integers or longer lists. The [detailed results](results/transfer/detail.tsv) include the previous 144 cases under `tree13`. The new cases are `panel13`.

| New tasks | No partitions | One decision | Depth ≤ 3, 64 trials | Depth ≤ 3, 256 trials |
|---|---:|---:|---:|---:|
| Different integer keys | 0 | 0 | 55 / 64 | 50 / 64 |
| Different functions of the same key | 0 | 0 | 27 / 64 | 42 / 64 |
| Keys obtained from list lengths | 0 | 0 | 61 / 64 | 62 / 64 |
| All checked | 0 | 0 | 143 | 154 |
| Wrong accepted answers | 0 | 0 | 0 | 0 |
| Total search | 960M | 960M | 338.30M | 283.22M |
| Including verification | 960M | 960M | 340.20M | 285.15M |

More trials gained 19 and lost eight. On the 135 common successes the larger quota cost 78.53M vs 61.44M. The hard corner was depth three with comparisons to discover, 17 of 48 against 44 of 48 with Boolean inputs. The 256-trial run used another 290,148 cells to judge the programs. A separate VM [reparsed the answers](results/transfer/replay.txt). This design deliberately supplies recurrent observations. There is no basis here for assuming most problems admit a short decision tree.

### Scheduling can masquerade as a new capability

Run the actual [public and X4 drivers](tree-cost-run.py) on the same frozen code with identical budgets. With depth three and 64 trials the early-comparison arm of X4 gained two checked solves. [Neither gain](results/collateral/trace-x4.tsv) used a partition to solve **any** subproblem. In one case the partition route still spent 25,383 cells, in the other 32,533. The extra activity changed which ordinary candidate reached acceptance. Wake had the same verdicts at higher total cost.

[LF250](results/collateral/trace-lf250.tsv) supplies a positive and a negative example. On `c047` the solver learns how to fill a missing part of a sequence using a piecewise function of the position. Two partition wins reduced a 50M miss to 771,313 cells. On `c224` a 1.06M solve became a 50M miss. The solver usually finishes a 33-row intermediate problem for 98,406 cells. In the deeper search two speculative partitions inside it, estimated at a combined 302 cells, actually took 113,230 out of its 150,000 allowance. Later the solver even held a valid alternative index inside a competing route. The root never got an accepted program.

The current [planner](../../v2/separators.lisp) estimates the cost of continuing the shared prefix, evaluating Boolean productions and constructing the index. It also checks for recurrence of the target across independent sources before enumerating any private guards. On [DreamCoder ec044](results/collateral/trace-eclist.tsv) one branch learned on just three representative rows sufficed for the whole step. Keeping the unnecessary guard made the result ambiguous. The solver can now propose a branch on its own after testing the parent's entire requirement, paying for the additional choices. The [follow-up](results/pricing/totals.tsv) still had 154 checked at 256 trials, with the same programs, but used 326.51M cells for search. At 64 trials it kept 143 and spent 373.12M. Both figures are after inspecting the earlier results.

The revised [64-trial comparison](results/repriced/costs.tsv) against one decision per path restored both regressions. Here the two X4 arms share tasks, so these rows should be read separately. “Wrong” counts impostors.

| Panel | Single, checked / wrong | Depth three, checked / wrong | Change in all search | Change on common successes |
|---|---:|---:|---:|---:|
| X4 early | 298 / 6 | 299 / 5 | +4.94M | +4.34M |
| X4 wake | 307 / 3 | 307 / 3 | +2.11M | +1.61M |
| LF250 | 126 / 7 | 127 / 7 | −46.67M | +2.26M |
| DreamCoder lists | 169 / 7 | 169 / 7 | −2.11M | −2.20M |
| SyGuS | 38 / 1 | 38 / 1 | +0.33M | +0.32M |
| 1D-ARC | 176 / 27 | 176 / 27 | −0.29M | −0.14M |

The [program for c047](results/repriced/trace-lf250.tsv) still used two successful partitions and cost 772,105. The [program for ec044](results/repriced/trace-eclist.tsv) was back, at 270,135 cells. The gain in X4 early still came from search order. No verdict deteriorated at either depth-three quota in this rerun. The result on ordinary problems is small and concentrated. In particular one avoided timeout on LF250 accounts for more than the aggregate saving.

### The effect on learning

Depth three also passed the unit suite, X3 quick, X6 and X9. To test the choice of default I [repeated acquisition and first admission](results/checkout/summary.tsv) across eight development orders with split validation at 1M and subsequent solving at 5M. The lookup quota was 64 per depth. I then [crossed the settings](results/exchange/summary.tsv), changing only the depth for the subsequent 192 problems per order after independently reproducing each admission and all removal checks.

| Library placement | Train depth | Serve depth | Checked / wrong | Total search |
|---|---:|---:|---:|---:|
| Proposal only | 1 | 1 | 306 / 19 | 6.290B |
| Proposal only | 1 | 3 | 306 / 19 | 6.295B |
| Proposal only | 3 | 1 | 293 / 20 | 6.360B |
| Proposal only | 3 | 3 | 293 / 20 | 6.365B |
| Proposal then general | 1 | 1 | 303 / 24 | 6.307B |
| Proposal then general | 1 | 3 | 303 / 24 | 6.309B |
| Proposal then general | 3 | 1 | 290 / 23 | 6.368B |
| Proposal then general | 3 | 3 | 291 / 23 | 6.366B |

Changing depth only at service time cost **zero checked solves** in all four comparisons. It gained one. Changing it at learning time added one archived definition in every order. Several admission decisions changed, including which other operations were usable. The entire net decline with proposals alone came from two orders on the same curriculum. The mechanism has enough leverage to change the future grammar without being the final route on the next problems. Keep one decision by default. The bound is a research setting, `*guarded-projections*` equal to 3 for the deeper experiments or `nil` to disable guarded projections.

## When one conflict implies many others

For target values `y[i] ≠ y[j]`, form the set of available columns with unequal readings on rows `i` and `j`. Every determining set of arguments must intersect it. This implication is independent of the particular function to be learned. If the first argument misses, restrict the second to the intersection of all the still necessary sets. [The implementation](../../v2/separators.lisp) builds each set only on encountering an actual conflict. It narrows the pending choices one 64-bit word at a time. Survivors still need exact checks. A new column list requires new masks, and a new row space or goal requires new evidence. This does not say that a conflict persists through a split, a change of target or a change of examples.

An [independent enumerator](mask-reference.lisp) tried 4,365,503 unary and binary tuples on 420 generated frames at several stages, including after adding columns. [All 2,851,327 survivors](results/masks/reference.txt) agreed in order. The masks skipped 1,503,523 of the proposals. The remaining 10,653 refutations were found by checking actual tuples.

On the first 200 ARC training problems the [finite diagnostic](results/masks/summary.tsv) admitted exactly the same 5,715 candidates out of 452,518. Five problems met the additional recurrence requirement. Direct evaluation took 96.83M cells. Scanning the conflicts took 18.02M. Intersecting masks took 15.71M, including 119,724 comparisons to build them and 196,946 mask operations. Both forms skipped 445,569 candidates. Scanning and intersecting implement the same implication. This is a local reduction in work on the examples. Most of the work of the full solver lies elsewhere.

### Does the reduction survive synthesis?

The following are [full solver runs](results/masks/arrays.tsv) on the earlier two synthetic panels with the same two-million limit. Each pair of results gives checked answers and errors. The last column gives cells paid by the solver across all 216 value tasks in the batch condition. The blind condition charges review separately from the search cap. The interactive one shares the allowance across rounds and review.

| Method | 228 positions blind | Positions batch | 216 values blind | Values batch | Batch value cells |
|---|---:|---:|---:|---:|---:|
| Position alone | 17 / 0 | 198 / 0 | 7 / 1 | 8 / 0 | 409.33M |
| One reading | 17 / 0 | 196 / 0 | 7 / 1 | 48 / 0 | 339.77M |
| Pairs checked directly | 17 / 0 | 195 / 0 | 33 / 3 | 131 / 0 | 159.62M |
| List of conflicts | 17 / 0 | 196 / 0 | 33 / 3 | 154 / 0 | 120.41M |
| Intersected masks | 17 / 0 | 196 / 0 | 33 / 3 | 154 / 0 | 120.39M |
| Position, positive rectangles | 17 / 0 | 180 / 0 | 7 / 1 | 12 / 0 | 409.92M |
| Masks, positive rectangles | 17 / 0 | 178 / 0 | 46 / 4 | 172 / 0 | 200.90M |

Each of the 888 paired list and mask runs chose the same program and verdict. Almost all the gain came from reusing the conflict at all. Masks saved only 31,274 cells in total here. On value tasks the direct and masked pair searches differed by 23 wins and no losses with counterexamples. Extra search on positions lost two solves relative to the simpler method.

The last two rows declare a domain in [the task](../../v2/task.lisp). Every level is nonempty and siblings have the same extents. A singleton axis is legal. [Review](../../v2/probe.lisp) tests the same contract. It still challenges partial rivals. This is a change in what inputs the machine has to distinguish, and often makes probes more expensive. In the interactive value condition masks gained 41 solves and lost 23 with the change. The blind version accepted one more wrong answer. In the interactive position condition 50 trials exhausted their allowance and 18 solves were lost. Only declare an input restriction when it is part of the task.


### Across two unrelated grammars

Using the same intersection for ordinary determining sets has a smaller effect. In [918 paired searches](results/masks/ordinary.tsv) on X4 and lifted X7, with early comparison and again with wake, 777 got cheaper and 21 dearer. Total search fell from 2,498,481,945 to 2,492,494,390 cells. No verdict changed. Different prices changed two accepted programs. For example, lifted `quad_x` moved from tabulating `x²+x` to a library composition multiplying `x` and `inc_all(x)`. This is evidence that the conflict applies in both grammars. The ordinary default still uses a list. Set `*use-conflict-cuts*` to `:masks` to try intersections there.

In the [full development grid trials](results/masks/development.tsv), cold was 9 checked / 3 wrong, position only 14 / 5, and reading pairs 15 / 5 across all three elimination methods. The explicit rectangle contract changed the last to 16 / 5. Masked pair search spent 20.74M on the coordinate route against 92.02M for direct pairs. The total including review fell by just 1.13M out of 3,416M. Other routes could spend most of the freed allowance. These are the same development problems used to study the diagnostic. No reference code, counterexamples, or ARC test outputs are available to the solver.

## Can one failed execution refute a family of programs?

A **requirement** asks the solver to make an expression true. Sometimes it determines the missing value exactly. Sometimes it accepts many values. The most difficult case here is a missing function whose observed calls depend on its earlier answers. This is a place to use the more general idea behind conflict learning. Two programs can be equivalent **for one failed execution** even when they have different types of derivations, different results on other rows and different costs. How can we identify that family without already evaluating every program?

A [first measurement](results/requirements/cost.tsv) counted checks after ordinary classes had been formed. Use the first 40 of each of four collections with and without the pinned library at 3M per task. The work in the check ranged from 0.08% to 4.55% of the solve. Speeding up just the test would do little. Much of the cost was incurred earlier, in making columns over inputs the requirement might never read.

### A true solution hidden behind a wrong one

Take a sequence `xs` of length four. Start at zero, and for each element `x` replace the running value `s` by

```lisp
(+ x (/ (+ s 1) (length xs)))
```

Here division rounds down. On **every** state in `{-1, 0, 1, 2}`, this expression simply returns `x`. But on `[0, 2, 4, 0]`, the successive states are 0, 2, 4 and **1**. Returning the current element gives a final **0**. The difference arises at an intermediate state the original probes never demanded.

I [constructed 16 examples](demand-gap.lisp) whose final answers all lie in that set. The [existing grid](../../v2/synth.lisp) supplies each probe at each position for a total of 256 observations. Use addition, integer division and length over the input sequence, current element, state, zero and one. There are two possible starts and 21,535 expressions through cost eight. All eight solutions of the requirement agree with the current element on the grid. The [grid exhausted its bank](results/requirements/panel.txt) with no solution in 1,031,921 cells. Enumeration without merging used 585,515 cells just to evaluate the candidates through the first solution. In this example the coarsening lost an answer.

### Retain only the observations needed to reproduce a failure

Start with one set of derivations per type. An edge from an operator to its argument sets represents their typed combinations. A positive cost on every operator makes unpacking this cyclic graph finite under a size limit. Consider the cheapest member. Run it inside the given requirement. If it fails on a row, keep its responses to calls made on **that row**, including the values of the available arguments. Now split the set of expressions by each response in turn, using the [packed derivations](../../v2/forest.lisp). Any branch that differs gets a fresh chance to solve the problem. The branch that matches every response inherits the failure. An execution that never reads the missing expression can refute the entire current set.

Why does the inference hold? Up to a call the deterministic caller has the same inputs and has received the same replies. It must make the same next call. After the last matching reply the caller therefore gets the same failing result. This argument needs pure computation and data values. It also needs the same alternative, including the start of a recurrence, and the same environment. It gives no permission to reuse a failure on different tasks. A failed computation of the missing expression must remain distinguishable from a defined value, since the caller may catch a fault. Running out of fuel interrupts the test. Every positive answer goes through direct substitution and independent execution.

The [first implementation](versions/demand0/SHA256SUMS) stores these questions and replies as a tree. When the size bound grows, a new expression need only disagree on one question to escape the old failure. The proof only eliminates derivations where they are being considered as complete answers. An intermediate value that fails as a final answer can still be useful deeper inside the program. This is a different use of coarse structure from treating a sampled coincidence as a rewrite or selecting a route by its empirical success rate.

Rebuilding this tree at every level solved the state example in 211,006 cells. Retaining it took **174,631**. The number of explicit attempts fell from 771 to 427. The comparison isolates an open requirement with a given surrounding program. It says nothing by itself about finding the enclosing fold in ordinary search.

### Does it generalize beyond the example?

[The reference test](demand-check.lisp) completely enumerated syntax through cost seven on ten contexts and two price schedules. Use every distinct attainable result, then change an early or a late observation. Some changes are also attainable. Of [20,573 questions](results/requirements/reference.tsv), 13,504 have no solution within the bound. Both variants agree with the independent enumerator on every miss and every minimum cost. All 41,146 checks passed. This covers masked faults, ignored calls, alternative initial states, higher-order sequence operators and earlier answers feeding new calls. The grammar of the missing expression itself is first order.

The [new input comparison](demand-corpus.lisp) draws 64 expressions per context, separated on 32 generation rows. Search sees eight other rows, the judge sees 32 more. The [numbers](results/requirements/paired.tsv) below give millions of cells and the number agreeing on all judging rows. The direct comparison pays only VM costs through its first fit. Both alternatives pay for grammar construction, observing calls, refining sets, checking and verification. No external oracle answers questions. The same problem can have several equally cheap fits.

| Missing expression inside | Direct M | Reset M | Retain M | Direct checked | Retain checked |
|---|---:|---:|---:|---:|---:|
| Ordinary equality | 1.359 | 0.545 | 0.527 | 64 | 64 |
| Conditional use | 2.132 | 0.716 | 0.720 | 64 | 64 |
| Catch a fault | 3.895 | 0.922 | 1.025 | 57 | 58 |
| Fold | 2.000 | 0.452 | 0.406 | 64 | 64 |
| Either of two starts | 6.675 | 2.735 | 2.329 | 64 | 64 |
| Catch a failed fold | 4.518 | 8.495 | 7.772 | 51 | 53 |
| Intermediate states of a scan | 4.220 | 2.565 | 2.323 | 64 | 64 |
| Index | 0.316 | 0.391 | 0.296 | 42 | 42 |
| Selection mask | 2.827 | 1.963 | 1.675 | 59 | 59 |
| Table of results | 0.195 | 0.191 | 0.147 | 62 | 62 |
| **All 640** | **28.137** | **18.974** | **17.220** | **591** | **594** |

Retaining failures reduced work on 542 decisions relative to resetting, tied on 15 and increased work on 83. It used fewer cells than direct enumeration on only 355. The [raw comparisons](results/requirements/sample.tsv) explain why total savings can be large. On the 389 problems whose cheapest fit costs seven, the direct bill is 27.615M and reuse costs 16.393M. At **every lower cost** the direct bill is smaller in aggregate. Most of the selected problems are near the size bound. Catching an error in an entire fold can also make a cheap answer very difficult to refute. These results are specific to the sampling scheme and the costs charged. They give no general rate of search reduction.

### What if the context itself has to be found?

The [first solver experiment](results/requirements/service1) starts from an ordinary task. Add an optional competitor for a hole with a Boolean requirement in place of explicit targets. It uses the ordinary names in scope after checking purity, type, strictness and price. Each step tries one cost level with up to a quarter of the remaining allowance. Search over the bank continues to compete. Requiring the response trace to be reproduced does not exempt the answer from verification or evidence. The offer pays for a choice of search, all alternative starts and every well-typed expression up to the offered cost in this grammar. [A separate enumeration](demand-calls.lisp) matched the grammar counts on 160 bounds.

Give the solver the task behind the grid example and the names for fold, addition, integer division and length. It now [finds the missing rule](results/requirements/service1/calls.txt) in 378,276 cells, including 174,781 for the new subproblem search. The ordinary grid solver fails at 20M. **Open the ordinary vocabulary and both fail at 20M.** The competitor only finishes level seven. The constructed solution needs eight.

Try the first 40 public questions per set in each of the two dictionary conditions, a total of 320 decisions with 3M cells each. “Feedback” limits the competition to holes read by evaluating the term in its calling environment. In this solver that means an undetermined fold step. “All” admits other Boolean contexts too. “First” runs the new method ahead of the grid within this subproblem. “Alone” drops the old enumeration within that subproblem. “Skip” omits the grid fallback entirely and leaves prefix recovery available. None of these settings replaces root verification.

| [Decision log](results/requirements/service2/service.tsv) | Checked / wrong | Gained / lost | Search M | Of which new search M | Tasks with new subproblem answers |
|---|---:|---:|---:|---:|---:|
| Original | 148 / 5 | — | 550.63 | 0 | 0 |
| Feedback | 146 / 4 | 1 / 3 | 550.54 | 67.40 | 5 |
| All | 144 / 4 | 1 / 5 | 567.68 | 283.19 | 37 |
| First | 146 / 4 | 1 / 3 | 550.31 | 68.43 | 5 |
| Alone | 145 / 5 | 0 / 3 | 548.05 | 67.84 | 5 |
| Skip | 149 / 5 | 1 / 0 | 541.31 | 0 | 0 |

[Discard the new proposals](results/requirements/service2/contrasts.tsv) after paying for their discovery and counting. Every program, verdict and search total on the feedback arm **stays the same**, despite a change in how work was spent. On the broader arm the proposals changed ten decisions without gaining or losing a checked answer. They lowered the search bill by 1.39M compared with discarding them. The [losses](results/requirements/service2/changes.tsv) against the original come from rescheduling. The feedback search ran into 218 local cell limits and 71 execution fuel limits. Neither kind of interruption proves a whole class impossible.

On this slice we would have done best just to let other work go ahead. A small sample with few successful folds is a poor guide to whether a solver needs a way to recover hidden states. A different question is whether the search is worthwhile when the problem actually has that structure.

### The same recurrence with and without intermediate results

I [generated](make-recurrences.py) 128 integer recurrences in Python. Each has a start of zero or one. Each transition mentions both the previous state and the current input and may read the length. The generation frame rejects duplicate final behaviors and constants. This does not guarantee real dependence on both arguments. For example, `x + (s − s)` qualifies. Problems with faults or very large states on the sampled frames are excluded. Each solver sees 16 examples and 5M cells, the full primitive vocabulary and no library. The [VM agrees](results/requirements/recurrences/truth.txt) with the independent interpreter on all cases.

Ask for just the final state and then, separately, for every state after a step. Require the answers to survive 96 ordinary examples and 96 wider ones. A visible trajectory supplies many more constraints. The size bands below refer to the source of the transition, not the program returned by the solver.

| [Ordinary solve](results/requirements/service3/integrated/contrasts.tsv) | Original checked / wrong | Trace first | Original search M | Trace first M |
|---|---:|---:|---:|---:|
| Final value, sizes 3–5 | 32 / 0 | 32 / 0 | 78.35 | 1.50 |
| Final value, sizes 6–7 | 38 / 0 | 48 / 0 | 187.00 | 18.90 |
| Final value, sizes 8–9 | 18 / 2 | 25 / 2 | 184.86 | 128.73 |
| **Final value, all 128** | **88 / 2** | **105 / 2** | **450.21** | **149.14** |
| **Trajectory, all 128** | **123 / 0** | **123 / 0** | **68.92** | **78.50** |

On the 88 common successes with only final values, work falls from 252.76M to **15.57M**. There are 86 cheaper and two tied. The two errors are on tasks 83 and 89 and both already fail the ordinary checks. Both solvers return the same wrong programs. Showing every intermediate state leaves no new answers for this method. It makes 99 common successes costlier and saves on two. Failed attempts to solve other subproblems can delay even a directly observable scan.

The [scheduling controls](results/requirements/recurrences/contrasts.tsv) help explain the gain. Competing as a peer gets 104 / 2 on final values. Paying for the same competitor and discarding its output gets 88 / 2. Skipping both grid and observation search gets just 15 / 3. Putting the new search first and leaving the old search as fallback matches the result of the new search alone on these final values. The fallback still has a cost on visible trajectories.

The [kernel version](../../v2/demand.lisp) uses the priority rule inside a hole evaluated on new arguments. It charges a choice of search to the ordinary bank too. On interruption it leaves the bank open. The complete-enumeration checks still agree on all 41,146 comparisons, now with an additional 268,000 cells for checking scope. The small vocabulary example now takes [187,857 cells](results/requirements/service3/calls.txt). The actual vocabulary still defeats it. The [regression tests](../../v2/tests/demand.lisp) cover both interruption and recovery.

### What carries over to the remaining public questions?

I kept the original 3M limit and ran [these 1,327 public questions](results/requirements/service3/rest/service.tsv) with primitives, then with the same 51 definitions as before. The rows are paired by input and dictionary. “From return” measures gains over a control that does the same work up to the point of publishing a subanswer and then discards that answer. The two ordinary arms [replayed exactly](results/requirements/service4/contrasts.tsv) under the diagnostic build. A checked answer here passes just the supplied judging examples.

| Question and scope | Decisions | Original checked / wrong | Trace first | Gained / lost | From return |
|---|---:|---:|---:|---:|---:|
| LF250, primitives | 210 | 76 / 0 | 72 / 0 | 0 / 4 | 0 |
| LF250, library | 210 | 70 / 0 | 73 / 0 | 4 / 1 | 1 |
| EClist, primitives | 177 | 126 / 3 | 128 / 3 | 2 / 0 | 2 |
| EClist, library | 177 | 128 / 0 | 130 / 0 | 3 / 1 | 0 |
| 1D-ARC, primitives | 860 | 173 / 23 | 172 / 21 | 0 / 1 | 0 |
| 1D-ARC, library | 860 | 138 / 5 | 146 / 9 | 8 / 0 | 0 |
| Lifted, primitives | 80 | 46 / 0 | 51 / 0 | 5 / 0 | 5 |
| Lifted, library | 80 | 71 / 1 | 71 / 1 | 1 / 1 | 0 |
| **All** | **2,654** | **828 / 32** | **843 / 34** | **23 / 8** | **8** |

Search fell from 5,540.28M to 5,504.27M cells including misses. Service cost including review fell from 5,566.78M to 5,530.97M. The 820 shared successes went from 258.47M to 233.11M in search. The new method itself cost 543.62M and returned subanswers on 31 tasks. Of the [85 changed decisions](results/requirements/service3/rest/changes.tsv), using those answers changed eleven, gained eight and lost none relative to discarding them. The rest, including all four additional errors and both removed errors, came from changing the schedule. **No** subanswer reached a 1D-ARC problem. A score on those tasks can change without the new inference ever solving one.

The benefit depends on the task mix. This is a reason to retain the capability under `*refine-requirements*` and to leave it off by default. A caller can also ask `demand-search` about a bounded grammar and an explicit open requirement. Its complete negative answer applies only to that grammar, requirement and environments.

### What if the five checks are too easy?

Two of the eight gains illustrate the danger. `ec066` counts zeroes, `ec067` counts ones. Each new program passed all five official checks. Each folds by summing an integer quotient. [The separate challenge](results/requirements/challenge.tsv) removes all published examples and checks before constructing the extra observations.

| Task | Contribution of an element x | Unused short inputs | Nonnegative length four | Signed length four with at least one negative |
|---|---|---:|---:|---:|
| Count zeroes | `(/ 1 (+ x 1))` | 257 / 583 | 2,401 / 2,401 | 0 / 1,776 |
| Count ones | `(/ 1 x)` | 153 / 582 | 1,295 / 2,400 | 0 / 1,776 |

The second expression faults on zero. The first works over nonnegative integers. The API admits negative integers too. The other six gains, one singleton product over the nonnegative domain and five lifted formulas, passed every extra test under the [stated interpretations](refute-folds.lisp).

I gave both solvers a finite counterexample supplier using just the unused short lists. Each solver pays for asking questions and for starting over. The longer lists stay outside this loop. I included the remaining four counts and scored all twelve problems even after a refutation.

| Cap per task | Search | Consistent and checked on longer inputs | Total cells | Cells on those successes |
|---|---|---:|---:|---:|
| 3M | Original | 0 | 36.00M | — |
| 3M | Trace first | 6 | 19.85M | 1.85M |
| 20M | Original | 7 | 151.32M | 52.21M |
| 20M | Trace first | 7 | 108.51M | 8.51M |

The larger allowance recovered the zero count in 15.07M and 6.66M cells respectively. The trace solution computes `1 / (1 + x²)` by integer division. Neither solver recovered the one count. Six of the eight initial gains stand up to this check at 3M. On this deliberately selected group the seven shared successes used **16.3% of the original work** with tracing at the larger budget. No wider solve rate follows from selecting the cases this way.

### What happens if a branch is never read?

The same refutation applies to any completion of a branch the VM did not evaluate on that path. In the [packed graph](../../v2/forest.lisp), keep the old child **with every earlier restriction**. Reserve its minimum price without splitting it again on this input. This works for the untaken branch of `if`, the fallback of a successful `try` and the suffix after the first failed argument of a strict call. A fault in a test is a fault of the conditional. A later input can require the previously skipped branch. An interruption there still interrupts the search.

The [small-grammar comparison](results/requirements/conditional/lazy.tsv) against complete syntax ran 10,460 checks in each mode, including two schedules of prices, both choices of retention and mutated targets. Both modes recovered the right minimum prices and bounded misses, with the full syntactic population also checked independently. The [eager splits](results/requirements/conditional/eager.tsv) took 104.32M cells and lazy ones 88.44M. On five [single-tree probes](results/requirements/conditional/fuel.txt) the eager version ran out of product fuel on an unreachable branch. The lazy version returned the VM answer or fault and still ran out of fuel when a second row needed the product.

### Does learning a guard help?

I used a [fresh sample](make-guards.py) with control flow in the generating transition, checking both ordinary and wider rows as before. For 64 functions the test depends on the item alone. For 64 it can compare the accumulated state. The last 64 recover from arithmetic faults. The two branches had to occur on the generation data. All methods see only examples. The extra search admits general `if` and `try` productions, with the full cost of both children. The [main trial](results/requirements/conditional/extra/contrasts.tsv) compares two split implementations on that same grammar. The [removals](results/requirements/conditional/isolated-extra/contrasts.tsv) measure the effect of each production under the lazy implementation. The nominal strict control in the first development build omitted 315 cells of filtering work on the old hidden-state sample. I corrected the [control](protocol.md#new-guard-sample-and-cost-audit) and required exact replay.

| Hidden state, 5M each | Item, checked / wrong | State | Recovery | All 192 | Paid M |
|---|---:|---:|---:|---:|---:|
| Original | 4 / 13 | 1 / 15 | 9 / 9 | 14 / 37 | 808.89 |
| Strict trace, eager | 4 / 13 | 1 / 16 | 0 / 7 | 5 / 36 | 838.07 |
| Strict trace, lazy | 4 / 13 | 1 / 16 | 0 / 7 | 5 / 36 | 838.06 |
| Both forms, eager | 10 / 13 | 12 / 12 | 40 / 12 | 62 / 37 | 596.93 |
| Without `if`, lazy | 5 / 14 | 3 / 15 | 44 / 12 | 52 / 41 | 647.57 |
| Without `try`, lazy | 9 / 13 | 11 / 15 | 2 / 6 | 22 / 34 | 743.66 |
| Both forms, lazy | 10 / 13 | 12 / 13 | 44 / 12 | 66 / 38 | 581.01 |

Most of the coverage gain comes from **what can be expressed in this search**. Skipping observations contributes another four checked answers and one error. The 14 successes shared with the original solver take 5.21M search cells, down from 46.36M. Revealing the intermediate states again changes the conclusion. Both the ordinary and the two-form lazy methods returned 183 / 1 there at 114.06M and 127.93M. On the [earlier hidden-state questions](results/requirements/conditional/recurrences/contrasts.tsv), lazy splitting returns 105 / 2 compared to 103 / 2 with eager splitting and the same two extra forms. The narrower trace search still gets 105 / 2 for less work. The [counting challenge](results/requirements/conditional/challenge.tsv) gains no additional answer under the finite oracle.

### Which gains were robust to new evidence?

The [full public comparison](results/requirements/conditional/service.tsv) uses both scopes and both slices of the earlier data. At 3M the original gives 976 / 37, the earlier trace method 989 / 38 and the two-form lazy version 993 / 39. Their costs are 6,120.18M, 6,083.93M and 6,077.65M cells. All five changes between the latter two involve an actual proposal in a primitive-only solve. Four were gains against the original judging samples and one was a new impostor.

On [rechallenge](results/requirements/branches.tsv), two gained answers implement **the same** reduction, maximum from an initial zero. Both work throughout the fresh nonnegative sample. On the signed extension each fails exactly the 16 all-negative cases of 1,776. The third refuted program computes a minimum after subtracting one, but also starts at zero. It already failed four of its 100 supplied checks. At both budgets the oracle stopped all three from being accepted. None of the three was repaired at 20M.

The two other programs passed every additional check. One computes one plus the sum of positive elements. The other sums `(try (/ x (/ 1 x)) x)`. Under floor division the inner quotient is −1 for a negative integer, 1 for one and zero for larger positive integers. Division by zero at either site falls back to x. That makes this surprising expression an absolute value on integers. The grammar supplied only general operations for this primitive-only solve.

The [retained implementation](../../v2/demand.lisp) keeps this route optional. Strict search too now skips suffixes following a failed argument. Both modes still compete with the ordinary scheduler. A failure of a particular open-term search cannot close the ordinary bank.

## Can a single failure rule out pairs of programs?

The requirement reader used to try several starts and search for an
update under each. A start such as `(at xs 0)` was missing if the list
contained only leaves. More examples do not add that expression to the
list. A second, independent question is how much work on the update can
survive a change of start.

Give the context any finite list of typed holes, each with its own
grammar. Search up to a bound on **the sum of the prices**. Record each
question as the identity of the hole and its actual arguments. Suppose
one run first asks for `S(xs)`, receives 7 and then asks for `F(7,x)`.
A failure after those two observations rules out every pair reproducing
the observations. It says nothing about `F(6,x)`. Split just the component
asked about. Retain every spelling compatible with each answer, including
all possibilities for an untouched component. For each split subtract the
minimum prices of the other components from the current allowance. After
substitution, execute the complete term again. Count the syntax at the
cutoff by convolving the component counts over prices, including the pairs
eliminated for free by earlier observations.

The [exhaustive comparison](results/requirements/joint/exhaustive.tsv)
enumerated 16,281 assignments to two or three holes under nine contexts
and two price schedules. There were 1,999 decisions, including 1,302
bounded misses. Both retaining and discarding previous splits agreed on
all 3,998 comparisons, minimum price and explicit syntax count. The
[single-expression replay](results/requirements/joint/single.tsv)
also agreed with the earlier results. The first version declined explicit
function application. The next admitted the original `call` on a literal
lambda with a checked body. It still declines opaque callbacks.

### With the context given

On [96 pairs of unknown expressions](make-joint.py)
the same start and update were tested as a single call, a fold and one
application per item with the same start. Inputs alone do not give the
hidden state. Use 16 examples, two independent samples of 96, total price
ten and five million cells. The [measurements](results/requirements/joint/comparisons.tsv)
include every miss. Each table entry gives checked proposals, wrong
proposals and total work in millions of cells for 288 tasks.

| Search | Limit of 400,000 links | Limit of 5 million links |
|---|---:|---:|
| Separate search per spelling of the start | 226 / 18 · 225.3 | 246 / 19 · 288.0 |
| Separate per distinct answer column of the start | 246 / 18 · 204.9 | 247 / 19 · 254.0 |
| Joint, discard splits between prices | 246 / 18 · 179.4 | 250 / 19 · 226.8 |
| Joint, retain splits | 246 / 18 · 158.5 | 254 / 19 · 206.6 |

The second row is a strong control. Every call of `S` sees the original
sequence, so equality on all given inputs is sufficient to merge starts
for this problem. Both separate methods get free generation of the start
syntax and retain the update search for each start. They pay for visiting
starts, evaluations, storage and search. At the usual graph limit the
joint method saves 46.4M cells against the second row with no gain in
checked answers. Raising **everyone's** graph limit until cells bind gives
seven additional checked folds without losing a checked answer. Four of
those gains over the other joint search also require retaining prior
work. The two other contexts show savings without additional successes.

### Discover the context too

The [ordinary solver experiment](results/requirements/joint-service/totals.tsv)
gets the same input and output rows, with no start, update, or outer
operator. It also has to beat the normal uncertainty and rival checks.
In the optional search the unresolved fold step can now share its budget
with another hole for the start. The rest of the solver is free to propose
other forms. The parent has already reserved a unit for its second
argument. The route advertises the remaining price and records the pair
together so the record reader can reconstitute the same requirement.

| Search at 5M per task | New folds, 96 | Paid, M | Earlier recurrences, 128 | Earlier guards, 192 |
|---|---:|---:|---:|---:|
| Ordinary bank | 11 / 16 | 354.1 | 88 / 2 | 14 / 37 |
| Guarded, size-one starts | 28 / 15 | 287.8 | 105 / 2 | 66 / 38 |
| Same, only step parameters and constants in the update | 28 / 14 | 286.2 | 90 / 3 | 86 / 39 |
| Joint with the full environment | 50 / 14 | 210.8 | 104 / 2 | 62 / 36 |
| Joint with only step parameters and constants in the update | 55 / 14 | 181.5 | 83 / 3 | 82 / 37 |

The last row gained 27 folds and lost none against the second. All five
searches got 84 / 9 on single calls and 82 / 0 on repeated applications.
The bank alone used fewer cells on both. The earlier recurrences explain
why removing the environment universally would be a mistake. A step can
depend on `(length xs)`. There is also a difference between being able to
write a solution and finding one. None of these searches solved the
[two disputed maxima](results/requirements/joint-service/branches.tsv)
with counterexamples at 20M. Both now have a short legal solution.
