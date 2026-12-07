# The scheduler's predictions of cost: the cause of the error, the correction, and what moved

*Implementation notes of 3 December 2026. This is a record: its figures were measured on that
day, on the kernel of commit `01e2eb3` ("the kernel as it was") and on that kernel with the
correction described here ("the corrected kernel"). Later changes are not carried into it. The
current state is in `../README.md`.*

## Your answers of 3 December

I had put four decisions on X4 to you. These are your answers, in your words, and what was done about each.

| | The decision | Your answer | What was done |
|--:|:--------------------|:--------------------------|:------------------------------|
| 1 | Correct the scheduler's predictions of cost in the kernel, then measure again | "Yes, measure again." | Built, and everything measured again. This note. |
| 2 | Passes by type as the default | "What's the complexity cost of this? What about complexity moving forward? It seems like a win." | Measured. The gain did not outlast the correction, so the default is left off. See "Passes by type" below. |
| 3 | An integer word scored by the bits it tells | "Bits are fine." | Nothing to change. Decision 11 stands. |
| 4 | The gate of X4 | "Relax the gate, but make careful note for re-examination in light of harder tasks." | The note you asked for is `x4-gate-relaxed-2026-12-03.md`. |

You also said that the machine has 32 GB of memory and that two sessions share it. What each run takes is under "Memory" below.

## What a prediction is for

A problem is worked on by several routes at once. Before each step, the scheduler asks every route that is still live what its next step will cost, in cells, and steps the route that gives the lowest figure. The predictions are only ever compared with each other. If all of them were low by one factor, the search would be the same search. If some are low by a larger factor than others, the routes that look cheaper than they are get stepped first, and work goes the wrong way.

The second reader of the record had shown on 2 December that the predictions were unevenly low: the leaf route of the root problem spent 4.5 times what it predicted, and the other routes 8 to 12 times. I had not found why.

## The cause

**How it was measured.** A step of a route such as `tabulate` is made of steps of its sub-problems. So I took every step that did its work itself, which is every step with no step of a sub-problem inside it. On the 339 held-out tasks of X4 in the default search (arm 2), these steps hold all the cells of the search but one in ten thousand. Each step was put in a group by three things: what its problem is asked for, its route, and what the step did. Nearly all of them are steps of a leaf route, and a step of a leaf route does one of two things.

- An *enumeration step* evaluates the candidates of one level of the bank on every row, and stores one term for each new class. A level is all the terms of one cost.
- A *comparison step* takes the candidates of a level that have the wanted type and compares each with the wanted column, one row at a time. It stops reading a candidate at the first row that differs, and it stores nothing. This is the early comparison.

The problems are named here by what they are asked for. The *root* is the task itself. A `tabulate` poses two problems, the *length* and the *element*. A scan poses its *step*. Those four have a wanted column: the kernel knows, row by row, what the answer must give. Two kinds of problem have none. The *start and step of a fold* are found together, and the *element under an aggregate* sits inside a library function. For these there is nothing to compare a candidate with. Each candidate is put into the construct and checked forward, by the evaluator, inside the enumeration step.

| The problem | What the step did | Steps | Cells predicted, in millions | Cells spent, in millions | Spent for each cell predicted |
|:--------------------------|:--------------|------:|------:|------:|------:|
| Root | comparison | 1,565 | 95.3 | 293.2 | 3.1 |
| Root | enumeration | 538 | 36.2 | 299.9 | 8.3 |
| Length of a `tabulate` | comparison | 573 | 14.5 | 16.0 | 1.1 |
| Element of a `tabulate` | comparison | 525 | 31.5 | 26.3 | 0.8 |
| Element of a `tabulate` | enumeration | 215 | 18.8 | 287.5 | 15.3 |
| Step of a scan | comparison | 158 | 4.5 | 4.2 | 0.9 |
| Step of a scan | enumeration | 66 | 4.9 | 70.0 | 14.2 |
| Element under an aggregate | enumeration | 608 | 41.8 | 530.0 | 12.7 |
| Start and step of a fold | enumeration | 626 | 52.4 | 656.0 | 12.5 |
| Any | the test of the reorienting route | 677 | 0.01 | 10.4 | about 960 |

The root's enumeration steps come to 8.3 only because of their last level. At levels 3 and 4 they spend 17.2 and 14.4 times the prediction. At level 5 the budget ends the step before the level is done, and the figure is 2.7.

So the error does not go with the route. It goes with what the step does. An enumeration step costs 12 to 17 times what was predicted, on every kind of problem. A comparison step costs 0.8 to 3.1 times.

**What the predictions counted, and what the steps cost.**

- *An enumeration* was predicted at one cell for each row of each candidate. The unit of work is one operator applied on one row, and a library function is not one operator: applying it costs the cells of its body. Over these steps, one candidate on one row cost 12.1 to 14.8 cells.
- *A comparison* was predicted at two cells for each candidate of the level, whatever its type. A comparison in fact reads 1.02 to 1.22 rows of each candidate it compares, so nearly every candidate fails on its first row. A row costs 13 cells where a sequence is wanted, and between 1.5 and 9 where an integer is wanted. And only the candidates of the wanted type are compared, which is a part of the level. The two errors partly cancel, which is why a comparison was predicted within a factor of 3.

**Why it sent work the wrong way.** A problem that has a wanted column takes comparison steps and enumeration steps in turn. A problem that has none takes enumeration steps only. So every step of a fold or of an aggregate was predicted 12 to 13 times too low, while the comparisons of the root's leaf route, which are half of its work, were predicted 3 times too low. Beside a comparison of the root, a step of a fold looked four times cheaper than it was, and the scheduler took the step of the fold.

**Two controls.** Plain search has no comparison steps, so by this account its predictions were low by nearly one factor throughout, and the correction should change almost nothing there. That is what was found. Plain search on the battery (arm 1) gives the same verdict on every one of the 339 tasks with the correction as without, and 0.2% more cells. The ladder of X3 without the early comparison takes 236.47 million cells without the correction and 236.52 million with it.

**A correction to what I wrote on 2 December.** In `x4.md` I wrote that the error "is larger on those routes", that I had not found why, and that "the uneven error comes to a weight between 2 and 4" on every route but the leaf route. The first is true of the totals and misleading: the routes differ because they are made of different kinds of step. The estimate drawn from the second was too high. I expected the correction to recover 6 to 12 of the 14 tasks that a weight on the routes recovers. It recovers 4, and a weight on the routes recovers 10 more on top of it. See "What a choice among routes would still give" below.

## The correction

The kernel now counts what each operator costs, and predicts with that.

- **The count.** Each search keeps a small table. For each operator it holds the cells that the operator's candidates have been charged so far in this search, and the rows they were evaluated on. The first divided by the second is the operator's *cost of a cell*: 1 for an operator such as `+`, and the cells of its body for a library function. An operator that has not been applied yet is counted at 1. All the banks of one search share the table, so a bank that is made late knows what the earlier banks learned.
- **An enumeration** of a level is predicted as the rows, times the sum over the level's candidates of the cost of a cell of each candidate's operator.
- **A comparison** of a level is predicted as one row of each candidate of the wanted type, at the cost of a cell of its operator.

The code is in two places. `store.lisp` keeps the count where a candidate is charged (`stage-candidate`), reads it (`cell-cost`), and counts the candidates of a level with their costs, for all types or for one (`level-candidates`). `synth.lisp` makes the two predictions (`predicted-level-cost`, and `compare-cost` inside the leaf route).

**Choices I made in it.** None of them was put to you, because none costs complexity or time beside its alternative. They are listed so that you can overrule one.

1. *The table belongs to one search and starts empty.* Nothing is carried from one task to the next. The first level of the first bank of a search is therefore predicted at one cell a row, as before, and is small. Carrying the table across tasks would be the first thing a search reads from past searches, which is the question of reflection, and it is not needed for the predictions to be even.
2. *A search that is held back for an audit test has a table of its own.*
3. *The test of the reorienting route still predicts one cell for each row* and spends several hundred times that. Over all the problems of arm 2 it is 8.7 million cells on the corrected kernel (10.4 million on the kernel as it was), which is under half a percent of that arm's cells. I left it. Three other small kinds of step are also still predicted too low: the reorienting route's own enumerations, the steps of a leaf route that only build conditionals, and the steps in which a problem catches up on a level that another problem has already enumerated in a bank they share. Together they are 3 million cells.

    Two routes of the root problem are also still predicted too low. The measurement above does not show them, because it counts a step in the problem that did the work, and their work is done in the problems they pose. The record shows them (`make record`, the steps of the root problem by route). The route that selects with the output aligned spent 0.6 million cells on 95 steps, 100 times what it predicted. The route that selects and checks forward spent 0.6 million cells on 18 steps, 4,200 times what it predicted. They have two causes. For the first route, nearly all of the cells are the reorienting test again, made in the problems that this route and the `where` route pose (16 steps and 0.63 million cells between them). For the second, the cause is in `sub-route` in `synth.lisp`, on which every route that works through one sub-problem is built: it predicts the number of rows of its problem for its first step, in which it makes the sub-problem and takes that problem's first step. That first step is the enumeration of a level, which the sub-problem itself predicts within 4% (584,169 cells predicted, 604,716 spent). On the kernel as it was, the two routes spent 1.9 and 0.6 million cells, at 10 and 2,800 times their predictions (`gates/results/rulings/all-five-together/record.txt`). I left both: together they are 1.2 million cells, under 0.1% of arm 2.
4. *The cost of a cell is a mean over the whole search so far,* not over recent steps.

**What it costs.** 38 lines (23 in `store.lisp`, 15 in `synth.lisp`) and 10 points of complexity: the kernel goes from 2,055 to 2,065 points. Keeping the count takes no time that the clock shows: the default search took 62.6, 60.9 and 61.0 seconds without it and 61.4, 60.8 and 59.7 with it, in runs that took turns. Making the predictions takes 0.06 seconds of a run of 54 seconds, by SBCL's profiler.

The seconds of the default search fall by less than its cells do, 11% against 17%. The prediction code is not the reason, by the figure just given. The cells that are left are a different mix of work, and I did not time the kinds of cell apart.

## What moved

### The predictions

The same measurement on the corrected kernel, beside the one above.

| The problem | What the step did | Spent for each cell predicted, before | After |
|:--------------------------|:--------------|------:|------:|
| Root | comparison | 3.1 | 0.72 |
| Root | enumeration | 8.3 | 0.53 |
| Length of a `tabulate` | comparison | 1.1 | 1.01 |
| Element of a `tabulate` | comparison | 0.8 | 0.89 |
| Element of a `tabulate` | enumeration | 15.3 | 0.76 |
| Step of a scan | comparison | 0.9 | 0.91 |
| Step of a scan | enumeration | 14.2 | 0.95 |
| Element under an aggregate | enumeration | 12.7 | 0.78 |
| Start and step of a fold | enumeration | 12.5 | 1.04 |
| Any | the test of the reorienting route | about 960 | about 380 |

The kinds of step were apart by a factor of 19, from 0.8 to 15.3. They are apart by a factor of 2 now, from 0.53 to 1.04. A prediction is now a little high and no longer low. The reason is that a prediction is for a whole level, and a step that finds the answer, or that the budget ends, stops before the level is done. The root's enumeration is the lowest for that reason: its steps at level 5, each of which the budget ended, spend 0.3 of what was predicted, and its steps at levels 3 and 4 spend 0.8 and 0.7.

The first step of a problem also makes the problem's bank and routes, and no route predicts that work. It is in these figures, in the group of whichever route was stepped first.

### X4

The seconds are those spent on the 339 held-out tasks. Every run had an SBCL process of its own, and the two kernels took turns, arm by arm, in one block. Arm 2 was run three times on each kernel, arms 3 and 6 twice, and plain search once. The cells of an arm were the same in every run.

| Arm | Kernel | Sound | Impostors | Not determined | Unsolved | Cells, in millions | Seconds, each run |
|:--------------------------|:----------|------:|------:|------:|------:|------:|:--------------|
| 1, plain | as it was | 269 | 5 | 7 | 58 | 4,521 | 129.5 |
| 1, plain | corrected | 269 | 5 | 7 | 58 | 4,531 | 133.5 |
| 2, early comparison (the default) | as it was | 292 | 2 | 20 | 25 | 2,199 | 62.5, 61.2, 63.3 |
| 2, early comparison (the default) | corrected | 297 | 2 | 22 | 18 | 1,815 | 56.8, 53.8, 55.6 |
| 3, passes by type | as it was | 293 | 2 | 21 | 23 | 1,964 | 58.3, 55.6 |
| 3, passes by type | corrected | 297 | 2 | 22 | 18 | 1,803 | 55.3, 53.4 |
| 6, passes by type and verb tables | as it was | 294 | 3 | 20 | 22 | 1,940 | 52.8, 53.1 |
| 6, passes by type and verb tables | corrected | 298 | 2 | 22 | 17 | 1,771 | 50.4, 50.3 |

In arms 2, 3 and 6 every task that is not determined has a program that fits its rows; the kernel reports that the rows do not decide between it and another. Of the seven in plain search, one has no program.

The default search solves five more tasks soundly and takes 17% fewer cells and 11% fewer seconds. On the 292 tasks that it solves on both kernels it takes 31% fewer cells (809 million before, 559 million after). The 18 tasks that stay unsolved cost their whole budget on both, which is 900 million cells, half of what is left.

**Task by task.** No task that was sound in arm 2 or arm 3 is lost.

| Arm | Unsolved before, sound after | Unsolved before, not determined after | Other moves |
|:----------|:--------------------------|:--------------------|:--------------------------|
| 2 | `task-0274`, `0449`, `0971`, `1016`, `1078` | `task-0244`, `0320` | none |
| 3 | `task-0274`, `0449`, `0971`, `1016` | `task-0320` | none |
| 6 | `task-0274`, `0449`, `0806`, `0971`, `1016` | `task-0320` | `task-0076` was an impostor and is now reported as not determined. `task-0704` was sound and is now unsolved. |

`task-0704` in arm 6 is the one loss. On the kernel as it was, its answer came at 50,000,029 cells, at the very end of the budget of 50 million. On the corrected kernel that arm reaches the budget without it. Arms 2 and 3 do not solve it on either kernel. `task-0806` is the task on which the gate's clause "no answer lost" failed before; arm 6 now solves it at 30 million cells.

**The other arms of X4** were run once each on the corrected kernel, in one block.

| Arm | Sound | Impostors | Not determined | Unsolved | Cells, in millions | Seconds |
|:------------------------------------|------:|------:|------:|------:|------:|------:|
| Plain, with the library in a random order (two orders) | 269, 269 | 6, 10 | 7, 6 | 57, 54 | 4,437, 4,444 | 123.3, 123.5 |
| Plain, with the library ordered by counts of past use (arm 4) | 266 | 10 | 6 | 57 | 4,444 | 123.5 |
| Early comparison, a level at a time | 285 | 4 | 22 | 28 | 2,479 | 70.7 |
| The verb tables used to order the comparisons of the last step (arm 5) | 283 | 4 | 22 | 30 | 2,432 | 85.6 |
| The verb tables used to leave out comparisons of the last step (arm 6 in its first form) | 282 | 4 | 21 | 32 | 2,592 | 89.5 |
| Arm 6 with the integer words that the plan's score chooses | 298 | 2 | 22 | 17 | 1,784 | 49.3 |

This block was later than the one above, so its seconds are not to be set beside the seconds there. What these arms say is what they said on 2 December. The order of the library hardly matters. Counts of past use, as an order of the library, solve three fewer tasks and return five more impostors than plain search. Both uses of the tables at the last step solve fewer tasks, and take a fifth more seconds, than the comparison made a level at a time, which has no tables. And the integer words chosen by bits give the same 298 tasks as those chosen by the plan's score, with 0.7% fewer cells.

### X1, X2 and X3

X1 and X2 pass, and they do not use the scheduler. X3 passes with the same verdict on each of its 16 specs: 11 sound, 5 not determined, no impostor. `map-adjacent`, which a change of order could have moved, is not determined as before.

| Run of the ladder | Cells before, in millions | After | Verdicts |
|:------------------------------|------:|------:|:--------------|
| The gate's run | 182.1 | 161.3 | the same 16 |
| Each spec alone, with an empty library | 406.4 | 406.8 | the same |
| Without reorienting a requirement | 180.1 | 161.3 | the same |
| Without the inverse row | 159.7 | 187.5 | the same |
| Without the decode row | 177.6 | 158.8 | the same |
| Without the scan row | 183.6 | 163.2 | the same |
| Without the index row | 182.1 | 161.3 | the same |
| Without the evidence rule | 515.7 | 560.9 | the same, with the same two impostors |
| Accepting the first fit | 74.7 | 70.2 | the same |
| Without the early comparison | 236.5 | 236.5 | the same |
| With passes by type | 182.3 | 161.3 | the same |

One line changes its sense. On the kernel as it was, the ladder cost less without the inverse row than with it (159.7 against 182.1 million). On the corrected kernel it costs more without it (187.5 against 161.3). So the inverse row pays for itself on the ladder now, by 14%. The run without the index row takes exactly the cells of the gate's run on each kernel (182,051,574 and 161,292,983), so the index row does nothing on the ladder.

The seconds of the gate's run did not fall with its cells: 9.2 seconds before and 9.6 after, one run each. Nearly all of both is one spec, `seq-corr`. I did not find out why.

### The record of a search

On the 339 held-out tasks in the default search, the record had 4,940 problems and 21,512 steps. It has 5,450 problems and 22,589 steps now, and the cells of the root problems' steps still add up to the ledger's total. The first reader, `route-calibration`, gives this:

| The problem's hole | Route | Steps before | Spent for each cell predicted, before | Steps after | After |
|:--------------------------|:----------|------:|------:|------:|------:|
| Root | leaf | 2,155 | 4.5 | 2,171 | 0.6 |
| Root | `tabulate` | 5,362 | 9.8 | 5,940 | 1.1 |
| Root | aggregate | 1,483 | 11.2 | 1,363 | 0.6 |
| Root | scan | 343 | 8.1 | 247 | 1.1 |
| Root | reorient | 362 | 428 | 362 | 63 |
| Length of a `tabulate` | leaf | 800 | 1.2 | 904 | 1.0 |
| Element of a `tabulate` | leaf | 744 | 6.2 | 885 | 0.8 |
| Element under an aggregate | leaf | 4,602 | 12.6 | 4,774 | 0.8 |
| Start and step of a fold | leaf | 626 | 12.5 | 633 | 1.0 |

The second reader, `construct-table`, still shows problems posed in vain. A fold posed 601 problems, of which 83 were solved, for 450 million cells (before: 549, 83, and 656 million). An aggregate posed 4,012, of which 76 were solved, for 414 million (before: 3,596, 76, and 532 million). The element of a `tabulate` was posed 172 times and solved 18 times, for 736 million (before: 124, 10, and 995 million).

### Where the cells go, by the route of the root problem

| Route of the root problem | Arm 2 before, in millions | Arm 2 after | Arm 6 before | Arm 6 after |
|:--------------------------|------:|------:|------:|------:|
| Leaf | 593 | 739 | 573 | 691 |
| `tabulate` | 1,194 | 828 | 1,012 | 833 |
| Aggregates | 179 | 142 | 176 | 139 |
| `fold` | 105 | 50 | 58 | 50 |
| Scan | 76 | 7 | 70 | 8 |
| The first step of each task, and the rest | 51 | 50 | 51 | 50 |
| All | 2,199 | 1,815 | 1,940 | 1,771 |
| Share that is not the leaf route | 73% | 59% | 70% | 61% |

The correction took 366 million cells from `tabulate`, 55 million from `fold`, 69 million from the scan and 38 million from the aggregates, in arm 2, and the leaf route does 146 million more. The leaf route gives nearly every answer of this battery, and it still gets only two cells in five.

## What a choice among routes would still give

The predictions are even now, so what is left is the policy itself. The scheduler steps whichever route has the cheapest next step, and knows nothing of which route tends to give the answer. On 2 December I measured what such knowledge would be worth by multiplying the predicted cost of every route but the leaf route by a weight. That measurement was made again on both kernels, in arm 6.

| Weight on every route but the leaf route | As it was: sound | Unsolved | Cells, in millions | Corrected: sound | Unsolved | Cells, in millions |
|:------------------------------|------:|------:|------:|------:|------:|------:|
| 1, the search as it is | 294 | 22 | 1,940 | 298 | 17 | 1,771 |
| 2 | 300 | 17 | 1,707 | 303 | 12 | 1,599 |
| 4 | 306 | 11 | 1,447 | 305 | 9 | 1,502 |
| 8 | 307 | 9 | 1,390 | 307 | 7 | 1,429 |
| 16 | 308 | 8 | 1,340 | 308 | 6 | 1,406 |
| The weights from counts | 308 | 8 | 1,273 | 308 | 7 | 1,327 |
| The leaf route alone | 308 | 8 | 1,189 | 308 | 8 | 1,189 |

Every row with a weight has three impostors, on both kernels. The weights from counts are those of 1 December: each route's predicted cost is multiplied by how seldom that route gave the answer on the other half of the tasks (39 for `tabulate`, 91 for the scan, 137 for `fold`, 274 for the rest). The last two rows are not searches one could run in general. The weights from counts fit this battery, where every answer is a composition, and on the ladder they would hold the right route back. The leaf route alone is what a perfect choice would cost here.

Three things follow.

1. *A choice among routes is still worth ten tasks and a quarter of the cells on this battery, after the correction* (298 to 308 sound, 1,771 to 1,327 million cells). That is knowledge of the tasks and not an error of prediction. It is what reflection is for, and it is the README's item on what a search may read from past tasks.
2. *The correction recovered less than I had estimated.* On the kernel as it was, the weights were worth 14 tasks and 667 million cells. The correction alone recovers 4 of the 14 tasks and 169 million cells, a quarter of the 667. I had estimated 6 to 12 tasks and a third to three quarters of the cells.
3. *With a weight of 4 or more, the kernel as it was takes 3 to 5% fewer cells than the corrected one.* My explanation comes from the table of the cause and not from a trace. The old error cut two ways. It made the steps of a fold and of an aggregate look cheap, which the correction mends. It also made the comparisons of the root's leaf route look three times cheaper than the comparisons of the sub-problems of `tabulate`, which were predicted about right. On this battery the leaf route is the right one, so that second error helped, as a hidden weight toward it. Once an explicit weight favours the leaf route, only the helpful half of the old error is left. I do not take that as a reason to keep the error: which route is likely to give the answer should be something the kernel learns and can state, not a side effect of a miscount. But it is a fact about this battery, and it is why the corrected kernel is not ahead in every row.

## Passes by type: your question

You asked what turning on passes by type costs in complexity, now and going forward, and said that it seemed like a win. It was a win on the kernel as it was. It is not one on the corrected kernel, and I have left the default off.

**What it is.** With `*defer-mode*` set to `:types`, each level of a bank is gone through in two passes. The first pass evaluates the candidates whose type some operator can take on to the wanted type in one step. The level above is then compared on what is there. Only if that finds no answer does the second pass evaluate the rest.

**What it gives now.**

| | Arm 2, no passes | Arm 3, passes by type | Difference |
|:------------------------------|------:|------:|:--------------|
| The kernel as it was: sound tasks | 292 | 293 | one more |
| The kernel as it was: cells, in millions | 2,199 | 1,964 | 11% fewer |
| The corrected kernel: sound tasks | 297 | 297 | none |
| The corrected kernel: cells, in millions | 1,815 | 1,803 | 0.7% fewer |
| The corrected kernel: seconds | 55.6 | 54.4 | about 1 second |
| The ladder of X3, corrected kernel: cells, in millions | 161.29 | 161.33 | none |

**Why the gain went away.** On the kernel as it was, none of the gain was in the work that the passes are meant to save. The leaf route of the root problem spent 593 million cells without the passes and 596 million with them. The whole saving was in the other routes: `tabulate` spent 183 million fewer, `fold` 41 million fewer, the scan 14 million fewer. So the passes had changed which route the scheduler stepped. With a level in two passes the leaf route offers smaller steps, with smaller predictions, and is stepped sooner. That is my explanation of how, and I did not trace it step by step. What is measured is where the cells were saved. In effect the passes were mending part of the error in the predictions, by accident.

On the corrected kernel the passes do what they are for, and it is small. The leaf route of the root spends 20 million cells fewer with them (739 against 719 million), the other routes 8 million more, and the total is 12 million fewer out of 1,815. This agrees with `make ceiling`, run again on the corrected kernel: the candidates that the types alone put off hold 3.1% of the level below an answer.

**What it costs in complexity now.** Turning it on adds no code: the mechanism is in the kernel already, behind the switch. What the mechanism itself costs, I estimated from the complexity tool's score for each function. I did not build a kernel without it.

| Part | Points | How I know |
|:------------------------------------|------:|:--------------------------|
| Functions of `store.lisp` that exist only for passes: which operators can take a type on, the ranks of a level, the window of classes that a pass added | 43.5 | the tool's score for each |
| Functions of `synth.lisp` that exist only for passes | 16.5 | the tool's score for each |
| Branches for passes inside the enumeration, the choice of the next candidate, the comparison of a level, and the leaf route | about 37 | my reading of the branches |
| All of it, for passes by type | about 100 of 2,065, and about 250 lines | |
| The judgement by verb tables that arm 6 adds to it, in `vocab.lisp` | 74 | the tool's score for each |

So the mechanism is about 5% of the kernel.

**What it costs going forward.** These are my reading of the code, not measurements.

- *It cannot be taken out while the vocabulary stays.* Arm 6 acts through it: the verb tables give a candidate its rank, and the passes are what a rank means. You relaxed the gate of X4, so the vocabulary stays, and the passes stay with it whether they are the default or not.
- *As the default it could not be retired later without a new measurement.* Today it is one of the arms that can be removed if the vocabulary goes.
- *It adds states to the leaf route.* A level can be between two passes, and every later change to the leaf route, to the early comparison or to the rule about rivals has to say what happens in that state. One such case is already known: `task-0076` in arm 6, where a fit was found between two passes, before the classes that its rival needs were stored, and an impostor was returned (`rulings-2026-12-02.md`). On the corrected kernel that task is reported as not determined. The limit of the rival check that let it through is still there.
- *Banks are shared between problems,* and a bank that is between two passes is in that state for every problem that reads it.

**What I recommend.** Leave it off. By your rule, a choice that costs neither complexity nor time need not be made, and on the corrected kernel this one changes no answer and moves the cells by less than 1%. If harder tasks show a larger level below the answer, it is examined again together with the vocabulary; the gate's note lists it. Say so if you would rather have it on: it is one line.

## Memory

Every run of this round had a heap limit of 8 GB, and only one SBCL process of mine ran at a time. The peak of resident memory was read from the operating system while each ran.

| Run | Peak memory |
|:------------------------------------|------:|
| `make test` | 0.1 GB |
| X1 | 0.5 GB |
| X2 | too short to read |
| X3 with all its ablations, the kernel as it was | 4.9 GB |
| X3 with all its ablations, the corrected kernel | 6.9 GB |
| X4, arms 2 and 3 | 0.6 GB |
| X4, plain search and the arms like it | 0.8 GB |
| X4, arm 6, and the anatomy of arm 6 | 2.0 GB, 1.6 GB |
| The record, and the measurement of predictions | 0.6 GB |

The vocabulary is what arm 6 holds beyond the others. X3 is the only run that comes near the limit. I did not find out why it takes 2 GB more on the corrected kernel. The Makefile gives X3, X4 and several measurements a limit of 20 GB. That is a ceiling and not a use, and nothing I ran needed more than 7 GB. So two sessions can each run any of these at once on 32 GB. I did not run or measure the other targets with a limit of 20 GB this round: the library run, the ladder with distractors, and the measurements of naming, sizes, alignment and constants.

## How to run it again

`make predictions` runs the measurement of "The cause" on the kernel in the tree, and takes a minute. `sbcl --script gates/predictions.lisp ARM TASKS` runs it in another arm (`early`, `types` or `tentative`) or on the first TASKS tasks.

The scripts and outputs of this round are in `gates/results/predictions/`. That directory is not under git, and `make clean` removes it. The scripts are kept as they were run: they name a scratch directory of the session, which will not be there later, so they are a record of what was done and need their first lines changed to be run again.

- `predict1.py` is the correction as edits to a copy of the kernel. `snapshot.sh` and `mkwork.sh` make the two copies, of the kernel as it was and of the corrected one, and `mktally.sh` makes the third, which keeps the count and does not read it.
- `chainA.sh`, `chainB.sh` and `chainC.sh` are the runs, one process at a time, with the seconds and the memory of each in `log.txt`. Their outputs are in the three directories of those names, and `tasks/` has the line for each task of each arm on both kernels.
- `calib.lisp` and `calib2.lisp` are the first forms of the measurement, with the formulas that were tried for the corrected predictions, and `profile-predict.lisp` times the prediction code.
- `difftasks.py` compares two runs of an arm task by task, `anatomy_routes.py` adds up the cells by route, and `complexity.sh` gives the complexity tool's score for each function.
