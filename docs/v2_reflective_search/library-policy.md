# The call graph, the vocabulary and the cost of guidance

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [Learning from the call graph](#learning-from-the-call-graph)
- [Can the kernel recognize where a library belongs?](#can-the-kernel-recognize-where-a-library-belongs)
- [X4 and the reach of a vocabulary](#x4-and-the-reach-of-a-vocabulary)
- [X7 and the cost of a wider grammar](#x7-and-the-cost-of-a-wider-grammar)

## Learning from the call graph

An operation can pay for a single answer yet hurt the next hundred tasks. I separated three decisions in the [agenda](../../v2/agenda.lisp).

1. **Archive.** Preserve an independently checked definition, its native evaluator and its program. Resolve each call against an immutable definition. Record the transitive dependencies. An archived program can be scored for recovery even if it is never installed for search.
2. **Acquire.** During learning, try provisional grammars. A new problem has its own allowance and examples. If an oracle refutes a program, save the example index on that problem alone. Reopening a problem charges for a new search. Old coverage distinguishes the policy, model revision, allowance and known counterexamples.
3. **Deploy.** A nomination starts a paired comparison on the module panel. Compare a cohort and individual removals, including each removed name's transitive callers. Repeat removal sweeps to stability. Compare any surviving change to the starting dictionary again. The general grammar and the root composition grammar can be priced separately or together. A new nomination has no right to displace an old solve or turn a miss into a wrong answer. An incumbent is harder to evict. Its removal must improve both panel halves. This asymmetry matters when interpreting a later negative ablation.

The comparison orders outcomes as checked, miss, wrong. At identical outcomes, adoption requires both lower total search and savings on successes. A single worse outcome can refute a proposal before the end of a panel. Skipped rows can never authorize a positive change. This rule is local to the validation panel, budget and surrounding model. Verification and validation are charged, though the price used to choose between equally successful schedules is search work alone.

### Which definitions should be available during exploration?

Two choices are available without task labels. The first takes only archive entries with no library dependencies. The second takes the operations that checked programs actually call, including transitive calls. It excludes a definition's own root occurrence. They change only the proposal grammar. The general grammar during exploration stays fixed. [Order and matched-size controls](results/forest/reuse1.txt) are important here. On the 192 validation problems of two early models, taking the first names was already strong, at 75 and 73 correct compared with 78 and 76 using the dependency graph and 59 and 61 for random order. The curriculum front-loads useful operations.

[Reopening unsolved tasks](results/forest/unresolved1.txt) gave the following totals. Each of the four first-hour models supplied 96 unresolved cases. No discovery was fed back. All arms had the same examples and 20M allowance per attempt. Count answers passing admission and the wider sample. These are 384 attempts on overlapping training sets. Replaying the models here does not make these cases held-out.

| Search | Checked | Failed admission | Wrong on wider inputs after admission | Paid cells, including selection | CPU seconds |
|---|---:|---:|---:|---:|---:|
| Current deployment | 11 | 0 | 0 | 7.55B | 406 |
| Rebuild over the archive | 39 | 0 | 0 | 7.04B | 291 |
| Packed archive | 50 | 0 | 0 | 6.83B | 280 |
| Packed called operations | 73 | 1 | 0 | 6.39B | 216 |
| Packed dependency-free operations | 80 | 0 | 0 | 6.26B | 175 |

The gap survived [first exposure to a separate shallow curriculum](results/forest/gradedFresh.txt) at 5M. Each column below uses the same 384 new expressions. The row is the source model, with `b` for the original search and `t` for the position-pair experiment. There were still zero to two failures on wider inputs per cell. All of these experiments have a finite training oracle.

| Frozen model | Primitives | Deployed | Deployed, packed | Packed archive | Packed called | Packed dependency-free |
|---|---:|---:|---:|---:|---:|---:|
| b1901 | 33 | 104 | 104 | 137 | 187 | 184 |
| b2919 | 33 | 82 | 92 | 105 | 154 | 155 |
| t1901 | 35 | 55 | 60 | 126 | 151 | 162 |
| t2919 | 35 | 82 | 92 | 119 | 149 | 143 |

One [simulated scheduling experiment](results/forest/exposure.txt) revealed one outcome at a time in 256 task orders per model. The learner estimates checked successes per cap of work by sampling a Gamma rate for each available action. It only sees admission outcomes. The independent wide checks score the experiment. Mean wide successes were 174.5, 142.8, 145.6 and 134.5 against 129.4, 107.5, 107.0 and 107.4 for uniform choice. All four policies fell short of the best fixed choice in hindsight. Splitting these counts again by signature gave less data per choice and lower scores. Simulation excludes the selector cost and freezes the model after every decision.

### Paying for what the learner finds

I repeated acquisition with the action choice in the live, changing library. The 61 catalog tasks come first, then 384 new shallow problems, once each. After each stage process every outstanding job. Use the same training data and the same budget per attempt in every condition. The [replayed event logs](results/acquisition/summary.tsv) of the standard schedule agree with the earlier staged runs on 1,623 and 1,119 events respectively, excluding time and memory. The adaptive condition sees admission outcomes and the measured cost, never the independent wide checks. It chooses between primitives, the deployed model, archive exploration and the two call graph subsets. The fixed alternative always tries the dependency-free subset. The [code](../../v2/agenda.lisp) exposes the choice through `--acquisition`. These are training schedules. An unvetted operation can help find a candidate solution but needs separate evidence to enter deployment.

| Order | Schedule | Accepted | Also pass wide | Gains / losses on wide | Solve jobs | Removal trials | All jobs, both stages | Final active |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 1877 | Standard | 66 | 63 | — | 1.70B | 11.31B | 34.03B | 16 |
| 1877 | Dependency-free | 182 | 180 | +133 / −16 | 1.16B | 32.75B | 58.05B | 18 |
| 1877 | Adaptive | 150 | 149 | +104 / −18 | 1.33B | 26.52B | 47.78B | 17 |
| 6217 | Standard | 38 | 37 | — | 1.77B | 5.96B | 20.42B | 1 |
| 6217 | Dependency-free | 184 | 183 | +147 / −1 | 1.15B | 39.92B | 54.49B | 1 |
| 6217 | Adaptive | 142 | 141 | +112 / −8 | 1.34B | 31.92B | 46.50B | 1 |

Solve jobs and removal trials are second-stage costs, including incomplete attempts. The fixed schedule spent 77,415 and 77,706 cells scanning dependencies, already in solve jobs. The adaptive strategy chose full archive exploration on [290 and 305 of the 384 problems](results/acquisition/modes.tsv). Its early choices changed the pool of later candidates. A fixed grammar learned more in both orders and cost more overall. The second order is striking. It ended with **one** deployed operation under all three schedules. Success at solving training problems tells very little about what actually became available later.

### What should get admitted together?

Trying a cohort by adding all its names and then pricing each removal is expensive. Trying each name alone misses useful combinations. A checked answer in a wide trial supplies a third option. Record the set of new names it actually called. Propose that set with its dependencies. Re-price each proposed addition in the current scope. Finally price every individual removal with all callers, repeatedly, until nothing else changes. Reject a final deployment that does not improve the initial one. Preserve every validation veto. For a proposal used in both views the final test removes the name from both at once. It cannot assign credit to each placement separately.

I used the first admission campaign of eight development orders. Each has a 64-problem panel at 1M, followed by a fresh-process recheck, then 192 stream attempts at 5M with no oracle. The **same two streams recur** across orders. Interpret the totals as work over a panel of deployments, not 1,536 statistically independent tasks. The [group comparisons](results/x5/groups.txt) use exactly the same training calls in two controls. One offers each name individually. The other shuffles calls across groups of the same sizes before forming the dependency closure. The [placement experiment](results/x5/allocation.txt) gives each view a separate turn.

| Nominations and placement | Checked | Wrong | Vetting | Recheck | Stream with verification |
|---|---:|---:|---:|---:|---:|
| Wide scope, removal sweep | 229 | 25 | 63.32B | 8.71B | 6.78B |
| Call sets, both views jointly | 181 | 24 | 8.18B | 4.73B | 6.89B |
| Individual calls, packed only | 161 | 26 | 15.00B | 3.67B | 6.99B |
| Shuffled sets, packed only | 202 | 20 | 20.65B | 7.09B | 6.91B |
| Call sets, packed only | 300 | 19 | 20.18B | 10.18B | 6.39B |
| Call sets, packed first | 292 | 26 | 23.81B | 10.28B | 6.41B |
| Call sets, general first | 247 | 23 | 19.24B | 8.52B | 6.65B |

The calls in a derivation are a useful unit for **proposing** a change. They are insufficient to accept one. Packed-only groups cost less to vet than the wide sweep in every order, but on 6329 they solved 28 compared to 38. Putting groups everywhere lost most of the benefit. Packed-only also limits the influence of the general search vocabulary and higher-order synthesis. This motivates comparing distinct placements on a fresh long run.

Two underconstrained programs account for five of the packed-only cohort vetoes at 1M. The 32 examples did not expose the effect of an omitted transformation. I inspected the recipes after seeing those outcomes. [Allowing extra slack](results/x5/slack.txt) cannot supply a missing observation. I also tried [looking for alternatives](results/x5/rivals.txt) by substituting a call or adding an input or output operation. Allowing an extra operation on an input found both motivating mistakes when that operation had been learned. Across four 384-task stream trials it would have rejected 35 good answers, prevented **none of 19** errors and hit the diagnostic cap 54 times. This failed experiment stays out of normal acceptance.

### Reusing the price of a subproblem

A counterfactual changes part of a solver. For example, if it only changes the packed bank, can the unchanged ordinary search keep its old price? When both compete inside a single scheduler that inference is generally unsafe. Changing the timing of a single step changes what work the other routes can afford.

The optional [split schedule](../../v2/task.lisp) gives a private composition search a quarter of the budget including setup. An accepted program terminates the search. The judge can still mark it wrong. When the first search misses, a fresh ordinary root receives exactly the unused allowance. Both roots appear in the derivation record, each with its actual bill. Under an outer learning cap, verification and oracle queries can reduce the remaining allowance further.

In [passive validation](../../v2/validation.lisp) the two grammars have no learned prior over their union, no words, guards, solvers or cross-task program memo. A [campaign](../../v2/agenda.lisp) can therefore reuse a scalar verdict and search price indexed by role, exact ordered definitions, fixed panel position and exact stage allowance. A changed allowance is a new question. The full price is still used for the decision. Only the actual lookup and new work appear in the acquisition ledger. Collecting calls for a nomination requires the actual trace. A scalar price cannot supply it.

Two experiments separate the effects.

* **Hold the dictionary fixed.** [Reprice](results/slices/summary.tsv) the eight packed-only sets above, the empty sets and every removal. All 201 individual checks survived the change. Of 10,166 ordinary probes, 9,142 were repeats. Re-executing each repeat independently reproduced every price. Validation cost 10.18B under the original schedule, 10.15B splitting without reuse, and 3.49B splitting with reuse. Rounding up the first reservation bought at most eight extra hits. Exact accounting leaves no idle reservation. On the 1,536 stream attempts, 300 / 19 became 303 / 19, with no losses. Search on common successes fell from 278.75M to 219.50M.
* **Relearn the dictionary.** [Start again at the catalog](results/split/summary.tsv). Reuse preserved all 1,235 individual decisions and all their judgment and cost vectors. Independent rechecking of the final dictionaries and every removal succeeded. The [restart test](results/split/restart.txt) interrupted the removal sweep at job 87. All 651 events and the final state agreed with the uninterrupted run outside time and storage.

| Placement | Vetting, original | Split, fresh | Split, reuse | Stream, original | Stream, split | Gains / losses |
|---|---:|---:|---:|---:|---:|---:|
| Packed only | 20.18B | 21.14B | 7.23B | 300 / 19 | 298 / 20 | +10 / −12 |
| Packed first, then general | 23.81B | 25.92B | 10.60B | 292 / 26 | 298 / 24 | +17 / −11 |

The search schedule itself changes which calls earn admission. All twelve packed-only losses occurred on order 1877, where the number of admitted names went from 32 to 30. This is a concrete example of why replaying a frozen dictionary can give an overly favorable estimate of a learning algorithm. The full experiment keeps the two schedules separate.

### What can be reused when pricing a guard?

The feedback used for a guard is expensive. For each of 64 tasks the learner asks how removing **each** definition and its callers changes the outcome. A definition may belong to only one dictionary. During passive comparisons with a separate prefix, the prefix price then stays valid if a removal leaves its dictionary intact. The later price can also be reused at an identical remaining allowance if that search cannot call anything from the first dictionary. [Giving it access to the first dictionary](joint-learning.md#when-can-a-learned-name-fill-a-hole) invalidates that last inference.

[Replay](guard-prices.lisp) used the first and final releases of the repaired shared learner in direct A in two training orders. The numbers cover four fixed dictionaries per row with 5 to 22 deployed names. Each removal includes dependent callers. The two rows use the same releases, toggling the relation solver at use. They are diagnostic prices on guard training data.

| Can the second search use the first dictionary? | Observations | Stage prices reused | Original work | Saved |
|---|---:|---:|---:|---:|
| No | 4,032 | 1,990 | 3,501.63M | 1,380.08M |
| Yes | 4,032 | 192 | 3,443.61M | 42.58M |

The [first implementation](results/guard-prices/panels.tsv) stored even the new prices of the temporary removals. [The kernel](../../v2/agenda.lisp) keeps only columns of the **original** dictionary that some removal can leave unchanged. [The smaller store](results/guard-sparse/panels.tsv) had the same 2,182 hits with 1,328 insertions instead of 9,363. For the 20-name catalog release with independent searches the midpoint checkpoint increment fell from 24,879 bytes to 3,366. The [ordered outcomes and charges](results/guard-sparse/measurements.tsv), guard proposals and adoption decisions match with the store disabled, enabled or serialized and restored in a fresh kernel. All eight proposals were rejected. This saves work in the learner. It does not show improved guidance.

[Retraining from primitives](results/guard-sparse/training.tsv) gives the scale of the effect with the two views coupled. All 594 and 528 job decisions, entries and learned states matched the [uncached comparison](guard-prices.py). Only work on guard jobs changed. Order 10193 saved 56,959,670 cells out of 8,745,923,827. Order 12409 had no hits, stored no prices and spent **54 cells more**. Retaining every temporary price had cost [2,634 extra cells](results/guard-prices/training.tsv) there.

### What does rotating the panel change?

The same 64 module validation tasks reappear in a different order on each round. A change of order can **change the decision** because retiring an incumbent requires an improvement on each half. However, order cannot change an individual passive price in an isolated search. The [agenda](../../v2/agenda.lisp) can carry that vector forward, rotate its rows and take the vote again. The launch fingerprint fixes the learner, data and settings. The key binds the two ordered views, including their dependencies, the seed and the allowance. Only the adopted dictionary's complete price survives. A request for programs must run the solver again.

The first design made [four runs from primitives](results/rotations/training.tsv) cheaper on entry to the next comparison. In the independent searches the later ablations then cost an extra 63.00M and 19.50M cells. Without the original solve, neither stage had any prices to reuse. The [deployed version](results/rotated-columns/training.tsv) also keeps at most one actual observation per stage and task. Retain the latest insertion for the deployed view. An absent or differently priced stage is tried again. A dependent second stage cannot use a scalar price keyed only by its own names.

| Route | Order | Jobs | Fresh, B cells | Saved by whole price only, M | Saved with stages, M | Extra bytes |
|---|---:|---:|---:|---:|---:|---:|
| Independent | 10193 | 591 | 4.775 | 74.16 | 149.92 | 4,898 |
| Independent | 12409 | 462 | 3.899 | 150.93 | 167.43 | 4,639 |
| Coupled | 10193 | 594 | 8.689 | 131.26 | 131.26 | 3,399 |
| Coupled | 12409 | 528 | 6.399 | 181.71 | 181.71 | 3,055 |

Each run made four admission campaigns and reused three baselines. Across them the smaller work bill is **630,314,257 cells, 2.65%**. Coupling left less to reuse. In that case the extra columns cost about two thousand cells versus retaining the whole price alone. Even with independent searches a removal can require a different allowance. [The job breakdown](results/rotated-columns/jobs.tsv) shows another 3.00M cells in removal work on 12409 versus fresh. CPU in one coupled run rose from 407.75 to 409.53 seconds. There is no consistent timing claim.

[Verification](rotations.py) compared all 2,175 decisions, including paired trials and program choices, every other job charge and both learned states. A separate restart after job 141 reproduced the entire 462-job journal and both checkpoints apart from resource measurements. The last column gives the larger extra price payload at the two releases. It excludes the field name and refers to the stage version. The earlier timed learners used neither change.

### What if only the second search can change?

Changing an inverse, equation or orientation tactic can affect the general search. The earlier composition search does not run those tactics. [Model pricing](../../v2/agenda.lisp) now keeps its already paid outcome and cost for the same panel, comparison setting and actual allowance. It separates the model and confirmation panels. A change of model or rotation invalidates the prices. Changes of vocabulary, guard or advice do not use them. In particular, a wrong first answer remains terminal. Seeing a judging row cannot give the second search another chance.

On top of the previous change, [four paired runs](results/model-prefix/training.tsv) saved a further **696,629,060 of 23,132,045,896 cells (3.01%)**. They reused 3,638 prices and wrote 696. Additional final storage was 18 to 1,322 bytes. CPU time fell from 1,338.50 to 1,296.25 seconds across runs, rising slightly in one. The [2,175 job comparisons](model-prefix.py) found the same decisions, trial results, programs and other charges. After restarting one run at job 169, the next [theory trial](results/model-prefix/jobs.tsv) could still use the paid price. With confirmation on, a fifth pair saved 330,501,311 of 9,999,561,418 cells.

The subsequent [evidence checks](results/model-prefix/evidence.tsv) reproduced these five deterministic traces and both releases per run. This is evidence of amortization in reflection itself on the short curriculum. A much smaller proportion of a long run may involve repeated comparisons of models. The time measurements are incidental.

### Can the learned vocabulary guide composition?

The [ordinary wake mechanism](../../v2/wake.lisp) computes forward construction costs and backward distances on a graph of finite observations. The graph belongs to the learned library and can become stale. The packed bank uses a different quotient, exact equality on one example. A word can label a concrete class in that quotient. This permits a direct experiment with both representations.

The [proposal experiment](results/horizon/summary.tsv) uses the first-hour archives of the two primary runs without position-pair search. Per archive use its own 192 validation problems, first the deployed operations, then all dependency-free definitions. There is no oracle. A success here is a proposed term agreeing on 32 given and 200 judging rows. The solver's final evidence and rival tests come later. A rank computed from target labels needs to pay for that information before it can be used as evidence.

| Priority, size ≤ 12 | Deployed, correct / wrong | No dependencies, correct / wrong | No dependencies, search | No dependencies, vocabulary setup |
|---|---:|---:|---:|---:|
| Original order | 101 / 2 | 142 / 2 | 326.87M | 0 |
| Right result type first | 101 / 2 | 144 / 2 | 325.11M | 0 |
| Predicted target label first | 101 / 2 | 146 / 2 | 321.17M | 38.96M |
| Reverse label priority | 99 / 3 | 141 / 2 | 336.05M | 38.96M |
| Break ties by backward distance | 101 / 2 | 145 / 2 | 321.55M | 38.96M |
| Filter by distance, restart on a miss | 98 / 2 | 137 / 2 | 327.25M | 38.96M |

Ranking at each size retains all derivations until a cutoff. The speculative filter has a reserve, but still loses good proposals. At size five the original-order control also reproduced all 384 older deployed-grammar results down to the program and price. At size twelve word priority in the wider bank saved 4.80M on the 142 common successes. Total savings of 5.70M would need about seven similar workloads just to repay constructing the vocabulary. The effect of extra backward distance beyond the one-step test is small and unfavorable here.

### Predicting which calls will compose

Can the vocabulary tell the solver which operations to try together? I indexed each checked training solution by its type signature, its observations on the given rows and its transitive calls. For a new task, find examples of the same type that agree most closely on the distribution of word labels. Count an operation once per example among the nearest neighbors. The [protocol](protocol.md#can-a-problem-retrieve-the-calls-of-an-earlier-derivation) specifies the distance and tie rules. The index never sees the scored program or a judging row.

The [first test](results/retrieve/summary.tsv) tried a quarter of the operations with a quarter of the allowance. Any miss paid for a fresh graph using the whole grammar and the remainder. The [second test](results/tariff/summary.tsv) built one graph, either reordering productions within a cost level or also doubling the cost of an operation outside the predicted set. All searches had the same 1.25M cap, including retrieval. The latter change narrows the region inside the cost bound of 12. [Exhaustive checks](results/tariff/weighted-graph.txt) against explicit trees confirmed minimum costs and misses in each of two traversal modes on 1,385 queries per mode.

The table uses the **same 384 separate shallow problems** on each of the two archives. Early hits count correct proposals in the small graph alone. Final columns give correct / wrong after fallback or in the single graph. These are still proposals.

| Prediction | Early hits, wide bank | Restart, wide | Weighted, wide | Weighted, deployed |
|---|---:|---:|---:|---:|
| Baseline without retrieval | — | 324 / 7 | 324 / 7 | 157 / 4 |
| Registration order | 66 | 319 / 5 | 275 / 5 | 150 / 4 |
| Random | 35 | 307 / 5 | 268 / 6 | 143 / 4 |
| Call popularity | 109 | 318 / 5 | 289 / 5 | 173 / 4 |
| Popularity within type | 116 | 316 / 5 | 300 / 6 | 171 / 5 |
| Output word histograms | 136 | 319 / 5 | 308 / 6 | 179 / 5 |
| Paired input and output histograms | 148 | 322 / 5 | 311 / 6 | 179 / 5 |

Similarity predicts useful calls, especially compared with random selection. It is a poor basis for exclusion. On the wide bank, the paired restart gained 11 and lost 13. It cost 659.05M against 629.59M. Reordering alone gave 315 / 7. Weighting gained 28 and lost 41. On the smaller deployed banks the same weights gained 24 and lost two, taking 28.08M down to 20.12M on common successes and 784.49M down to 760.10M overall. Building the dictionary and index added 15.87M, with 3.19M of queries included in search. The 192 earlier validation problems gave only 100 / 3 against 101 / 2 on these same smaller banks. These conflicting results and the need to account for reading target labels rule out a default deployment change.

### Which parts of a failed search remain useful?

A new root edge can use an old value with a more expensive input. The old root cannot be declared exhausted. But any **child** examined during that level has strictly less room than the root. Every edge it could use was already present when that level started. A split of that child on a new example, keyed by the old class, the example and the exact remaining allowance, stays valid as the graph grows. The [graph](../../v2/forest.lisp) now keeps these partitions across levels and scheduler pauses, local to a single problem and grammar.

The [comparison](results/retain/summary.tsv) has 2,304 attempts per method across both panels, checkpoints and banks. Reuse cut edge visits from 19.61M to 11.91M. It preserved all 724 correct proposals and all 15 errors, adding one correct answer. Total search fell only 0.10%, from 2,105.65M to 2,103.53M. Throwing away incompatible root values earlier reduced links from 112.08M to 94.76M but cost extra comparisons. Combining both changes with a cache of concrete applications reached 728 / 16. I retained only the simpler child reuse. Each experimental variant passed the same exhaustive graph checks. The [reproduction guide](README.md) preserves the controls.

### Why the selection panel can be misleading

The primary agenda admits entries at 1M and serves at 5M. I took the four first-hour models, preserved their separate grammars, and [ran the full solver](results/capacity/summary.tsv) at both allowances on validation. I also tested on the 384 shallow problems from the separate curriculum. Each problem appears four times. The only source of counterexamples is the given data. The independent judging rows score a completed outcome. No model changed.

| Solver | Validation at 1M | Validation at 5M | Shallow at 5M | Shallow gains / losses vs passive | Shallow paid | Common search ratio vs passive |
|---|---:|---:|---:|---:|---:|---:|
| Passive library | 179 / 3 | 210 / 14 | 349 / 12 | — | 6.37B | 1.00 |
| Full deployment | 171 / 3 | 207 / 12 | 338 / 8 | +3 / −14 | 6.39B | 1.00 |
| Passive, packed | 190 / 3 | 220 / 15 | 378 / 12 | +30 / −1 | 6.22B | 1.05 |
| Full, packed | 185 / 3 | 217 / 12 | 364 / 9 | +27 / −12 | 6.25B | 1.05 |
| Put all active names in both roles | 188 / 3 | 223 / 8 | 417 / 13 | +114 / −46 | 6.20B | 0.80 |
| Use all dependency-free definitions for proposals | 217 / 5 | 288 / 14 | 673 / 18 | +359 / −35 | 4.74B | 1.45 |
| Same, split schedule | 221 / 6 | 288 / 14 | 674 / 18 | +360 / −35 | 4.61B | 1.81 |
| Use calls of checked solutions for proposals | 228 / 6 | 294 / 16 | 664 / 17 | +338 / −23 | 4.78B | 1.37 |
| Same, split schedule | 228 / 7 | 293 / 17 | 664 / 17 | +338 / −23 | 4.69B | 1.63 |

Numbers are correct / wrong. The last five rows use packed search without the primary model's guidance. Paid includes terminal verification. The two wider proposal grammars keep the original general operations. Preparing their name lists cost 1,871 and 6,552 cells respectively across the four archives, outside solve costs. Additional controls in the table file drop the general library, keeping ordinary primitives. In the split dependency-free run the proposal itself provided 597 of 674 correct answers. Compared directly to the full deployment, that run gained 368 and lost 32, added ten wrong answers and lowered solve costs by 27.8%. All of this is diagnostic. The larger banks include unvetted operations.

At 1M the passive library beat the dependency-free proposal bank **100 to 80** on the 256 module-panel attempts used for admission. On the other 512 attempts it lost **79 to 137**. These latter tasks also have roles in model and guard training. At 5M the first comparison reversed to 101 versus 105. Even so, swapping in the wide bank lost nine former module-panel successes. It failed the no-regression criterion in every order. Holding all else constant, changing the price can change the apparent winner, and testing many dictionaries on a fixed set can greatly overstate the value of the survivor.

### Charging the same price at admission and use

I [repeated the first campaign](results/served/summary.tsv) in the eight development orders. Every resulting dictionary was checked again against all the individual omissions without early stopping. The table sums 512 panel judgements and 1,536 subsequent solves per condition. Every subsequent task has 5M cells. The admission budget is per validation trial.

| Placement | Admission | Panel right / wrong | Admission work | Subsequent right / wrong | Paired gains / losses | Subsequent paid |
|---|---:|---:|---:|---:|---:|---:|
| Proposals only | 1M | 165 / 0 | 7.19B | 306 / 19 | — | 6.30B |
| Proposals only | 5M | 169 / 2 | 38.53B | 298 / 21 | +64 / −72 | 6.34B |
| Proposals then general | 1M | 172 / 0 | 10.54B | 303 / 24 | — | 6.32B |
| Proposals then general | 5M | 199 / 1 | 66.97B | 311 / 23 | +87 / −79 | 6.32B |

Setup was identical through the catalog and abstraction decisions. Longer campaigns allow other jobs to advance in the priority queue. Counting those inspections, lifting and policy work too, learning cost 8.25B versus 40.51B and 11.81B versus 69.99B respectively. The [driver](allocation.lisp) measures the passive dictionaries so interleaved policy jobs cannot answer a test problem. The matched allowance looked better on the panel. The direction of transfer depended on placement and order. For example, with proposals only, order 6329 gained seventeen net solves and 1877 lost twenty-one. A blanket increase has no demonstrated payback.

### How much does a single call tell us?

Keep a fixed catalog before admission and let the first 192 stream problems offer evidence. The [experiment](credit.lisp) uses 57 ground operations with no library dependencies in a packed proposal bank, with ordinary primitives in reserve. A successful program names particular operations. Removing one and rerunning the whole search can change the accepted program, cost or outcome. I ran this comparison for every direct call in each returned program, counting each name once, even on wrong answers. I also drew one omission before each solve, including misses. The four orders cover two streams, with overlap within each pair.

* On [763 actual dependencies](results/credit/omissions.tsv), having the operation gave a better outcome 386 times and a worse one ten times. Of 353 common successes, including it was cheaper on 297 and more expensive on 56. The sum fell from 253.08M to 44.97M.
* On the 768 uniform draws, inclusion gave two better outcomes and two worse. On 761 draws outside the submitted program, it was never better on outcome and once worse. Among the 276 common successes in this subset, omitting the operation saved work on 207 and never cost extra.

The call graph supplies a very selective sample of a definition's utility. It reveals large direct gains. Most costs of congestion occur elsewhere. The [measurements](results/credit/collection.tsv) cost 2.47B to solve and judge the original jobs and **4.67B extra** to remove operations. A random draw of a called operation needs only one trial.

| Names offered on the next 192 per order | Total slots over four orders | Checked / wrong | Gains / losses vs wide | Paid |
|---|---:|---:|---:|---:|
| All eligible | 228 | 289 / 9 | — | 2.42B |
| Called in any checked answer | 174 | 280 / 9 | +2 / −11 | 2.46B |
| Positive measured value on calls | 165 | 277 / 9 | +4 / −16 | 2.48B |
| Also count the random omissions | 163 | 277 / 9 | +5 / −17 | 2.48B |
| Random at that width | 163 | 205 / 7 | +21 / −105 | 2.89B |
| Strict proposals at 1M | 109 | 177 / 8 | +19 / −131 | 3.03B |
| Strict proposals at 5M | 100 | 156 / 8 | +19 / −152 | 3.12B |

The [results](results/credit/summary.tsv) distinguish credit on an example from the decision to use that credit elsewhere. Positive value orders by net outcome change, breaking ties by savings on successes. Also requiring a saving over all attempts made no difference. The strict campaigns can nominate other names too, including dependent definitions. They are deployment comparisons, not nested subsets of the 57. The simple history of calls beat both removal policies on the next problems. Neither the larger provisional dictionary nor the sparse selection meets the standard per-name validation requirement on this evidence.

### Does a use remain profitable after pruning?

I tried to keep a concrete explanation of one use per definition. During acquisition, remove a call and repeat the solve only if it occurs in a checked program and lacks such an explanation. Store the index of the first task on which removing it hurts. At review, take all the names with an explanation and rerun those tasks with and without each name. Keep only names still used and still helpful. Repeat to stability. Each review is independent, so a removal at 192 exposures never changes which operations are available at 384. A positive example gives local evidence only.

| First exposures | 4195 with evidence → after review | 6329 with evidence → after review | 4195 checked / wrong on last 464 | 6329 checked / wrong on last 464 |
|---|---:|---:|---:|---:|
| 192 | 42 → 40 | 42 → 39 | 114 / 6 | 112 / 6 |
| 384 | 47 → 44 | 48 → 44 | 124 / 6 | 123 / 7 |
| 768 | 49 → 49 | 50 → 50 | 127 / 5 | 127 / 6 |
| 1,536 | 49 → 49 | 51 → 51 | 127 / 5 | 127 / 6 |
| First names at final width | | | 125 / 5 | 125 / 6 |
| Random at final width | | | 114 / 5 | 113 / 6 |
| All 57 | | | 126 / 5 | 126 / 6 |
| Strict first campaign at 1M | | | 96 / 4 | 62 / 6 |
| Strict first campaign at 5M | | | 90 / 4 | 78 / 6 |
| Primitives | | | 33 / 6 | 33 / 6 |

The [reviews](results/receipt/review.tsv) required three sweeps at the first two checkpoints. After 1,536 exposures **every checked call** eventually had a positive example and retained it in the smaller set. The final [measurement cost](results/receipt/collection.tsv), omitting the exploratory intermediate reviews, was 268M and 277M cells over 5.56B and 5.55B for observation. Merely taking the calls gave identical programs and prices for free once that history existed. Relative to all 57, savings of about 4M per 464 problems would take more than 65 such workloads to pay for measuring the examples. Relative to primitives both sets gained 94 checked solves without losing an old solve. Each still introduced new errors, one and two respectively. On the original module panel, the second order produced a new wrong answer at both budgets. That is a veto under the ordinary rule.

These [464 tasks](results/receipt/summary.tsv) are shared across both orders. The final proposals agreed on 124 checked successes. [Replaying all the submitted programs](results/receipt/depth.tsv) gave zero additional failures on 200 wider cases apiece. Some programs known to be wrong passed this second check. The apparent parity across orders also conceals a depth limit. Both final sets got 59 of 92 at depth two, 38 of 93 at three, 18 of 93 at four, **7 of 93 at five and 5 of 93 at six**. This is depth of the generating expression. An equivalent shorter solution may exist.

### Can more validation tasks fix this?

I [repeated the same strict campaign](results/panels/summary.tsv) on four orders with different panels, holding the catalog fixed. The original conditions reproduced every decision and all 768 later verdicts and search costs. The new stream cases came from the same first 192 as the credit experiment. Every admitted name was rechecked by removing it in a new kernel. All evaluations used 1M for admission and 5M on the next 192 stream cases. These are the totals over four orders.

| Panel per order | Active slots | Vetting cost | Subsequent checked / wrong | Paired gains / losses | Paid |
|---|---:|---:|---:|---:|---:|
| Original 64 | 109 | 3.61B | 177 / 8 | — | 3.04B |
| First 64 stream problems | 40 | 2.46B | 107 / 4 | +21 / −91 | 3.38B |
| First 192 stream problems | 44 | 10.67B | 99 / 4 | +14 / −92 | 3.42B |
| Original plus first 192 | 34 | 20.50B | 80 / 7 | +1 / −98 | 3.47B |

The 64-case replacement changed both the population and its order. The largest panel contains every original problem. It improved over primitives on its own 1,024 decisions, 100 right versus 73 and ten wrong in both. On subsequent problems **all four orders regressed**. The larger panel gives both more opportunities to demonstrate a use and more opportunities to veto a useful group. This selection procedure responds to the latter strongly enough to shrink the usable grammar. Increasing the volume of validation without changing how the learner responds to counterexamples is a poor solution here.

### What a veto tells the learner

A veto is local. The [record of the failed comparisons](results/conflicts/summary.tsv) separates failures of a **whole proposal** from failures of the **path taken to admit it**. Against primitives on the four 256-task panels, using all 65 proposed operations improved 254 verdicts and worsened eight. Six of the [losses](results/conflicts/loss.tsv) were wrong programs. The two remaining losses were a single repeated primitive solve that reached its exact cap with a held answer. Trying the original call groups successively incurred **248 vetoes** where a solve became a miss. Those are repeated decisions, often concerning the same tasks.

I tried two ways to use the information.

1. **Protect the time needed by the incumbent.** [Sweep the proposal fraction](results/quantum/summary.tsv) on every problem. The original quarter improved 254 verdicts with eight losses. A sixteenth improved 173 with ten losses. A sixty-fourth improved 81 with six losses. The late solve returned at 1/256, where three gains and one loss remained. Reducing the allowance can expose a different failure. The two orders with the late solve lost an additional common task at both intermediate prices.
2. **Protect successful uses.** Start with the union of calls in every checked solution. A wrong program can suggest an operation to drop. Replay each new error and omit one of its calls, choosing the cut that preserves the most checked uses, including dependent definitions. This just proposes a first group. Try all the old groups afterwards, even groups containing a removed operation. Price every addition, sweep to stability and repeat all final comparisons in a separate kernel.

| Panel | First proposal | Admitted names | Panel checked / wrong | Stream 192–383, checked / wrong across four orders | Gains / losses against original | Admission work |
|---|---|---:|---:|---:|---:|---:|
| 64 | Original groups | 109 | 91 / 0 | 177 / 8 | — | 3.61B |
| 64 | Union | 120 | 100 / 0 | 189 / 7 | +21 / −9 | 3.00B |
| 64 | Union after cuts | 129 | 102 / 0 | 190 / 7 | +24 / −11 | 2.86B |
| 256 | Original groups | 34 | 100 / 10 | 80 / 7 | — | 20.50B |
| 256 | Union | 34 | 100 / 10 | 80 / 7 | 0 / 0 | 20.54B |
| 256 | Union after cuts | 40 | 104 / 10 | 92 / 5 | +12 / 0 | 20.28B |

On the enlarged panel, all of the [improvement](results/rescue/summary.tsv) came from one order, 1877. A single cut of a two-call program let the candidate keep **101** checked solves in its first trial. Removing one name in the last sweep reduced that to 98, yet exposed solutions previously just outside the proposal allowance. Under the strict marginal rule it had to go. The repeated sweep ended with only 22. On 6217, even the first repair was refuted. A second composition made a mistake on the same problem for 59,361 cells after the original 2,232-cell fit was disabled. There is no reason to equate eliminating one proof with eliminating every derivation of a wrong answer.

The gain did not hold on [the other four development orders](results/opening/summary.tsv). Using the original 64-case panel on these orders, the original procedure selected 99 active slots and got **108 / 10** on the subsequent problems for 3.58B admission cells. The union produced 103 / 10 for 3.24B. The repaired union gave **107 / 11** for 3.42B. It gained six and lost seven solves, and accepted one extra wrong answer. Retain the original call groups in the kernel. A counterexample to one grammar gave a useful proposal in particular configurations, with insufficient evidence for the change to pay across orders.

## Can the kernel recognize where a library belongs?

[Stage 3](../coarsening_physics_and_biology.md#44-stage-3-self-referential-scope-guards-on-problems-solving-mintons-utility-problem-with-solve-task) raises two questions. A particular operation might save work on a particular kind of problem. A whole set of proposals might belong to a different distribution. The evidence needed to make each choice is different.

For the first, [learn-scope-guards](../../v2/reflect.lisp) constructs a Boolean task from problem profiles and asks the solver to find a program. It can consume priced removal trials. An accepted occurrence alone supplies only positive support. The learner no longer turns an absent use into a loss, or inserts artificial negative examples to get a clean partition. In [the X7 evaluation](results/x7/1darc-xfer.tsv), dropping guards from the full system on 1D-ARC cost one checked solve, 282 to 281, with 17 errors in both. Per-entry guards explain little of the change from the cold 176 / 27.

For the second, fit on the 40 problems in the initial reflection exercise. Try the **same** provisional library on 1D-ARC, the DreamCoder list problems and LF250. Predicting the input distribution is a different question from estimating counterfactual utility. A [collision threshold](results/support/collision.txt) missed 200 of 900 matching tasks. With a [whole-alphabet predictor](results/support/predictive.txt) the primary rule selected just 127. [Extra supervision](results/support/calibrated.txt) across all three collections also gave poor results. This last control consumes labels from additional problems and is separate from X7.

The [alternative](../../v2/context.lisp) enumerates expressions over symbols of the input sequences. For each resulting binary partition, learn how a sequence starts and how labels tend to follow one another. Compare that code with a random relabelling of the observed alphabet, preserving repetitions. Select by leaving out one supporting task's counts at a time. Only a positive log advantage requests the trial. The winning expression was `(/ w w)`, separating a fault at zero from a value of one. The favored value and predicate came from the data. The choice of sequence adjacency, binary partition and comparison distribution came from the designer.

| Scored problems | Trial requested | Always off, checked / wrong | Always on | Learned choice |
|---|---:|---:|---:|---:|
| 1D-ARC | 890 / 900 | 176 / 27 | 282 / 17 | 279 / 19 |
| DreamCoder lists | 15 / 217 | 169 / 7 | 165 / 8 | 169 / 7 |
| LF250 | 0 / 250 | 127 / 6 | 112 / 11 | 127 / 6 |
| Pooled | 905 / 1,367 | 472 / 40 | 559 / 36 | 575 / 32 |

Both actions in this [paired experiment](results/support/pooled.txt) pay the same screen charge before solving. The code cost 952,754 cells to learn on the existing record. The screen cost another 1,151,608 over all applications. Total solving and verification with these readings came to 20.380B versus 21.631B off and 20.644B on. Without paying for the screen, leaving it off cost 21.630B. Each matching family had at least 90% coverage, with at most 7% leakage on either comparison suite. No previously checked problem was lost on the latter two and the extra cost there was well below 3%. One matching solve was lost, `1d-denoising-mc-33`. Within 1D-ARC, 97.85% of 10,000 equal-size random assignments got at least as many correct. Across the mixture, none did. Most of the signal is between distributions.

This is a useful way to keep the cost of a provisional set out of unrelated work. It does not meet an unqualified zero-loss claim or establish which module is useful within a family. In [the integrated comparison](results/x7/lc1/gate.txt) each corpus instead supplies its own training examples. Adding the screen to full reflection cost three correct answers on 1D-ARC and five on DreamCoder. It remains an opt-in test of context, and its score can only defer provisional definitions.

### Can the array partitioner also decide when to offer a name?

The following [experiment](scope-study.lisp)
uses the second-hour releases of the harder function population.
Fix each dictionary. Remove one name at a time and re-solve the
same 64 validation problems. Give priority to a better verdict,
then to cost on common successes. A positive sign favors offering
the name and a negative sign favors omitting it. Zero leaves the
choice open. The original kernel reproduced **103 of 103** stored
omission vectors including prices. A newer solver on the very
same releases reproduced **zero** entire vectors. Of 6,592
paired observations, 1,709 changed a trial, 160 changed a
verdict and 216 changed the sign of the gain. The matrix has
to be priced for the solver that will actually use it.
[Per-release checks](results/scope-evidence/tables/reprice.tsv)
include the cost of gathering that evidence.

At the newer prices only **46** names have both a help and a
hurt. For 36 of them, the very same twelve-bit problem profile
calls for both decisions. No deterministic rule over that
profile can obey all the evidence. Make the names in the
library available as a vocabulary of tests. Keep the vocabulary
separate from wake and pay for computing its values. Now 25
names still have an impossible pair. Ten of the original
problems and 19 of the richer ones admit an exact decision
using one signed test or two combined by AND or OR. The
[compiler check](scope-checks.lisp)
compares 1,440 instances with exhaustive search. It reuses the
search for a partner test on the remaining rows that also
serves array positions. Here those rows are decisions about
using an operation. There is no array-specific notion of a row
in that part of the search.

An alternative is to add up the gains within each indistinguishable
profile. This loses individual vetoes. It also changes the question
when more words are available. With profiles alone, 42 names have a
short exact rule for their *net* gains. The richer observations
expose more disagreements and the count goes **down to 29**.
[Decisions by entry](results/scope-evidence/tables/entries.tsv)
and [Boolean checks](scope-data.py) allow the
loss of information to be inspected.

The [deployment test](results/scope-deployment/tables/totals.tsv)
gives each proposal a separate screen of 24 validation cases.
It can replace an unguarded dictionary only if no verdict falls
and some verdict improves or the common successes become cheaper.
The table combines both later sets of 128 tasks in each of eight
releases. These are **2,048 paired observations on 256 distinct
tasks**, with substantial overlap between releases. All columns
use the same underlying definitions and later judge.

| Policy | Always checked / wrong | Screens passed out of eight | After screen checked / wrong | Service cells saved after screen |
|---|---:|---:|---:|---:|
| No guards | 983 / 118 | reference | 983 / 118 | 0 |
| Guards in the checkpoint | 972 / 124 | historical | — | — |
| Ordinary Boolean solver, refit | 970 / 125 | 3 | 979 / 121 | +26.59M |
| All signs | 981 / 118 | 1 | 983 / 118 | −0.01M |
| Net per profile | 972 / 125 | 3 | 979 / 121 | +28.81M |
| All signs with words | 978 / 117 | 1 | 984 / 117 | −7.57M |
| Net with words | 967 / 120 | 1 | 978 / 118 | −8.39M |

The sole accepted word-based change preserving every sign
used [six guards](results/scope-deployment/raw/n36913/policies.tsv)
in `n36913`. They reused just `w1-same` and `w3-nonzero`.
It saved 2,190 search cells on the screen and corrected
[transfer-00005](results/scope-deployment/tables/changes.tsv)
at service. The later search and verification together cost
7,573,742 **more** cells across the eight deployments. Fitting
and comparing the eight proposals including the shared
measurement and reference screens would separately cost 4.54B
cells. The aggregate needs many more uses or a cheaper source
of labels even for a method that saves work in service.

Using stored guards as the incumbent changes the apparent
win. The strict rule without words passes twice and moves
972 / 124 to 979 / 122. The unguarded dictionaries already
do better. This is evidence for both expressive new observations
and a costly selection error. The new scope compiler stays
in the `scopeCases` experiment. The common residual search
is available in the kernel. A guard allowed to suppress an
operator remains a prediction, even when its truth table
agrees with every measured sign.

### Can an operation survive a veto in another context?

An ordinary admission can fail because one displaced answer vetoes the whole change. In a [conditional admission](conditional.lisp), keep an ordered proposal dictionary but allow a view per return type and ordered parameter types. A view which worsens a verdict can refuse a new operation. The other views still face one joint utility test. Removal follows dependencies. Repeat the sweep until stable and independently verify every surviving name's marginal utility in the final model. In the stricter version every individual placement needs a positive case. In the shuffled control permute the context assignments separately on admission and on use. Costs include the signature lookup and the cost of trying losing proposals.

| Context decision | 64 to select, next 192 checked / wrong | 256 to select, next 192 checked / wrong | 256 selection, B cells | 256 independent recheck, B cells |
|---|---:|---:|---:|---:|
| Single decision | 177 / 8 | 80 / 7 | 47.40 | 9.06 |
| By type | 180 / 9 | 154 / 5 | 38.13 | 25.40 |
| Positive gain within type | 114 / 10 | 134 / 6 | 41.14 | 27.10 |
| Permuted types | 188 / 7 | 156 / 5 | 34.21 | 31.80 |

[Totals over four orders](results/conditional/summary.tsv) count the same 192 subsequent problems on each matched run. At 256 the single decision retained 34 names in total. By type retained 114 and gained 75 checks while losing one. The cost of subsequent use fell from 3.474B to 3.132B. Random assignments retained 149 names and cost 3.126B. The larger panel gives each candidate more chances to fall foul of the veto. Dividing up those vetoes helps, even when the partition contains no useful signal. A specific benefit from type is unestablished. Requiring positive local evidence with just 64 admission examples lost 72 checks.

### When can one guard choose an entire grammar?

A new operation can displace a successful search even when the returned program never calls it. I [compared two whole searches](results/switch/summary.tsv) from the first campaign. One can use all 65 ground proposals in its first quarter, the other uses primitives only. The [decision](switch.lisp) reads the ordinary [problem signature](../../v2/record.lisp), which contains type flags and three questions per learned word. Is its output label constant across examples? Does it avoid the zero bucket? Is it conserved from a same-typed input? Each branch pays its own allowance after the same profile charge. I also priced primitives at the original full allowance. Even reducing a deadline by the price of the guard can change a result.

Group the observations by profile. A single rank loss marks that profile as unsafe for this change. One policy tries proposals everywhere else. Another also requires a prior rank gain. A third asks the solver to separate the observations with a Boolean program. For any adoption the **whole** panel must still improve against fee-free primitives, and at least one actual switch must occur. The latter check matters. On 4195 three apparent approvals of always-off policies on the large panel came from the price of reading the features changing the cutoff. I corrected the comparison and repeated it.

| How to use the bank | 64 per order, later checked / wrong | 256 per order, later checked / wrong |
|---|---:|---:|
| Ordinary individual admission, same code | 177 / 8 | 80 / 7 |
| Primitives | 74 / 6 | 74 / 6 |
| All proposals unconditionally, diagnostic | 334 / 7 | 334 / 7 |
| Exclude adverse types | 267 / 7 | 199 / 6 |
| Exclude adverse word profiles | 311 / 7 | 247 / 6 |
| Same, permuted profiles | 319 / 7 | 287 / 8 |
| Also require support for the word profile | 262 / 7 | 215 / 7 |
| Synthesize a Boolean guard on the words | 202 / 7 | 74 / 6 |

The 768 comparisons reuse four orders of the 192 subsequent problems, two orders per dataset. Computing the four dictionaries of words cost 53.84M. Pricing all three possibilities on every panel point cost 2.67B across the four 256-case panels, which include the 64-case panels. The solver took 163,407 cells for the four word decisions on the larger panel and produced no usable separator there. On the smaller panels the two approvals under this treatment were constants where **no conflict had been observed**.

The number of opportunities matters. The favorable 311 came from trying the wider grammar 734 times. In a [matched control](results/switch/coverage.tsv) with exactly that many opportunities **within each type** and shared random priorities for the two orders of each dataset, 9,806 of 10,000 draws got at least 311. Requiring positive support instead gave 262 from 478 opportunities. Only nine draws did as well, and only five spent as little work. But after enlarging the panel, 8,977 draws met or exceeded the resulting 215. This is evidence for a useful distinction on one sample. It is weak grounds for a general scheduling rule.

### Can the individual names justify the choice?

The wide-bank comparison bypasses individual approval and some of the words read operations from the proposed set itself. In a [second study](veto.lisp), choose words by measuring the whole bank but require their programs to use only primitives. Check transitive dependencies. Start by allowing the 65 proposals except where the profile rule vetoes them. Compare every name with its removal, including callers, **holding the guard fixed**. Drop a name which fails that comparison. Recompute the guard on the remaining bank before continuing. Sweep until all remaining names pass in the final context. Re-execute all those comparisons independently before transfer.

On the [64-case panels](results/veto/summary.tsv) the word treatment retained 107 placements across the four orders. Only **one** signature remained blocked. The policy gained 30 checked results and lost 39 against ordinary admission, ending at **168 / 7**. Search cost 3.06B. Fitting cost 5.87B and independent rechecking cost 5.43B. This also changes the word candidates, so the difference from 311 cannot be attributed solely to pruning. On order 1877 the guard ultimately permitted every proposal attempt. Its 26 approved operations solved 56 tasks. Ordinary admission solved 73. The conditional study changes how candidates were selected even when the final guard becomes a constant.

On the [256-case panel](results/veto-wide/summary.tsv), seven signatures were blocked under each rule. Types produced 116 checks with six errors. Words produced 144 with four. Shuffling produced 175 with eight. The words kept 90 of 260 proposed names, gained 67 checks and lost three against the single decision. Selection cost 35.34B cells and the independent recheck 23.27B. This leaves a trade between errors and coverage, with little support for treating the particular learned partition as the cause of the growth.

On the [remaining four orders](results/veto-more/summary.tsv) the corresponding figures were 89 / 8 by type, 122 / 8 with words and 102 / 10 shuffled. The single decision gave 67 checks. Across all eight orders words recover 266 with 12 errors, shuffling 277 with 18. The largest favorable comparison to shuffling was order 4099 (46 vs 18). The largest unfavorable one was 6217 (45 vs 78). Between-order variation is large and each group includes repeated exposures. I kept this as a diagnostic.

### Does a second price check protect the policy?

An inverse that helps with a narrow search can cost solves at the intended deployment allowance. [The optional confirmation step](../../v2/agenda.lisp) separately requires the same candidate to improve a rotating 24-task panel at 1M and all 64 of its source tasks at 5M. A proposal can fail early. The second block overlaps the first and is another selection criterion. Generalization is measured on the subsequent 192.

[These sixteen catalog runs](results/confirmation/summary.tsv) use the same four development orders. For each order and protocol the two schedules retained the same definitions and active dictionary. The replay rebuilt the full price of the final model after restoration. These are totals over exposures, including repeated tasks.

| Protocol | Second check | Changes kept | Paid training | Subsequent checked / wrong | Same dictionary without guidance | Subsequent cost |
|---|---|---:|---:|---:|---:|---:|
| Original | off | 9 | 71.66B | 134 / 11 | 134 / 12 | 3.299B |
| Original | on | 3 | 76.51B | 134 / 12 | 134 / 12 | 3.293B |
| Packed, proposal first | off | 2 | 14.01B | 170 / 9 | 173 / 9 | 3.080B |
| Packed, proposal first | on | 1 | 19.65B | 173 / 9 | 173 / 9 | 3.081B |

All three rescued solves come from rejecting an inverse on the school order 1877. Fifteen proposals passed the first screen on the confirmed run of that order and all failed the second. The comparable run on 6329 retained one policy and made exactly the same choices as the passive model on the 192 problems. Under original admission, checking again gives back one of the errors the simpler criterion had avoided. Confirmation therefore provides some protection at a real cost. There is no overall case for turning it on by default.

## X4 and the reach of a vocabulary

I repeated the [audit contrasts](results/transitions.txt) at the X7 freeze. “Early” compares candidates row by row as soon as their children exist. “Wake” adds the vocabulary and its scheduling decisions. “Projected” also propagates the possible input labels of a unary aggregate down to individual positions. It unions the labels observed at the same sequence class, length and offset. Where observations give no usable restriction, it passes the whole range. This empirical shortcut only affects an optional pass. The [experimental code](projection.lisp) stayed out of the kernel.

| Suite and change | Checked / wrong before | After | All search cells saved | Saved on common checks |
|---|---:|---:|---:|---:|
| Composition, audit early → early | 299 / 6 | 298 / 6 | 2.82% | 4.83% |
| Composition, audit wake → wake | 308 / 2 | 307 / 3 | 6.03% | 8.44% |
| Composition, early → wake | 298 / 6 | 307 / 3 | 28.13% | 43.87% |
| Composition, wake → projected | 307 / 3 | 307 / 3 | −1.71% | −2.61% |
| Lifted, early → wake | 106 / 2 | 108 / 1 | 2.21% | −10.11% |
| Lifted, wake → projected | 108 / 1 | 107 / 1 | −4.01% | −5.13% |

The first two comparisons include intervening changes to the solver. The wake regression includes a new wrong answer on `task-0050` and a lost check on `task-0740`. On the same code, wake gains nine checks and loses none on 339 held-out compositions. The 120 lifted problems show a different tradeoff. Three gains and one loss buy a small reduction in total work despite higher work on the common successes. This is the X4 driver on lifted inputs, with the X4 library and a 15M limit. The X7 reflection experiment below has a different training procedure.

The projection restricted 187,884 of 285,243 positions on composition and 50,412 of 84,412 on lifted. It failed to pay on either and lost `sum_idx_add` on lifted. Reducing the cardinality of a local preimage says little about total search if the actual candidates, the cost of finding them, and the fallback change. This distinction matters again for the exact restrictions later in the report.

## X7 and the cost of a wider grammar

The [full-fold study](results/x7/summary.txt) kept the original scoring split and introduced explicit controls. The first column below uses the ordinary fourth-stage solver. The second includes structural reflection with whole-solution replay turned off. All entries are checked / wrong. The work change uses the gate's search plus learning definition. The last column compares sums of **search only** on common checked solves.

| Sample | Cold | Structural | Full | Full gains / losses | Work change | Common ratio |
|---|---:|---:|---:|---:|---:|---:|
| Repetition control, 12 | 10 / 0 | 10 / 0 | 10 / 0 | 0 / 0 | −7.7% | 6.14 |
| [Lifted, 120](results/x7/lifted.tsv) | 106 / 2 | 106 / 2 | 106 / 2 | 1 / 1 | +12.0% | 0.99 |
| [EC list, 217](results/x7/eclist.tsv) | 169 / 7 | 178 / 6 | 178 / 6 | 9 / 0 | −6.7% | 0.86 |
| [LF250](results/x7/lf250.tsv) | 126 / 7 | 127 / 5 | 127 / 5 | 7 / 6 | −1.0% | 0.91 |
| [1D-ARC transfer, 900](results/x7/1darc-xfer.tsv) | 176 / 27 | 283 / 16 | 282 / 17 | 107 / 1 | −12.4% | 1.04 |

X7 passes its work criterion on three held-out suites. Both EC list and LF250 spend **more** on the common successes. Several gains replace expensive misses. Counting verification too, full 1D-ARC costs 12.68B before learning against 13.94B cold. Including initialization and adjudication in the time comparison would require the same boundaries in every arm. The logged search times alone fluctuate with concurrent load.

This experiment separates at least three effects. Replay gives much of the easy saving on the repetition control. Structural search supplies the 1D-ARC gain even without replay. Counts alone leave 1D-ARC at 176 checked with 28 errors, and reach 108 / 2 on lifted. Adding wake to full on lifted costs 302.01M overall versus 196.32M cold. An unrestricted policy that offers every new definition reaches 325 / 25 on 1D-ARC, but drops LF250 to 105 / 2 and costs 46% more than cold on EC list. This result motivated the independent admission and placement studies. The 1D-ARC transfer set and the rectangular ARC-AGI-1 split have different problems and protocols.
