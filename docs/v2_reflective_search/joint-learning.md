# What a library and a solver can learn together

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [When does a partial decision justify sharing work?](#when-does-a-partial-decision-justify-sharing-work)
- [What can an answer tell us about a missing function?](#what-can-an-answer-tell-us-about-a-missing-function)
- [How much relation search reaches an X5 task?](#how-much-relation-search-reaches-an-x5-task)
- [Learning with the solver that will use the dictionary](#learning-with-the-solver-that-will-use-the-dictionary)

## When does a partial decision justify sharing work?

[Positions, guards and review](position-results.md)
develops a second use of the same principle. On rows where both
branches predict the target the choice is free. On forced rows
an entire class of tests can leave exactly the same obligation
for a second test. The kernel can share the list of valid partners
while retaining different programs for review. The evidence
lives only as long as its row space and set of alternatives.

Across two further draws of 96 array problems each, earlier
coordinates give 20 checked and 18 wrong answers. With statistics
of sets of positions along an axis and up to two tests the result
is **36 / 19** under the same ordinary review. Most of the gain
comes from having suitable expressions available. Sharing the
remaining obligations saves 4.51M out of 467.18M cells relative
to enumerating the same pairs directly. With an explicit total
target the figures are 32 / 16 and **90 / 20**. The solver
cannot infer that promise from five demonstrations. The
[controls](position-results.md#what-information-did-the-reviewer-have)
separate a change of information from a change of search.

### One additional public ARC solution

On the two 200-task halves of ARC-AGI-1 training, at 20M cells
per task, earlier coordinates give 18 checked / 5 wrong and
12 / 3. Adding position tests and sharing the remaining
obligations gives 18 / 5 and 13 / 4. These are repeated visits
to public training data. The example where sharing mattered
asked for a color change if exactly two positions in the row
or column differed from the current value. Both searches emitted
the same single cover. Only the one sharing equivalent residual
requirements finished checking the alternatives under the cap.
A second changed answer fit **425** demonstrated cells and
failed on both test grids. See the
[per-task replay](position-results.md#did-positions-help-on-real-training-tasks)
for the work counts and the error. No ARC evaluation tasks
entered these runs.

## What can an answer tell us about a missing function?

Consider a stored operation `H` taking an unknown function `f`, and another stored operation `R` that sees only the output of `H`. An input transformation is also allowed. The solver knows the definitions and the final answer. It may have no example of what `f` does. A sum of its values, for instance, need not determine any of the individual values. The old inverse route can stall there.

A function conserves something across calls. On the same typed arguments it has the same value. Treat the distinct argument tuples encountered through one placement of `H` as coordinates, with unknown integer values `z[i]`. For a possible answer `y` to a sum on `(a a b)` this gives `2 z[a] + z[b] = y`. A second observation may eliminate `z[b]`. If there are free coordinates, there is still a necessary test for a proposed body. Its vector of results must satisfy the remaining equations. This is a reusable restriction on an entire part of program space. It is local to this consumer and call space.

[The interpreter](../../v2/observations.lisp) reads the typed stored definition, checks its overload, lexical parameters, compiled syntax and current scope, and transports sparse signed weights through it. A hole in the function position of a call can receive concrete arguments. A branch, length or address that requires the unknown result stops this attempt. Multiplication by a sufficiently small known scalar is allowed. Products of two unknowns are unsupported. The supported family requires the body defined on every observed call. An outer `try` could recover from an undefined call, so even within this grammar a miss is inconclusive.

* Eliminate coordinates over the integers. Check divisibility before simplifying and when back-substituting. A contradiction rules out this restricted placement. There is no claim to find every integral obstruction.
* With a unique vector of results, match columns directly. Otherwise test their images under the remaining equations. Reuse the same body bank across compatible receiving operations.
* For a sum or difference, index possible complements on one equation and check every remaining equation. For a guarded body, put each equation supported entirely on one side into that branch. Only equations crossing the partition require the joint test. Keep all tied witnesses in their original order.
* Reconstruct the complete parent term and run the normal VM, evidence, confirmation and review. No formal value, equality or elimination rule enters a general operator table. Neither the name of a reducer nor the equation that produced the task is supplied.

[Interpreter checks](results/observed/check.txt) compare 71,380 predictions or constraints with execution, and test 1,176 nonsingular integer systems plus incompatible and singular cases. [The pair tests](results/observed/joins.txt) compare every witness, including ordering, against exhaustive execution of the original equations for 493,680 pair tests. These checks use hand-built definitions. The following trials take their definitions from the four primary first-hour workshops.

### How much work do the restrictions save by themselves?

Start with the existing mixed 384-task workload. Sixteen observations, 96 separate checks, 3M search cells per task and four states give 1,536 trials. These are correlated trials on 384 problems. The [isolated driver](response-study.lisp) tests only the proposal family, with a single data input and an intermediate sequence of integers. Even the execution control uses the symbolic argument frame to build its body columns. All check the parent, evidence and review. They **omit the ordinary confirmation search**. These rows diagnose an algorithm and cannot be quoted as solver results.

| Family and test | Checked / wrong | Cutoffs | Work including review |
|---|---:|---:|---:|
| [Execute every parent](results/response/combined.tsv) | 448 / 11 | 817 | 2,687.81M |
| Reject inconsistent systems, execute remaining parents | 479 / 16 | 537 | 2,166.43M |
| Also project each body onto the equations | 483 / 17 | 504 | 2,101.35M |
| [Add exhaustive pairs and guards](results/response2/combined.tsv) | 864 / 13 | 264 | 1,243.35M |
| Index the entire image for a pair | 846 / 16 | 279 | 1,332.88M |
| [Index one equation first](results/response3/combined.tsv) | 902 / 21 | 217 | 1,076.23M |
| Also separate the guard's independent constraints | 905 / 26 | 195 | 1,035.83M |
| Defer the pair search until after the direct columns | 900 / 20 | 206 | 1,102.67M |

Projecting single bodies reduced the number of full checks from 28,137,556 to 500. It still cost 2.10B cells. Building and enumerating the column banks alone came to 1.07B. The execution control can try some unsupported consumers. The consistency restriction gains 48 checked answers and loses 17 against it. With the same allowed consumers, the projection and consistency-only searches agree on the found expression and number of candidates considered when neither is cut off. Among the paired methods, indexing the whole image costs more than scanning. Splitting the supports and checking a single key first reduced common-success work from 230.57M to 123.84M against exhaustive pairs, with 41 gains, no losses **and 13 new wrong answers**. A faster exact test can expose more bad hypotheses within the same allowance.

### Which change matters in the full scheduler?

Return to the actual solver with the original direct scope. Also try extending specialization to the input type of a visible unary consumer of the requested result. That makes some intermediate programs expressible. It says nothing about how to find them. [This factorial comparison](results/relations/combined.tsv) keeps the normal parent and size checks. The observation route gets at most a quarter of the remaining allowance at its step.

| Scope and proposal | Integer checked / wrong | New types checked / wrong | Of 192 sums checked | Total work with review |
|---|---:|---:|---:|---:|
| Direct | 160 / 34 | 311 / 0 | 9 | 3,420.63M |
| Extend only | 160 / 34 | 311 / 0 | 9 | 3,420.63M |
| Equations, direct scope | 169 / 36 | 583 / 0 | 9 | 2,594.26M |
| Equations and extension | 180 / 35 | 690 / 0 | 116 | 2,278.87M |
| Same with candidate counts alone as price | 180 / 35 | 747 / 0 | 173 | 2,123.70M |

Setup is additional, 304,676 cells for the original scope and 452,275 for the extended one across the four states. Extension alone adds cost and changes no output program. With the full parent price, equations and extension together gain 402 and lose three relative to direct, with two new wrong and one corrected. All 107 extra solves over equations alone come from sums. Charging only the number of placements times the local number of columns and combinations buys another 57 there. That number alone need not describe how to reconstruct a hypothesis.

The [integrated view](../../v2/transfer.lisp) takes `:relations t` with `specialize-transfer`. It also accepts `:relations :full` for the complete parent code. The first chooses a site from the typed placements, uses two bits for one of four body constructors and charges the term code for its arguments given the binders. The finite alternative count remains a lower bound on price in both. The ordinary global name price takes precedence if enabled. Site construction now supports multiple distinct data arguments, a function slot anywhere, at most one input endomorphism, and nested observations. A program can use different arguments of the same type in different roles.

In the [integrated revisit](results/observed/combined.tsv) the full charge gives 873 / 37. The site charge gives 920 / 37, gaining 454 checked answers and losing five against the same 471 / 34 control. All 47 additional checked answers over the full charge come from sums. Work including review is 2,160.56M and setup adds 412,545 cells. For the 466 common successes work drops from 294.26M to 212.61M. On the integer subset alone the corresponding common work **increases** from 150.64M to 158.52M. Four newly wrong answers and one correction all occur in that subset. The extra route therefore remains optional.


[Recompiling the printed answers](recompile.py) in separate processes from the original four checkpoints reproduced all 3,665 accepted verdicts and judge costs in the first comparison and all 2,372 in the integrated revisit. The four [new wrong answers](results/observed/new-errors.tsv) under the site price occur on three different problems. The same errors recur under the full charge.

* On case 139 the program combines corresponding items. It drops no duplicate. The first check has adjacent `−2` values. The reference first removes adjacent duplicates from one operand and produces three outputs. The learned answer produces four.
* Case 270 requires incrementing the minimum of the first two elements. Both `b` states find a program that reads a second item when there is only one. On `[−2]` it faults in place of returning `−1`. These are also the two new wrong answers in the earlier combined comparison.
* On case 333 the correct branch compares `x+y` with `y²`. The candidate compares `x` with `y²`, then still uses `x+y` on one arm. With `x=9` and `y=−3` it produces 6 instead of 9.

The equations certify none of these generalizations. They compare hypotheses on a particular call space. The distinction matters even when a placement is fully determined and the candidate passes final replay of the demonstrations.


### How much generalizes to new tasks?

Use [384 new tasks](results/rfresh/tasks.json), still with the four fixed hour-one libraries. The integer tasks are deeper. The other tasks take either one or two sequences, applying new bodies to their elements and aggregating the answers. Forty-eight negative controls randomly permute the answers to the original 16 examples. All five arms get the same 3M **search** cells per trial. [Totals](results/rfresh/combined.tsv) include review and misses, including the negative controls. Setup adds 0.50M or 0.78M across all four libraries.

| System | Integer / 384 | One sequence / 480 | Two sequences / 480 | Total checked / wrong | Work | Solve CPU |
|---|---:|---:|---:|---:|---:|---:|
| Direct | 24 / 17 | 20 / 9 | 0 / 0 | 44 / 26 | 4,471.61M | 609s |
| Extend only | 24 / 17 | 20 / 9 | 0 / 0 | 44 / 26 | 4,471.61M | 625s |
| Equations, direct scope | 37 / 14 | 162 / 9 | 113 / 0 | 312 / 23 | 3,838.99M | 544s |
| Both, full price | 37 / 16 | 208 / 9 | 113 / 0 | 358 / 25 | 3,729.28M | 509s |
| Both, site price | 37 / 16 | 228 / 9 | 137 / 0 | 402 / 25 | 3,631.57M | 507s |

At the site price 119 distinct tasks have at least one checked answer and 88 have four. Direct gets 20 and six respectively. On the 42 common successes costs fall from 45.35M to 36.62M. On the 24 common integer successes costs rise from 16.07M to 22.79M. The larger gains concentrate in running totals (132/192), adjacent changes (141/192) and sums (92/192). All 44 checked gains over the full price are sums, including the first 24 with two data operands. None of the five arms solves a depth-five integer recipe, an alternating sum or a range. Range alone accounts for the nine wrong on one input. None accepts a shuffled label set in 192 trials per arm.

The new route gets 376 of the 402 checked answers. It spends 851.81M cells overall and counts over 46 million possible placements. Two direct wins turn into cutoffs, both running totals of length parity (cases 288 and 309). Both controls had already needed the whole allowance to confirm or release the held solution. The extra route spends 0.73M and 0.74M cells there. This is a concrete opportunity cost of a fixed share.

All [1,285 published programs](results/rfresh/recompiled.tsv.xz) recompile against fresh copies of their workshops and reproduce their judge costs and verdicts. The three corrected errors are all case 249, decrementing adjacent sums on a short slice. The [two new errors](results/rfresh/new-errors.tsv) occur on one task in both `t` libraries. They learn minus twice the minimum in place of the absolute value of twice the minimum. On `[7]` that gives −14 instead of 14. Both pricing rules admit the same error.


### Do counterexamples recover the lost generality?

I reran the 192 earlier and 96 fresh integer tasks with all four states. The new 3M allowance includes review, failed rounds and questions. The [generator](feedback-data.py) keeps all 16 original examples. It draws 32 additional distinct inputs from the ordinary distribution for the oracle. A further 48 ordinary and 48 longer inputs per task, disjoint from both, give the [primary score](results/feedback/summary.tsv). The old checks share 227 inputs with the new oracles and are diagnostic only. This also changes the budget boundary from the previous experiment.

| Method | Earlier / 768 | Fresh / 384 | Total checked / wrong | Training rows added | All work | CPU |
|---|---:|---:|---:|---:|---:|---:|
| No oracle | 174 / 27 | 34 / 11 | 208 / 38 | 0 | 2,922.51M | 479s |
| Reject faults on probes | 174 / 20 | 34 / 11 | 208 / 31 | 0 | 2,922.51M | 480s |
| Check once, abstain on failure | 166 / 4 | 34 / 0 | 200 / 4 | 0 | 2,923.18M | 478s |
| Retry in input order | 176 / 4 | 34 / 0 | 210 / 4 | 133 | 2,970.60M | 488s |
| Retry on a counterexample | 178 / 4 | 35 / 0 | 213 / 4 | 47 | 2,973.20M | 484s |

Setup adds 56,777 cells per method. Checking the final programs for the last row costs another 6.39M. Counterexamples recover 13 checked answers over abstention without losing any, including all eight that looked correct on the new score but failed an oracle question. They save 86 added rows compared with the sequential policy and cost 2.60M more cells. Batching rival counterexamples and keeping a surviving program gave identical decisions and costs to single counterexamples. No retained fit won. The oracle itself cost 0.73M cells in the last row. Most extra cost is repeating search. At least one state gets 69 distinct problems right, up from 66 without an oracle.

[The displaced answers](results/feedback/sensitivity.tsv) illustrate the distinction. For case 270 the two `b` states use questions 12 and 19 and each recover a checked solution. On 139 and 333 the false answer is withdrawn and the retry runs out of work. All four states receive a counterexample on the fresh case 149 and one recovers the answer. The four remaining errors in the [paired traces](results/feedback/pairs.tsv.xz) are all the same program on case 368. It tries the head of the second list and falls back to the head of the first. Neither the 16 examples nor the oracle ever make both lists empty. At independent check 26 the reference returns zero and both reads fault.

The first driver had a surplus closing parenthesis after its last output. The corrected rerun reproduced all 8,064 data rows on every field except CPU time. Only the clean run is archived.

### Which part of an unsolved problem can be shared?

On the [profiled examples](results/frames/profile.tsv), multiple higher-order expressions ask about the same set of calls to their argument. In one of the parity failures 5,005 placements cost 9,662 cells to count. Of the 739,201 cells spent on the route, 275,453 went to constructing six tables of possible bodies. A second consumer of a table needs to translate coordinates. Even when two calls cancel in a final sum, the evaluator still requires both to be defined.

The [shared search](../../v2/observations.lisp) is local to one root. It uses the parameter types, call count and an order-independent hash to propose a match. It then proves a bijection on the actual distinct argument tuples and transports the equations and, where determined, the full target. This shares the finite language and guard masks. Complete absence of a matching body is reusable under the very same constraints there. A cutoff, a price rejection and a replay failure are insufficient. Neither the price of a placement nor checking its parent can be shared this way. The [stream comparison](results/frames/check.txt) matched 722,086 candidate occurrences, including order and price, over 1,188 queries and their repeats. It exercises hash collisions, permutations, interrupted work and rejection by the caller.

On the same 1,536 trials as above, sharing tables alone gives [404 / 25](results/frames/combined.tsv). Sharing complete misses as well gives 405 / 25. There are 8,774 shared table hits, including 3,085 that require a permutation, and 34,118 hits on previously empty intersections. The change saves 17.52M cells and gains three checked answers. In the same comparison the two solve CPU totals are 495 and 507 seconds. A smaller allowance of one eighth instead of one quarter recovers the two missing parity results, loses 70 others and brings a [fault on empty input](results/frames/new-errors.tsv) back into the sample.

### Returning a function problem to the solver

Full rank gives another kind of reusable information. If the system has an integer solution it specifies one output for every observed tuple. These are ordinary examples of a new problem. Its parameters are the only leaves. There is no correspondence to a single root row in general. An ordinary pass gets a private search state and the parent's ledger. A successful child can supply a hypothesis to any caller with those same observations. It still has to be encoded and verified in the parent. An exhausted child establishes no impossibility.

The [paired experiment](results/subcalls/effect.tsv) separates the effect of enabling another solver from changes in the scheduling of the existing search. Each additional pass can initially spend the cost of constructing the table once. The last arm shares that total allowance across all output vectors for the same argument set. The quarter and overall cap remain in effect throughout. Gains and losses use the shared finite search as reference.

| On the 384 tasks with four states | Ordinary passes | Bodies returned | Checked / wrong | Gained / lost | Total M | Solve CPU |
|---|---:|---:|---:|---:|---:|---:|
| Shared finite | 0 | 0 | 405 / 25 | 0 / 0 | 3,614.05 | 497s |
| Ordinary first on determined targets | 16,742 | 90 | 348 / 25 | 8 / 65 | 3,750.82 | 492s |
| Ordinary after a complete finite miss | 15,578 | 16 | 410 / 25 | 8 / 3 | 3,589.29 | 494s |
| [Separate scheduler states](results/isolate1) | 15,578 | 16 | 410 / 25 | 8 / 3 | 3,589.29 | 517s |
| [Also share the allowance](results/pool1) | 7,587 | 16 | 411 / 25 | 8 / 2 | 3,584.95 | 512s |

The first two ordinary variants reused the search state even across child cutoffs. Discarding it protects subsequent questions against abandoned callbacks. The final variant [recovers both displaced answers](results/subcalls/changes.tsv) from the original direct comparison. It finds a fold starting at zero and replacing its accumulator `a` by `1 − a`. All eight gains over the shared finite solver are variations on that one computation. The two new losses are a comparison of lengths and an expression on a pair and an integer. There are no losses of checked answers against direct, with two additional wrong answers and three corrections. On common checked answers the 51.40M direct cost becomes 26.78M. Setup adds 782,429 cells for the four libraries.

An early ordinary-only trial exposed an encoding error. The primitive enumerator omits special constructors like `if`. A child can nevertheless synthesize one. The site price now uses the operator dictionary valid for the whole primitive search. Repeating the trials reproduced all 4,034 complete data rows from before the failures except CPU time. Recompiling the printed solutions confirmed all 1,649 verdicts from the sharing experiment, 1,238 from the ordinary comparisons and 435 and 436 respectively from the isolated and pooled variants. Each repeated control also agrees across experiments on all common deterministic columns.

### Does that work for anything besides parity?

For a [new test](body-data.py), take 20 other functions, three placements each and four consumers per placement. A further 60 tasks shuffle the given outputs for one consumer. The libraries never see any target recipes or published check rows. The 16 given and 96 check inputs are disjoint per task. Half the checks use longer sequences. Against the 3M **search** cap, [all four states together](results/nested/effects.tsv) give the following results.

| Search | Checked / 1,200 | Wrong | Distinct solved / 300 | Work, M | Solve CPU |
|---|---:|---:|---:|---:|---:|
| Direct | 60 | 0 | 17 | 3,444.43 | 307s |
| Site code | 57 | 0 | 15 | 3,466.51 | 305s |
| Share the finite table | 57 | 0 | 15 | 3,466.51 | 317s |
| Also solve determined subproblems | 120 | 0 | 30 | 3,279.02 | 327s |

The 63 gains against the shared finite solver include 48 running sums. Their unknown function computes the sum, negative sum, product or alternating recurrence `a ← x − a` of the **inner** list. The remaining 15 gains return one product or recurrence value per position. There are no losses against that solver. All 30 solved tasks are solved with all four libraries. None involves two data arguments. No solution survives on the outer sum, differences or shuffled cases. Of 3,578 ordinary passes, 78 returned bodies. There were 70 checked wins from the observation route. The finite solver by itself never got to parent replay.

Against direct the same arm gains 62 and loses two, both on a strided sum of left components. For 58 common successes the cost **rises** from 18.98M to 24.52M. The total saving of 165.41M cells comes with higher CPU cost. Setup costs 0.34M for direct and 0.52M for each other arm. All [294 accepted answers](results/nested/recompiled.tsv.xz) recompile and pass the checks.

I integrated the version with shared argument sets and one allowance per set in the existing **opt-in** route. The [integrated runs](body-effects.py) exactly reproduced all 1,200 [new decisions](results/integratedNested) and 1,536 [previous decisions](results/integratedFresh) of that arm, including programs, work and verification. There is no special case for parity, an aggregate name or a task family. The general limitation is real. An uninformative projection or an underdetermined relation does not supply an ordinary task, and even fully determined calls must compete for a small share of the root.

### When does a second search depend on the first dictionary?

[Two-stage pricing](../../v2/agenda.lisp) can cache the independent prefix price because the prefix runs only the witness search. In `:both` mode, the general pass can also use witness operations in nested problems and in forming a composite observation. A common prefix **cost** and the same general dictionary then say too little about that pass. In a [small reproduction](results/frames/roles-before.txt), the cached result was checked at 555,655 cells even though the new operation gives a 3M-cell miss. Reversing the order reversed the error. This can distort admission in either direction. The ordinary root-only split of the earlier X5 runs drops that auxiliary scope before general search.

[After repair](results/frames/roles-after.txt) both orders agree with independent search. Only the entire pair of views can share the second result if composition remains visible to it. A reversed label, price or menu must never be inferred from an abandoned search. An additional [test](../../v2/tests/discovery.lisp) checks that registering new proposals in a fork skips occupied names, even though a new agenda's own serial begins at zero.

## How much relation search reaches an X5 task?

### What happens to old guards?

I rescored the four primary workshops at both hours with a newer solver. There is an important compatibility trap. An exported vocabulary can mean the same thing on every task here while carrying a different definition identity. When that happens the guard correctly declines to restrict search. On the latest two states from order 2919, this changed [28 programs and nine verdicts](results/legacy/changes.tsv). Four checked tasks were gained, four lost and one miss became a wrong acceptance. Comparing only the **total checked** would have missed every change.

To isolate this effect I [rebuilt both sets of features](legacy-features.lisp) on the identical 32 demonstrations of each of the 480 tasks. The original code had eight eligible annotations in one state and four of eleven in the other. Old and new agreed on [all 9,120 observations](results/legacy/features.tsv.xz), including the seven annotations which were already ineligible. The eligible guards reject 5,013 potential task and entry combinations. On scoring copies only, assign the corresponding identity to just the twelve previously eligible annotations.

With this correction every [program, verdict, winning route, bank count and judge charge](results/legacy/earlier.tsv) matches the original for all 3,840 decisions. Search costs still differ on 58 and 104 at the two hours and verification costs on 341 and 330. Total work drops by 2.81M and 1.85M. The original X5 results above still use the original prices. This exercise establishes compatibility on the observed panel only. Neither the kernel nor a resumed learner takes the scoring shortcut.

### A learned operation can be in the wrong dictionary

Use all four workshops, the 480 tasks at 5M cells each and the extra 200 checks per task. Thus each line represents 1,920 attempts on 480 tasks. None is new training. The first two rows use the original deployed scope and controls, including the order and degree options where applicable. The other four use type-directed transfer from eligible definitions in the entire archive, without those options or the guidance. Direct uses the original transfer types. The site method permits additional types at intermediate results with an existing consumer. Two more rows test sharing and ordinary subproblems on top of the site method.

| Solver and scope | Hour 1 checked / wrong | Work, M | Hour 10 checked / wrong | Work, M |
|---|---:|---:|---:|---:|
| Deployed | 316 / 15 | 8,351.57 | 307 / 14 | 8,404.21 |
| Deployed with relations | 322 / 16 | 8,339.27 | 314 / 14 | 8,383.82 |
| Direct transfer | 365 / 23 | 8,339.00 | 353 / 19 | 8,413.05 |
| Site method | 424 / 19 | 8,169.87 | 404 / 17 | 8,293.69 |
| Also share finite tables and misses | 424 / 20 | 8,164.26 | 405 / 17 | 8,290.81 |
| Also try ordinary subproblems per question | 421 / 19 | 8,180.52 | 402 / 17 | 8,301.39 |

[Paired results](results/legacy/with-guards.tsv) include every failed search and verification, with judging recorded separately. Add [setup](results/service/setup.tsv) once across the four models at each hour. Deployed costs 5.18M then 16.88M. Transfer setup costs 0.041M then 0.048M for direct and 0.057M then 0.065M with extended types. The large acquisition bills are common to all uses of an earlier state. [Repeating the six arms](service-report.py) after repairing child pricing reproduced all common deterministic fields. The 3,840 earlier direct and deployed controls at hour one also [agree](results/service/control.tsv) under the same schema.

* **Deployment.** Relations gain eight and lose two at hour one, then gain ten and lose three. At each hour all gains and losses occur on the two baseline learners. Each has one higher-order name. The two learners with position transport have none deployed. Even where available, a route can spend work simply checking whether any placement exists. At hour ten there are 1,849 positive charges but only 609 tasks with a site. For the common checked tasks work rises from 351.67M to 367.87M at hour one and from 364.60M to 376.34M at hour ten.
* **Archive.** At hour one the site method gains 66 versus direct and loses seven. At hour ten it gains 56 and loses five. At both hours all four models benefit in count. One first-hour model spends more work. Common successes are again more expensive in aggregate. Restricting to the 424-task sensitivity cut gives 246 / 19 versus 298 / 14 at hour one and 237 / 15 versus 278 / 12 at hour ten. Thus direct overlap with the earlier batteries does not explain the difference.
* **Complexity of the task.** Per 480 attempts at depths 2, 3, 5 and 6 the site method changes the first-hour checked counts from 249, 81, 15, 20 to 256, 109, 33, 26. At hour ten they go from 242, 76, 17, 18 to 248, 102, 31, 23. Even the best of these results leaves most deeper tasks unsolved.
* **Returning a subproblem.** The unpooled diagnostic tries 15,196 ordinary searches at hour one and 15,031 at hour ten for just one body each time. It loses three checked results relative to the shared table alone at **both** hours. Results on the earlier nested-function sample would have given a poor prediction of this return.

Most importantly, **extra access to the learned archive and more time spent learning it have different effects**. With the site method the ten-hour states gain two answers over the one-hour states, lose 22 and spend another 123.82M cells. With relations in deployment they gain 27, lose 35 and spend another 44.55M. The number of typed placements in the site run rises from 81.9M to 164.4M, while verified route wins fall from 130 to 106. This is a concrete instance of the library taxing the search it was meant to shorten.


### Limiting repeated ordinary searches

The [integrated solver](results/legacy/pooled.tsv) shares one allowance across calls with the same arguments. Relative to the separate child allowances, [the change](results/legacy/allowance.tsv) preserved every deployed program, saving another 0.43M and 0.44M cells in the two enabled arms. It now saves 12.73M then 20.83M over deployment without relations. With archive access at hour one, the shared allowance raised the count from 421 / 19 to 424 / 20, changing five programs. At hour ten it changed two programs and raised 402 / 17 to 403 / 17.

The other comparison relevant to adopting this mechanism is against **no ordinary call at all**. With the shared finite table as the control, at hour one that comparison yields no change in verdicts and costs 6.13M more. At hour ten it loses two checked solves, fixes no errors and costs 7.43M more. The ordinary subproblem does something useful on nested tasks. In this X5 test the same capability spends extra work to little effect.


### Is it the extra types or the search?

The [factorial comparison](results/service-factor/effects.tsv) changes two things independently. The archive can supply specializations returning an intermediate result consumed by an existing unary operation. The solver can use constraints on calls when synthesizing a missing argument. Keep the other controls and the earlier unshared tables fixed. The four learners each contribute 480 decisions.

| Types | Use constraints | Hour 1 checked / wrong | Hour 1 work, M | Hour 10 checked / wrong | Hour 10 work, M |
|---|---|---:|---:|---:|---:|
| Original | No | 365 / 23 | 8,339.00 | 353 / 19 | 8,413.05 |
| Extended | No | 365 / 23 | 8,339.00 | 353 / 19 | 8,413.05 |
| Original | Yes | 412 / 17 | 8,219.01 | 393 / 16 | 8,337.26 |
| Extended | Yes | 424 / 19 | 8,169.87 | 404 / 17 | 8,293.69 |

Extra types alone change no program and no aggregate search or verification charge. [Setup](results/service-factor/setup.tsv) rises. With original types, relational search gains 55 and loses eight at hour one, then gains 45 and loses five. Six errors disappear at the earlier checkpoint. Two become checked and four become abstentions. At the later checkpoint all three removed errors become abstentions. Neither comparison adds a wrong answer. Both increase the cost of common successes.

With this search in place, additional types now make a difference. They gain a further 12 and 11 checked results respectively, without losing a checked result, at the cost of two and one new errors. A large fraction of the apparent benefit of a richer library was already available with the original types and a better way of using them. [Per-task results](results/service-factor/scope.tsv.xz) can be paired with [the original rows](results/service/decisions.tsv.xz).

## Learning with the solver that will use the dictionary

The preceding X5 experiments change what can be asked of a frozen model. The next test lets the new search compete **while learning**. Use the [second set of matched streams](compounding.md#does-an-operation-survive-a-change-of-context) at orders 10193 and 12409. The catalog comes first. The subsequent 96 tasks in each stream match the counts of individual operations across two different arrangements. In one pair of streams the recurring pair can itself be a task. In the other pair it only occurs inside larger tasks. Evaluate on 240 different compositions under two input distributions. None of those 480 decisions may feed back into a run. This is a follow-up on previously used data.

### When can a learned name fill a hole?

Splitting the task into two searches left a gap. The independent first search gets up to a quarter of the budget for composing names. The later search used to see only the general dictionary. It could learn a higher-order call, deploy it in the composition dictionary and then spend **zero** work trying to infer its missing argument from the answer.

A [two-operation fixture](stage-probe.lisp) makes the defect visible. One name takes two sequences and a binary function. The other sums a sequence. The target constrains the sum of the results of applying the unknown function pointwise. The data do not specify those intermediate results. The [earlier solver](results/stage-access/before.txt) gets one of four placements of the two names right, only when both are in general search. The [integrated solver](results/stage-access/shared.txt) gets all four in fewer than 556,000 cells apiece and misses all eight attempts with either definition removed. Its term applies the learned operation with the body `u × (v − u)` and sums the result. Both orders of two different validation trials reproduce the independently measured price.

The [search plan](../../v2/task.lisp) now keeps the licensed composition names for indirect uses when relations are enabled. Ordinary enumeration still sees only its own names. No second direct composition bank opens on the same root. The first-stage validation price remains reusable. The second needs both dictionaries, as in [the earlier nested case](#when-does-a-second-search-depend-on-the-first-dictionary). The old split remains available with relations off.

### What changes at service time?

Use the catalog and final checkpoints of both earlier regimes, training with and without relations. On each one, enable relation search in the previous solver. First try letting it compete for time **within** the independent composition search, then instead give the ordinary relation route access to the names left by that search. Use just one instance of each common catalog state. The [paired comparisons](results/stage-access/paired.tsv) retain each model's original 5M search allowance and subsequent review. Each line sums over four catalog releases or sixteen final releases.

| Search allocation | Catalog checked / wrong | Work, M | Final checked / wrong | Work, M |
|---|---:|---:|---:|---:|
| Earlier solver | 132 / 16 | 8,952.82 | 637 / 74 | 35,221.08 |
| Compete in first search | 132 / 16 | 8,953.53 | 637 / 74 | 35,215.46 |
| Share names with second search | 137 / 16 | 8,938.90 | 651 / 74 | 35,174.08 |

Sharing gained five and fourteen checked decisions with no losses or new errors. The [changed programs](results/stage-access/changes.tsv) sharply qualify the result. **All fourteen final gains come from one composition.** It asks for adjacent products, incrementing each, then taking adjacent minima. The new answer uses two learned calls. The first computes adjacent products. The second consumes their neighboring values `u,v` and applies `if u < v then u + 1 else v + 1`. Eight models recover it on ordinary inputs, six on wider inputs. All eight are from the same order. On a different task five wrong answers change to other wrong answers. At the catalog checkpoint an additional absolute-value task accounts for one gain.

The [meter](results/stage-access/summary.tsv) shows another cost. At the final checkpoints, in order 10193, the change costs 1.74M cells with no net gains. In order 12409 it saves 48.74M. Across both orders 7,051 of 7,680 decisions have a positive charge to this route. Of these, 1,644 report no typed placement and cost 0.80M cells on this route. Typed availability alone would badly overstate the breadth of useful transfer.

### What did the route policy actually buy?

At job 139 of the shared learner in order 10193, the policy trial cost **53,834,221** cells. The 24 validation tasks retained three correct and one wrong answer and saved 125,485 search cells. This was enough for adoption. [A replay from primitives](model-price.py) reproduced every deterministic event through that job. [Repricing](price-policy.lisp) reproduced all 24 before and after decisions and prices. The following comparisons use the same definitions and only the learner's own model block. They exclude every transfer task.

Positive numbers mean fewer search cells than without a policy. The first row uses the 24 tasks that selected it. The remaining 40 are from the same block. The 5M row is the additional criterion under the optional confirmation rule, measured here on the fixed model.

| Cases and budget | Without advice, checked / wrong | Learned table, checked / wrong | Saved by table | Saved by unreachable key | Saved after repair |
|---|---:|---:|---:|---:|---:|
| First 24 at 1M | 3 / 1 | 3 / 1 | 125,485 | 124,872 | 613 |
| Other 40 at 1M | 11 / 0 | 10 / 0 | −646,884 | −647,333 | 449 |
| All 64 at 1M | 14 / 1 | 13 / 1 | −521,399 | −522,461 | 1,062 |
| All 64 at 5M | 16 / 0 | 16 / 0 | 937,772 | 937,308 | 464 |

**The confirmation rule would have allowed this change at that state.** The expanded panel at 1M loses an answer, but confirmation checks the expanded panel at 5M. [Either routing or name ordering alone](results/inference/price.tsv) can reproduce the loss. [A nonempty table with no reachable key](results/inference/schedule.tsv) does too. On case 190, the empty table solves in 227,795 cells and the unreachable key leads to a miss in 1M. A search in a private grammar received 75% of its own nominal cap simply because advice was enabled. An early miss leaves more work to the next grammar. This changes both the answer and its price.

[The controls](results/inference/contrast.tsv) separate retaining the advice throughout from switching priorities at step boundaries while supplying the full remaining budget. Both gave identical decisions and prices on this panel, as did [the repaired kernel](results/inference/repaired.tsv). It recovered the lost answer and matched every empty-table price when the key was unreachable. With the learned advice, savings on common successes among the 24 fell from 62,451 cells to **15**. A fresh learner still adopted the policy after spending 53,959,093 cells. Even at 613 saved per repetition of the panel it would need 88,025 repetitions to cover that one job. The selection test measures a local improvement. It establishes no return on the cost of learning.

### What changes during training?

At each of the eight matched stream and order combinations I trained once with the old solver (`basic`), once with relations confined to the general names (`rel`), and once with access to both dictionaries (`shared`). Each run starts with an empty library. Every one of the [basic controls](results/inference/control.tsv) agrees with the earlier confirmation on its deterministic job trace, definitions and original service results. In the comparison below the catalog stage is the same for all four streams within each order and method. The **final** counts include eight learners per method. Thus the 3,840 service decisions for each method concern 480 tasks.

The first transition has an instructive reversal. [Training](results/inference/learning.tsv) with relations on general names increases the number of checked stream answers from 281 to 305 across 768 attempts, without an error on the wider sample. It costs an additional 2,143,451,718 cells. The number of deployed names falls from 137 to 133 summed over learners. Only four of the latter are stream names. The eight learners recover 57 catalog operations apiece on the wider check.

| Change on the final releases | Before checked / wrong | After | Gains / losses | Paid cells saved |
|---|---:|---:|---:|---:|
| Turn on relations after basic training | 315 / 38 | 315 / 38 | 0 / 0 | −304 |
| Retrain with relations, leave them off at service | 315 / 38 | 314 / 36 | 47 / 48 | −58,188,624 |
| Turn on relations after training with them | 314 / 36 | 322 / 36 | 8 / 0 | 40,093,545 |
| Train and serve with relations from the outset | 315 / 38 | 322 / 36 | 55 / 48 | −18,095,079 |

These comparisons use [paired tasks](results/inference/paired.tsv). In the last row six new wrong answers replace eight earlier errors. After charging for the change in training, restore and use, one workload per learner costs a further **2,160,888,813 cells**. Counting the 32 checked decisions won by the observation route gives another answer to a different question. Only eight were lost on switching that route off after training. An operation can substitute for a computation the solver already knows how to do.

The [omissions](results/inference/omissions.tsv) show no individually unambiguous improvement on these tasks by any of the five deployed stream names under basic training or the four with general relations. This is the strict test used in the earlier X5 experiment, including per-task damage and the price on mutual successes. The [program changes](results/inference/changes.tsv) include changes to old answers even when no stream name survives into the winning term.


### A stronger consumer can train a weaker library

Giving relational search access to both dictionaries raises the checked stream solutions to 312/768 with no errors on the wider check. The eight learners now spend 53,684,893,098 cells and deploy 129 names between them, six from the stream. None of these six passes the [strict omission test](results/inference/omissions.tsv) at service.

| Comparison on final releases | Before checked / wrong | After | Gains / losses | Paid service cells saved |
|---|---:|---:|---:|---:|
| Use both dictionaries after training with both, compared to switching relations off | 279 / 26 | 308 / 26 | 29 / 0 | 110,400,701 |
| Retrain with both dictionaries, using both at service throughout | 329 / 36 | 308 / 26 | 28 / 49 | −95,634,168 |
| Move from general to both during training and service | 322 / 36 | 308 / 26 | 28 / 42 | −74,141,751 |
| Move from basic to both during training and service | 315 / 38 | 308 / 26 | 68 / 75 | −92,236,830 |

The first row's 29 gains concern just **four** generating expressions. The second row is a controlled change to learning. The baseline uses the earlier libraries trained with general relations and allows the new solver to use all their names. Retraining loses more answers than it gains, with ten errors becoming misses and no new errors. This is a genuine trade. In the last row [198 answers change program or availability](results/inference/changes.tsv), 17 errors become misses and five misses become errors. The change saves 16,030,711 search cells on mutual successes. [Including training, restore and a single workload](results/inference/paired.tsv) adds **10,412,235,466 cells**. These comparisons use the scheduler preceding the repair.

### Two ways to lose at the catalog checkpoint

The [dictionary interventions](results/inference/releases/pairs.tsv) use the common catalog releases. Positions in these experiments refer to the two training orders. No intervention is scored as learning.

* **10193.** The shared release gives 57 checked and seven wrong. Remove only its routing advice and the same 480 problems yield 61 and six, saving 12,820,431 cells. The direction holds across the four ways to include or omit two general names while retaining 18 composition names. The old advice reduced the allowance for the first search from about 1.25M to 937,500. The four restored answers cost 989,378 to 1,221,219 there. Restoring the allowance under the learned priorities also recovers 61 and six, though still charging 570,937 cells more than removing the advice. One previously wrong answer becomes a miss.
* **12409.** Neither release has advice, words or a general dictionary. Five composition names yield five checked and one wrong. Substitute the earlier set under the same solver and the result is 13 and three, with ten gains and two losses. The [intersection of four names](results/inference/releases/members.tsv) gives three and one. Adding just the earlier higher-order operation to the five keeps the result at five and one. Removing the adjacent-maximum name and its caller from the earlier release leaves seven and two. An operation that is useful in a composition need not pay for itself in another set of names.

### Was the changed definition responsible?

Only one of the 85 archived programs differs at 12409. `disc00079` computes adjacent maxima by calling `disc00056` with a two-argument function. The new body calls `disc00001` for maximum where the old one used the comparison directly. `disc00081` depends on `disc00079`. Restoring the earlier eleven deployed names with the new body takes twelve names to close dependencies and still gives 13 checked and three wrong. How did this group come to be rejected?

I [reconstructed the first decision](vote.lisp) on the changed definition in the final sweep of the initial campaign. The action compares retaining the definition and its caller with removing both. The trials below use only the learner's 64 admission examples. The two original comparisons at jobs 106 and 108 reproduce every verdict and search price. All positions are zero-based.

| Solver | Names before decision | Gains at 1M | Lost position at 1M | At 5M |
|---|---|---:|---|---|
| Earlier | Earlier | 6 | None | Keep |
| Earlier | Shared | 4 | 55 | Keep |
| Shared | Earlier | 6 | 16 | Keep |
| Shared | Shared | 4 | 55 | Keep |
| Relations off | Earlier | 6 | None | Keep |
| Relations off | Shared | 4 | 55 | Keep |

[Switching the implementation](results/inference/vote/votes.tsv) and closing the dependencies reproduced this table in both directions. The veto at 55 follows the **membership**. With the earlier membership, changing the solver alone introduces a different veto. On [position 55](results/inference/vote/changes.tsv), the actual later solver without the pair succeeds in 123,094 cells. With it the first stage reaches its limit, then the whole trial misses. At 5M the first stage can spend 489,317 cells and succeed. Across all twelve crossed comparisons, the longer allowance removes every veto here.

This is one local decision. It does not establish what a different sequence of votes would have learned. The veto correctly enforced the 1M service promise on this panel. A program can preserve all outputs on the examples and still change the cost of finding another program, or whether a composition fits in its slice. That is why tests of interchangeability have to name the search, context and budget.

### Does priority alone improve the release?

The [scheduler repair](contracts.md#when-a-policy-has-nothing-to-say) separates advice from the allowance for one step. Repeat the comparison on two catalog checkpoints and the eight final dictionaries, all on the **same** 480 transfer questions. In the [replay](results/priority/identity.tsv) an unreachable key and an empty policy now agree on **all 4,800** decisions. Removing policy also reproduces the former unguided runs on all deterministic fields.

| [Paired intervention](results/priority/total.tsv) | Before, checked / wrong | After | Gained / lost | Service cells saved M |
|---|---:|---:|---:|---:|
| Repair, same dictionaries | 370 / 34 | 378 / 33 | 8 / 0 | 24.54 |
| Add old advice under the repair | 378 / 33 | 378 / 33 | 0 / 0 | −0.59 |
| Retrain after repair | 378 / 33 | 378 / 33 | 0 / 0 | −0.68 |
| Use the new advice after retraining | 378 / 33 | 378 / 33 | 0 / 0 | −0.59 |
| Use relation search after retraining | 343 / 33 | 378 / 33 | 35 / 0 | 130.21 |

The first row compares applying the old dictionaries under the old and repaired solver. Search on the 370 shared successes actually **rose** by 5.20M. The eight gains are [four decisions repeated](results/priority/changes.tsv) at the catalog and indirect B releases of order 10193, covering three recipes. A further wrong fit turns into a miss. The 35 gains in the final comparison are seven distinct decisions about four recipes. These counts measure the effect of each intervention on this workload. They cannot support 35 independent claims of transfer.

The eight [retrained learners](results/priority/learning.tsv) spend 53,683,085,010 cells together. They get 312/768 checked stream results and deploy six of them. Each gets 57/61 on the catalog. The [154 omissions](results/priority/omissions.tsv) remove an active entry and its dependents before repricing the solver. In 146 cases the omitted entry occurs directly in a checked answer. In 76 cases restoring the omitted definitions costs at least one checked answer elsewhere. Only **52** restorations avoid a worse outcome on every task and improve at least one outcome or save work both overall and on shared successes. Occurrence in a successful derivation is poor evidence for keeping a definition in every subsequent vocabulary.
